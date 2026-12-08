import re
from datetime import UTC, datetime
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import Response
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import get_settings
from app.database import get_db
from app.dependencies import get_current_user
from app.models import CaptureSession, ImageMetadata, QualityReport, User
from app.schemas import (
    CaptureSessionCreate,
    CaptureSessionDetail,
    CaptureSessionRead,
    DriveSyncAllRequest,
    DriveSyncAllResponse,
    DriveSyncRead,
    DriveSyncSessionResult,
    SessionImageRead,
    SessionQualityReportRead,
)
from app.services.auth_service import decode_access_token
from app.services.google_drive_service import (
    DriveSyncDisabled,
    DriveSyncError,
    ensure_drive_sync_configured,
    upload_file_to_drive,
)
from app.services.object_storage import ObjectStorageUnavailable
from app.services.schema_service import ensure_drive_sync_schema
from app.services.session_zip_service import build_session_drive_image, build_session_zip

router = APIRouter(prefix="/sessions", tags=["sessions"])
PATIENT_CODE_PATTERN = re.compile(r"^BN(\d+)$")
LOCAL_PENDING_PATIENT_CODE = "LOCAL_BN_PENDING"
download_bearer_scheme = HTTPBearer(auto_error=False)


@router.post("", response_model=CaptureSessionRead, status_code=status.HTTP_201_CREATED)
def create_session(
    payload: CaptureSessionCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> CaptureSession:
    ensure_drive_sync_schema(db)
    session_id = payload.session_id or _generate_session_id()
    if db.get(CaptureSession, session_id) is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="session_id already exists.",
        )

    patient_code = (payload.patient_code or "").strip()
    if not patient_code or patient_code == LOCAL_PENDING_PATIENT_CODE:
        patient_code = _generate_patient_code(db)

    session = CaptureSession(
        session_id=session_id,
        patient_code=patient_code,
        age_group=payload.age_group,
        gender=payload.gender,
        department=payload.department,
        collector_id=current_user.id,
        device_name=payload.device_name,
        capture_time=payload.capture_time or datetime.now(UTC),
        consent_status=payload.consent_status,
    )
    db.add(session)
    db.commit()
    db.refresh(session)
    return session


@router.get("", response_model=list[CaptureSessionRead])
def list_sessions(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[CaptureSession]:
    ensure_drive_sync_schema(db)
    query = select(CaptureSession).order_by(CaptureSession.created_at.desc())
    if current_user.role != "admin":
        query = query.where(CaptureSession.collector_id == current_user.id)
    return list(db.scalars(query).all())


@router.post("/drive-sync-all", response_model=DriveSyncAllResponse)
def sync_all_sessions_to_drive(
    payload: DriveSyncAllRequest | None = None,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DriveSyncAllResponse:
    ensure_drive_sync_schema(db)
    if current_user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin access is required.",
        )
    _ensure_drive_sync_configured_for_bulk()

    options = payload or DriveSyncAllRequest()
    sessions = list(db.scalars(select(CaptureSession).order_by(CaptureSession.created_at.asc())).all())
    results: list[DriveSyncSessionResult] = []
    eligible_count = 0
    synced_count = 0
    skipped_count = 0
    failed_count = 0

    for session in sessions:
        if session.upload_status != "uploaded":
            skipped_count += 1
            results.append(
                _build_drive_sync_session_result(
                    session,
                    action="skipped",
                    reason="Session is not uploaded yet.",
                ),
            )
            continue

        if _has_current_drive_image_sync(session) and not options.force:
            skipped_count += 1
            results.append(
                _build_drive_sync_session_result(
                    session,
                    action="skipped",
                    reason="Already synced as image.",
                ),
            )
            continue

        if session.drive_sync_status == "failed" and not options.retry_failed and not options.force:
            skipped_count += 1
            results.append(
                _build_drive_sync_session_result(
                    session,
                    action="skipped",
                    reason="Previous failure was not retried.",
                ),
            )
            continue

        eligible_count += 1
        try:
            drive_result = _sync_uploaded_session_to_drive(db, session)
            session = db.get(CaptureSession, session.session_id) or session
            if drive_result.drive_sync_status == "synced":
                synced_count += 1
                results.append(_build_drive_sync_session_result(session, action="synced"))
            else:
                failed_count += 1
                results.append(
                    _build_drive_sync_session_result(
                        session,
                        action="failed",
                        reason=drive_result.drive_error_message,
                    ),
                )
        except Exception as exc:  # noqa: BLE001 - bulk sync must continue after one failed session.
            db.rollback()
            failed_session = db.get(CaptureSession, session.session_id)
            if failed_session is not None:
                failed_session.drive_sync_status = "failed"
                failed_session.drive_error_message = str(exc)
                failed_session.drive_synced_at = None
                failed_session.updated_at = datetime.now(UTC)
                db.commit()
                db.refresh(failed_session)
                session = failed_session
            failed_count += 1
            results.append(
                _build_drive_sync_session_result(
                    session,
                    action="failed",
                    reason=str(exc),
                ),
            )

    return DriveSyncAllResponse(
        total_sessions=len(sessions),
        eligible_sessions=eligible_count,
        synced_count=synced_count,
        skipped_count=skipped_count,
        failed_count=failed_count,
        results=results,
    )


@router.get("/{session_id}", response_model=CaptureSessionDetail)
def get_session(
    session_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> CaptureSessionDetail:
    ensure_drive_sync_schema(db)
    session = db.get(CaptureSession, session_id)
    if session is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found.")
    if current_user.role != "admin" and session.collector_id != current_user.id:
        raise HTTPException(status_code=status.HTTP_403_FORBIDDEN, detail="Session access is not allowed.")
    return _build_session_detail(db, session)


def _require_download_admin(
    credentials: HTTPAuthorizationCredentials | None = Depends(download_bearer_scheme),
    access_token: str | None = Query(default=None),
    db: Session = Depends(get_db),
) -> User:
    token = credentials.credentials if credentials is not None else access_token
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing download token.",
        )

    settings = get_settings()
    if not settings.auth_token_secret:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="AUTH_TOKEN_SECRET is not configured.",
        )

    try:
        payload = decode_access_token(token, settings.auth_token_secret)
        user_id = UUID(str(payload["sub"]))
    except (KeyError, TypeError, ValueError) as exc:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid or expired download token.",
        ) from exc

    user = db.get(User, user_id)
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="User no longer exists.",
        )
    if user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin access is required.",
        )
    return user


@router.get("/{session_id}/download")
def download_session(
    session_id: str,
    current_user: User = Depends(_require_download_admin),
    db: Session = Depends(get_db),
) -> Response:
    ensure_drive_sync_schema(db)
    session = db.get(CaptureSession, session_id)
    if session is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found.")

    try:
        session_zip = build_session_zip(db, session)
    except ObjectStorageUnavailable as exc:
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, str(exc)) from exc
    return Response(
        content=session_zip.content,
        media_type="application/zip",
        headers={
            "Content-Disposition": f'attachment; filename="{session_zip.filename}"',
            "Cache-Control": "no-store, no-cache, must-revalidate, max-age=0",
            "Pragma": "no-cache",
            "Expires": "0",
            "Content-Length": str(len(session_zip.content)),
        },
    )


@router.post("/{session_id}/drive-sync", response_model=DriveSyncRead)
def sync_session_to_drive(
    session_id: str,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DriveSyncRead:
    ensure_drive_sync_schema(db)
    if current_user.role != "admin":
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Admin access is required.",
        )

    session = db.get(CaptureSession, session_id)
    if session is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Session not found.")
    if session.upload_status != "uploaded":
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Only uploaded sessions can be synced to Google Drive.",
        )
    if _has_current_drive_image_sync(session):
        return _build_drive_sync_read(session)

    return _sync_uploaded_session_to_drive(db, session)


def _sync_uploaded_session_to_drive(db: Session, session: CaptureSession) -> DriveSyncRead:
    try:
        drive_image = build_session_drive_image(db, session)
        drive_result = upload_file_to_drive(
            filename=drive_image.filename,
            content=drive_image.content,
            mime_type=drive_image.mime_type,
        )
    except (ValueError, ObjectStorageUnavailable) as exc:
        session.drive_sync_status = "failed"
        session.drive_error_message = str(exc)
        session.drive_synced_at = None
        session.updated_at = datetime.now(UTC)
        db.commit()
        db.refresh(session)
        return _build_drive_sync_read(session)
    except DriveSyncDisabled as exc:
        session.drive_sync_status = "disabled"
        session.drive_error_message = str(exc)
        session.drive_synced_at = None
        session.updated_at = datetime.now(UTC)
        db.commit()
        db.refresh(session)
        return _build_drive_sync_read(session)
    except DriveSyncError as exc:
        session.drive_sync_status = "failed"
        session.drive_error_message = str(exc)
        session.drive_synced_at = None
        session.updated_at = datetime.now(UTC)
        db.commit()
        db.refresh(session)
        return _build_drive_sync_read(session)

    session.drive_sync_status = "synced"
    session.drive_file_id = drive_result.file_id
    session.drive_file_name = drive_result.file_name
    session.drive_web_link = drive_result.web_link
    session.drive_synced_at = datetime.now(UTC)
    session.drive_error_message = None
    session.updated_at = datetime.now(UTC)
    db.commit()
    db.refresh(session)
    return _build_drive_sync_read(session)


def _generate_session_id() -> str:
    return f"SESSION_{uuid4().hex[:12].upper()}"


def _generate_patient_code(db: Session) -> str:
    existing_codes = db.scalars(select(CaptureSession.patient_code)).all()
    latest_number = 0
    for code in existing_codes:
        match = PATIENT_CODE_PATTERN.fullmatch(code or "")
        if match is None:
            continue
        latest_number = max(latest_number, int(match.group(1)))

    next_number = latest_number + 1
    while True:
        patient_code = f"BN{next_number:03d}"
        duplicate = db.scalar(
            select(CaptureSession.session_id).where(CaptureSession.patient_code == patient_code).limit(1),
        )
        if duplicate is None:
            return patient_code
        next_number += 1


def _build_session_detail(db: Session, session: CaptureSession) -> CaptureSessionDetail:
    images = db.scalars(
        select(ImageMetadata)
        .where(ImageMetadata.session_id == session.session_id)
        .where(ImageMetadata.image_role == "selected")
        .order_by(ImageMetadata.created_at.asc()),
    ).all()

    return CaptureSessionDetail(
        session_id=session.session_id,
        patient_code=session.patient_code,
        age_group=session.age_group,
        gender=session.gender,
        department=session.department,
        collector_id=session.collector_id,
        device_name=session.device_name,
        capture_time=session.capture_time,
        consent_status=session.consent_status,
        upload_status=session.upload_status,
        drive_sync_status=session.drive_sync_status,
        drive_file_id=session.drive_file_id,
        drive_file_name=session.drive_file_name,
        drive_web_link=session.drive_web_link,
        drive_synced_at=session.drive_synced_at,
        drive_error_message=session.drive_error_message,
        created_at=session.created_at,
        updated_at=session.updated_at,
        images=[_build_image_read(db, image) for image in images],
    )


def _build_drive_sync_read(session: CaptureSession) -> DriveSyncRead:
    return DriveSyncRead(
        drive_sync_status=session.drive_sync_status,
        drive_file_id=session.drive_file_id,
        drive_file_name=session.drive_file_name,
        drive_web_link=session.drive_web_link,
        drive_synced_at=session.drive_synced_at,
        drive_error_message=session.drive_error_message,
    )


def _build_drive_sync_session_result(
    session: CaptureSession,
    *,
    action: str,
    reason: str | None = None,
) -> DriveSyncSessionResult:
    return DriveSyncSessionResult(
        session_id=session.session_id,
        patient_code=session.patient_code,
        upload_status=session.upload_status,
        drive_sync_status=session.drive_sync_status,
        action=action,
        reason=reason,
        drive_file_id=session.drive_file_id,
        drive_file_name=session.drive_file_name,
        drive_web_link=session.drive_web_link,
        drive_error_message=session.drive_error_message,
    )


def _has_current_drive_image_sync(session: CaptureSession) -> bool:
    if session.drive_sync_status != "synced" or not session.drive_file_id:
        return False
    file_name = (session.drive_file_name or "").lower()
    return file_name.endswith(".jpg") or file_name.endswith(".jpeg")


def _ensure_drive_sync_configured_for_bulk() -> None:
    try:
        ensure_drive_sync_configured()
    except DriveSyncDisabled as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(exc),
        ) from exc
    except DriveSyncError as exc:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail=str(exc),
        ) from exc


def _build_image_read(db: Session, image: ImageMetadata) -> SessionImageRead:
    report = db.scalar(
        select(QualityReport)
        .where(QualityReport.image_id == image.id)
        .order_by(QualityReport.created_at.desc()),
    )
    quality_report = None
    if report is not None:
        quality_report = SessionQualityReportRead(
            blur_score=float(report.blur_score) if report.blur_score is not None else None,
            brightness_score=float(report.brightness_score) if report.brightness_score is not None else None,
            width=report.resolution_width,
            height=report.resolution_height,
            resolution_passed=report.resolution_passed,
            quality_status=report.quality_status,
            messages=report.message.split("; ") if report.message else [],
            created_at=report.created_at,
        )

    return SessionImageRead(
        id=image.id,
        image_role=image.image_role,
        file_name=image.file_name,
        storage_path=image.storage_path,
        preview_url=f"/images/{image.id}/preview",
        mime_type=image.mime_type,
        file_size_bytes=image.file_size_bytes,
        width=image.width,
        height=image.height,
        captured_at=image.captured_at,
        quality_report=quality_report,
    )
