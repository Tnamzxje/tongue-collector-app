from datetime import UTC, datetime
from decimal import Decimal
from typing import Annotated
from urllib.parse import quote
from uuid import UUID

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile, status
from fastapi.concurrency import run_in_threadpool
from fastapi.responses import FileResponse, Response
from sqlalchemy import select, text
from sqlalchemy.exc import IntegrityError
from sqlalchemy.orm import Session

from app.config import get_settings
from app.database import get_db
from app.dependencies import get_current_user
from app.models import CaptureSession, ImageMetadata, QualityReport, User
from app.schemas import ImageUploadResponse, QualityReportRead
from app.services.object_storage import (
    OBJECT_PREFIX, ObjectStorageUnavailable, discard_cloud_image, local_image_path,
    read_image_bytes, store_cloud_image,
)
from app.services.quality_service import QualityCheckError, check_image_quality
from app.services.schema_service import ensure_drive_sync_schema
from app.services.storage_service import ALLOWED_IMAGE_MIME_TYPES, save_image_upload

router = APIRouter(prefix="/images", tags=["images"])
_schema_checked = False


@router.get("/{image_id}/preview")
def preview_image(
    image_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> Response:
    ensure_drive_sync_schema(db)
    try:
        image_uuid = UUID(image_id)
    except ValueError as exc:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Image not found.") from exc

    image = db.get(ImageMetadata, image_uuid)
    if image is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Image not found.")

    session = db.get(CaptureSession, image.session_id)
    if session is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found.")
    if current_user.role != "admin" and session.collector_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Image access is not allowed.")

    headers = {"Cache-Control": "private, no-store"}
    try:
        if image.storage_path.startswith(OBJECT_PREFIX):
            headers["Content-Disposition"] = f"inline; filename*=UTF-8''{quote(image.file_name, safe='')}"
            return Response(read_image_bytes(image.storage_path), media_type=image.mime_type, headers=headers)
        image_path = local_image_path(image.storage_path)
    except FileNotFoundError as exc:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Image file not found.") from exc
    except ObjectStorageUnavailable as exc:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, str(exc)) from exc
    except ValueError as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail="Invalid image path.") from exc

    return FileResponse(
        path=image_path,
        media_type=image.mime_type,
        filename=image.file_name,
        headers=headers,
    )


@router.post("/upload", response_model=ImageUploadResponse, status_code=status.HTTP_201_CREATED)
async def upload_image(
    session_id: Annotated[str, Form(min_length=3, max_length=64)],
    image_role: Annotated[str, Form(pattern=r"^(image_1|image_2|image_3|selected|extra)$")],
    file: Annotated[UploadFile, File()],
    client_upload_id: Annotated[
        str | None,
        Form(max_length=120, pattern=r"^[A-Za-z0-9_-]+$"),
    ] = None,
    width: Annotated[int | None, Form(ge=1)] = None,
    height: Annotated[int | None, Form(ge=1)] = None,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ImageUploadResponse:
    ensure_drive_sync_schema(db)
    _ensure_client_upload_id_schema(db)
    client_upload_id = client_upload_id.strip() if client_upload_id else None

    session = db.get(CaptureSession, session_id)
    if session is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found.")
    if current_user.role != "admin" and session.collector_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Session access is not allowed.")

    if client_upload_id:
        existing_image = db.scalar(
            select(ImageMetadata).where(ImageMetadata.client_upload_id == client_upload_id),
        )
        if existing_image is not None:
            if existing_image.session_id != session.session_id or existing_image.image_role != image_role:
                raise HTTPException(409, "Upload ID already belongs to a different image.")
            if image_role == "selected":
                session.upload_status = "uploaded"
                session.updated_at = datetime.now(UTC)
                db.commit()
            return _build_upload_response(db, existing_image)

    if file.content_type not in ALLOWED_IMAGE_MIME_TYPES:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only JPEG and PNG image uploads are allowed.",
        )
    if file.size is not None and file.size > 15 * 1024 * 1024:
        raise HTTPException(413, "Image exceeds the 15 MB upload limit.")

    preferred_file_name = None
    if image_role == "selected":
        preferred_file_name = f"{_safe_file_stem(session.patient_code)}.jpg"

    stored_file = await save_image_upload(
        session_id=session_id,
        image_role=image_role,
        upload_file=file,
        preferred_file_name=preferred_file_name,
    )
    try:
        quality_result = check_image_quality(stored_file.absolute_path)
    except QualityCheckError as exc:
        stored_file.absolute_path.unlink(missing_ok=True)
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(exc),
        ) from exc

    storage_path = stored_file.storage_path
    if get_settings().storage_backend == "supabase":
        try:
            storage_path = await run_in_threadpool(store_cloud_image, stored_file)
        except ObjectStorageUnavailable as exc:
            raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, str(exc)) from exc
        finally:
            stored_file.absolute_path.unlink(missing_ok=True)

    image = ImageMetadata(
        session_id=session_id,
        image_role=image_role,
        file_name=stored_file.file_name,
        storage_path=storage_path,
        client_upload_id=client_upload_id,
        mime_type=stored_file.mime_type,
        file_size_bytes=stored_file.file_size_bytes,
        width=quality_result.width or width,
        height=quality_result.height or height,
    )
    db.add(image)
    try:
        db.flush()
    except IntegrityError:
        db.rollback()
        if storage_path.startswith(OBJECT_PREFIX):
            await run_in_threadpool(discard_cloud_image, storage_path)
        if client_upload_id:
            winner = db.scalar(select(ImageMetadata).where(ImageMetadata.client_upload_id == client_upload_id))
            if winner is not None:
                if winner.session_id != session_id or winner.image_role != image_role:
                    raise HTTPException(409, "Upload ID already belongs to a different image.")
                return _build_upload_response(db, winner)
        raise

    quality_report = QualityReport(
        session_id=session_id,
        image_id=image.id,
        blur_score=Decimal(str(quality_result.blur_score)),
        brightness_score=Decimal(str(quality_result.brightness_score)),
        resolution_width=quality_result.width,
        resolution_height=quality_result.height,
        resolution_passed=quality_result.resolution_passed,
        quality_status=quality_result.quality_status,
        message="; ".join(quality_result.messages),
    )
    db.add(quality_report)

    if image_role == "selected":
        session.upload_status = "uploaded"
        session.updated_at = datetime.now(UTC)

    try:
        db.commit()
    except IntegrityError:
        db.rollback()
        if storage_path.startswith(OBJECT_PREFIX):
            await run_in_threadpool(discard_cloud_image, storage_path)
        raise
    db.refresh(image)
    return ImageUploadResponse(
        image_id=image.id,
        session_id=image.session_id,
        image_role=image.image_role,
        image_path=image.storage_path,
        client_upload_id=image.client_upload_id,
        file_name=image.file_name,
        mime_type=image.mime_type,
        file_size_bytes=image.file_size_bytes,
        quality_report=QualityReportRead(
            blur_score=quality_result.blur_score,
            brightness_score=quality_result.brightness_score,
            width=quality_result.width,
            height=quality_result.height,
            resolution_passed=quality_result.resolution_passed,
            quality_status=quality_result.quality_status,
            messages=quality_result.messages,
        ),
    )


def _build_upload_response(db: Session, image: ImageMetadata) -> ImageUploadResponse:
    report = db.scalar(
        select(QualityReport)
        .where(QualityReport.image_id == image.id)
        .order_by(QualityReport.created_at.desc()),
    )
    if report is None:
        quality_report = QualityReportRead(
            blur_score=0,
            brightness_score=0,
            width=image.width or 0,
            height=image.height or 0,
            resolution_passed=False,
            quality_status="failed",
            messages=["Existing upload has no quality report"],
        )
    else:
        quality_report = QualityReportRead(
            blur_score=float(report.blur_score or 0),
            brightness_score=float(report.brightness_score or 0),
            width=report.resolution_width or image.width or 0,
            height=report.resolution_height or image.height or 0,
            resolution_passed=bool(report.resolution_passed),
            quality_status=report.quality_status,
            messages=report.message.split("; ") if report.message else [],
        )

    return ImageUploadResponse(
        image_id=image.id,
        session_id=image.session_id,
        image_role=image.image_role,
        image_path=image.storage_path,
        client_upload_id=image.client_upload_id,
        file_name=image.file_name,
        mime_type=image.mime_type,
        file_size_bytes=image.file_size_bytes,
        quality_report=quality_report,
    )


def _ensure_client_upload_id_schema(db: Session) -> None:
    global _schema_checked
    if _schema_checked:
        return

    db.execute(text("ALTER TABLE image_metadata ADD COLUMN IF NOT EXISTS client_upload_id VARCHAR(120)"))
    db.execute(
        text(
            "CREATE UNIQUE INDEX IF NOT EXISTS idx_image_metadata_client_upload_id "
            "ON image_metadata(client_upload_id) WHERE client_upload_id IS NOT NULL",
        ),
    )
    db.commit()
    _schema_checked = True


def _safe_file_stem(value: str) -> str:
    safe_value = "".join(
        character if character.isalnum() or character in {"_", "-"} else "_"
        for character in value
    ).strip("_")
    return safe_value or "selected"
