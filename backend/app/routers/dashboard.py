from fastapi import APIRouter, Depends
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.database import get_db
from app.dependencies import get_current_user
from app.models import CaptureSession, ImageMetadata, QualityReport, User
from app.schemas import DashboardSummary
from app.services.schema_service import ensure_drive_sync_schema

router = APIRouter(prefix="/dashboard", tags=["dashboard"])


@router.get("/summary", response_model=DashboardSummary)
def get_summary(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> DashboardSummary:
    ensure_drive_sync_schema(db)
    session_filter = []
    if current_user.role != "admin":
        session_filter.append(CaptureSession.collector_id == current_user.id)

    total_sessions = _count_sessions(db, *session_filter)
    uploaded_sessions = _count_sessions(db, CaptureSession.upload_status == "uploaded", *session_filter)
    pending_upload_sessions = _count_sessions(
        db,
        CaptureSession.upload_status == "pending_upload",
        *session_filter,
    )
    failed_sessions = _count_sessions(db, CaptureSession.upload_status == "failed", *session_filter)
    total_uploaded_images = _count_images(db, current_user)
    passed_images = _count_quality_reports(db, "passed", current_user)
    failed_images = _count_quality_reports(db, "failed", current_user)

    return DashboardSummary(
        total_sessions=total_sessions,
        uploaded_sessions=uploaded_sessions,
        pending_upload_sessions=pending_upload_sessions,
        failed_sessions=failed_sessions,
        total_uploaded_images=total_uploaded_images,
        passed_images=passed_images,
        failed_images=failed_images,
    )


def _count_sessions(db: Session, *filters) -> int:
    query = select(func.count()).select_from(CaptureSession).where(*filters)
    return int(db.scalar(query) or 0)


def _count_images(db: Session, current_user: User) -> int:
    query = (
        select(func.count())
        .select_from(ImageMetadata)
        .join(CaptureSession, ImageMetadata.session_id == CaptureSession.session_id)
        .where(ImageMetadata.image_role == "selected")
    )
    if current_user.role != "admin":
        query = query.where(CaptureSession.collector_id == current_user.id)
    return int(db.scalar(query) or 0)


def _count_quality_reports(db: Session, status: str, current_user: User) -> int:
    query = (
        select(func.count())
        .select_from(QualityReport)
        .join(ImageMetadata, QualityReport.image_id == ImageMetadata.id)
        .join(CaptureSession, QualityReport.session_id == CaptureSession.session_id)
        .where(QualityReport.quality_status == status)
        .where(ImageMetadata.image_role == "selected")
    )
    if current_user.role != "admin":
        query = query.where(CaptureSession.collector_id == current_user.id)
    return int(db.scalar(query) or 0)
