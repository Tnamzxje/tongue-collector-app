from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict, Field, field_validator


SESSION_ID_PATTERN = r"^[A-Za-z0-9_-]+$"
PATIENT_CODE_PATTERN = r"^[A-Za-z0-9_-]+$"


class CaptureSessionCreate(BaseModel):
    session_id: str | None = Field(default=None, min_length=3, max_length=64, pattern=SESSION_ID_PATTERN)
    patient_code: str | None = Field(default=None, min_length=3, max_length=64, pattern=PATIENT_CODE_PATTERN)
    age_group: str = Field(min_length=1, max_length=32)
    gender: str = Field(min_length=1, max_length=32)
    department: str = Field(min_length=1, max_length=120)
    device_name: str = Field(min_length=1, max_length=120)
    capture_time: datetime | None = None
    consent_status: bool

    @field_validator("patient_code", mode="before")
    @classmethod
    def normalize_patient_code(cls, value: object) -> object:
        if isinstance(value, str) and not value.strip():
            return None
        return value


class CaptureSessionRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    session_id: str
    patient_code: str
    age_group: str
    gender: str
    department: str
    collector_id: UUID
    device_name: str
    capture_time: datetime
    consent_status: bool
    upload_status: str
    drive_sync_status: str
    drive_file_id: str | None
    drive_file_name: str | None
    drive_web_link: str | None
    drive_synced_at: datetime | None
    drive_error_message: str | None
    created_at: datetime
    updated_at: datetime


class DriveSyncRead(BaseModel):
    drive_sync_status: str
    drive_file_id: str | None
    drive_file_name: str | None
    drive_web_link: str | None
    drive_synced_at: datetime | None
    drive_error_message: str | None


class DriveSyncAllRequest(BaseModel):
    retry_failed: bool = True
    force: bool = False


class DriveSyncSessionResult(BaseModel):
    session_id: str
    patient_code: str
    upload_status: str
    drive_sync_status: str | None
    action: str
    reason: str | None = None
    drive_file_id: str | None = None
    drive_file_name: str | None = None
    drive_web_link: str | None = None
    drive_error_message: str | None = None


class DriveSyncAllResponse(BaseModel):
    total_sessions: int
    eligible_sessions: int
    synced_count: int
    skipped_count: int
    failed_count: int
    results: list[DriveSyncSessionResult]


class SessionQualityReportRead(BaseModel):
    blur_score: float | None
    brightness_score: float | None
    width: int | None
    height: int | None
    resolution_passed: bool | None
    quality_status: str
    messages: list[str]
    created_at: datetime


class SessionImageRead(BaseModel):
    id: UUID
    image_role: str
    file_name: str
    storage_path: str
    preview_url: str
    mime_type: str
    file_size_bytes: int | None
    width: int | None
    height: int | None
    captured_at: datetime
    quality_report: SessionQualityReportRead | None


class CaptureSessionDetail(CaptureSessionRead):
    images: list[SessionImageRead]
