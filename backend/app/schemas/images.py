from datetime import datetime
from uuid import UUID

from pydantic import BaseModel, ConfigDict


class QualityReportRead(BaseModel):
    blur_score: float
    brightness_score: float
    width: int
    height: int
    resolution_passed: bool
    quality_status: str
    messages: list[str]


class ImageMetadataRead(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: UUID
    session_id: str
    image_role: str
    file_name: str
    storage_path: str
    mime_type: str
    file_size_bytes: int | None
    width: int | None
    height: int | None
    captured_at: datetime
    created_at: datetime


class ImageUploadResponse(BaseModel):
    image_id: UUID
    session_id: str
    image_role: str
    image_path: str
    client_upload_id: str | None
    file_name: str
    mime_type: str
    file_size_bytes: int | None
    quality_report: QualityReportRead
