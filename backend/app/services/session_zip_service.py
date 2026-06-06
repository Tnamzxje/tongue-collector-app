import json
import zipfile
from dataclasses import dataclass
from io import BytesIO

from sqlalchemy import select
from sqlalchemy.orm import Session

from app.config import get_settings
from app.models import CaptureSession, ImageMetadata, QualityReport


@dataclass(frozen=True)
class SessionZip:
    filename: str
    content: bytes


@dataclass(frozen=True)
class SessionDriveImage:
    filename: str
    content: bytes
    mime_type: str


def build_session_zip(db: Session, session: CaptureSession) -> SessionZip:
    images = db.scalars(
        select(ImageMetadata)
        .where(ImageMetadata.session_id == session.session_id)
        .where(ImageMetadata.image_role == "selected")
        .order_by(ImageMetadata.created_at.asc()),
    ).all()
    selected_image_ids = [image.id for image in images]
    if selected_image_ids:
        reports = db.scalars(
            select(QualityReport)
            .where(QualityReport.session_id == session.session_id)
            .where(QualityReport.image_id.in_(selected_image_ids))
            .order_by(QualityReport.created_at.asc()),
        ).all()
    else:
        reports = []

    storage_root = get_settings().resolved_local_storage_path.resolve()
    zip_buffer = BytesIO()
    root_folder = (
        session.session_id
        if session.session_id.startswith("SESSION_")
        else f"SESSION_{session.session_id}"
    )
    missing_images: list[dict[str, object]] = []

    with zipfile.ZipFile(zip_buffer, "w", zipfile.ZIP_DEFLATED) as archive:
        archive.writestr(
            f"{root_folder}/metadata.json",
            _json_bytes(_session_metadata(session)),
        )
        archive.writestr(
            f"{root_folder}/quality_reports.json",
            _json_bytes([_quality_report_metadata(report) for report in reports]),
        )

        used_names: set[str] = set()
        for image in images:
            image_path = (storage_root / image.storage_path).resolve()
            try:
                image_path.relative_to(storage_root)
            except ValueError:
                missing_images.append(_missing_file_metadata(image, "invalid storage path"))
                continue
            if not image_path.exists() or not image_path.is_file():
                missing_images.append(_missing_file_metadata(image, "file not found"))
                continue

            archive_name = _unique_zip_image_name(session.patient_code, used_names)
            archive.write(image_path, f"{root_folder}/images/{archive_name}")

        if not images:
            missing_images.append(
                {
                    "session_id": session.session_id,
                    "image_role": "selected",
                    "file_name": f"{_safe_file_stem(session.patient_code)}.jpg",
                    "storage_path": None,
                    "reason": "selected image record not found",
                },
            )

        if missing_images:
            archive.writestr(
                f"{root_folder}/missing_files.json",
                _json_bytes(missing_images),
            )

    zip_buffer.seek(0)
    return SessionZip(
        filename=f"tongue_session_{session.session_id}.zip",
        content=zip_buffer.getvalue(),
    )


def build_session_drive_image(db: Session, session: CaptureSession) -> SessionDriveImage:
    image = db.scalar(
        select(ImageMetadata)
        .where(ImageMetadata.session_id == session.session_id)
        .where(ImageMetadata.image_role == "selected")
        .order_by(ImageMetadata.created_at.desc()),
    )
    if image is None:
        raise ValueError("Selected image record was not found.")

    storage_root = get_settings().resolved_local_storage_path.resolve()
    image_path = (storage_root / image.storage_path).resolve()
    try:
        image_path.relative_to(storage_root)
    except ValueError as exc:
        raise ValueError("Selected image storage path is invalid.") from exc
    if not image_path.exists() or not image_path.is_file():
        raise ValueError("Selected image file was not found.")

    return SessionDriveImage(
        filename=f"{_safe_file_stem(session.patient_code)}.jpg",
        content=image_path.read_bytes(),
        mime_type=image.mime_type or "image/jpeg",
    )


def _session_metadata(session: CaptureSession) -> dict[str, object]:
    return {
        "session_id": session.session_id,
        "patient_code": session.patient_code,
        "age_group": session.age_group,
        "gender": session.gender,
        "department": session.department,
        "collector_id": str(session.collector_id),
        "device_name": session.device_name,
        "capture_time": session.capture_time.isoformat(),
        "consent_status": session.consent_status,
        "upload_status": session.upload_status,
        "drive_sync_status": session.drive_sync_status,
        "drive_file_id": session.drive_file_id,
        "drive_file_name": session.drive_file_name,
        "drive_web_link": session.drive_web_link,
        "drive_synced_at": session.drive_synced_at.isoformat() if session.drive_synced_at else None,
        "drive_error_message": session.drive_error_message,
        "created_at": session.created_at.isoformat(),
        "updated_at": session.updated_at.isoformat(),
    }


def _quality_report_metadata(report: QualityReport) -> dict[str, object]:
    return {
        "id": str(report.id),
        "session_id": report.session_id,
        "image_id": str(report.image_id) if report.image_id else None,
        "blur_score": float(report.blur_score) if report.blur_score is not None else None,
        "brightness_score": float(report.brightness_score) if report.brightness_score is not None else None,
        "resolution_width": report.resolution_width,
        "resolution_height": report.resolution_height,
        "resolution_passed": report.resolution_passed,
        "quality_status": report.quality_status,
        "messages": report.message.split("; ") if report.message else [],
        "created_at": report.created_at.isoformat(),
    }


def _missing_file_metadata(image: ImageMetadata, reason: str) -> dict[str, object]:
    return {
        "image_id": str(image.id),
        "session_id": image.session_id,
        "image_role": image.image_role,
        "file_name": image.file_name,
        "storage_path": image.storage_path,
        "reason": reason,
    }


def _unique_zip_image_name(patient_code: str, used_names: set[str]) -> str:
    suffix = ".jpg"
    base_name = _safe_file_stem(patient_code)
    candidate = f"{base_name}{suffix}"
    counter = 2
    while candidate in used_names:
        candidate = f"{base_name}_{counter}{suffix}"
        counter += 1
    used_names.add(candidate)
    return candidate


def _safe_file_stem(value: str) -> str:
    safe_value = "".join(
        character if character.isalnum() or character in {"_", "-"} else "_"
        for character in value
    ).strip("_")
    return safe_value or "selected"


def _json_bytes(data: object) -> bytes:
    return json.dumps(data, ensure_ascii=False, indent=2).encode("utf-8")
