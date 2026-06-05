from pydantic import BaseModel


class DashboardSummary(BaseModel):
    total_sessions: int
    uploaded_sessions: int
    pending_upload_sessions: int
    failed_sessions: int
    total_uploaded_images: int
    passed_images: int
    failed_images: int
