from dataclasses import dataclass
from io import BytesIO

from app.config import get_settings


DRIVE_ZIP_MIME_TYPE = "application/zip"
DRIVE_SCOPES = ("https://www.googleapis.com/auth/drive.file",)


class DriveSyncDisabled(Exception):
    pass


class DriveSyncError(Exception):
    pass


@dataclass(frozen=True)
class DriveUploadResult:
    file_id: str
    file_name: str
    web_link: str | None


def upload_zip_to_drive(*, filename: str, content: bytes) -> DriveUploadResult:
    settings = get_settings()
    if not settings.google_drive_enabled:
        raise DriveSyncDisabled("Google Drive sync is disabled.")
    if not settings.google_drive_folder_id.strip():
        raise DriveSyncDisabled("GOOGLE_DRIVE_FOLDER_ID is not configured.")

    service_account_file = settings.resolved_google_service_account_file
    if service_account_file is None:
        raise DriveSyncDisabled("GOOGLE_SERVICE_ACCOUNT_FILE is not configured.")
    if not service_account_file.exists() or not service_account_file.is_file():
        raise DriveSyncDisabled("Google service account file was not found.")

    try:
        from google.oauth2 import service_account
        from googleapiclient.discovery import build
        from googleapiclient.errors import HttpError
        from googleapiclient.http import MediaIoBaseUpload
    except ImportError as exc:
        raise DriveSyncError(
            "Google Drive dependencies are not installed. Run pip install -r backend/requirements.txt.",
        ) from exc

    credentials = service_account.Credentials.from_service_account_file(
        str(service_account_file),
        scopes=list(DRIVE_SCOPES),
    )
    drive = build("drive", "v3", credentials=credentials, cache_discovery=False)
    media = MediaIoBaseUpload(
        BytesIO(content),
        mimetype=DRIVE_ZIP_MIME_TYPE,
        resumable=False,
    )
    metadata = {
        "name": filename,
        "parents": [settings.google_drive_folder_id.strip()],
        "mimeType": DRIVE_ZIP_MIME_TYPE,
    }

    try:
        uploaded = (
            drive.files()
            .create(
                body=metadata,
                media_body=media,
                fields="id,name,webViewLink",
                supportsAllDrives=True,
            )
            .execute()
        )
    except HttpError as exc:
        raise DriveSyncError(f"Google Drive upload failed: {exc}") from exc

    return DriveUploadResult(
        file_id=str(uploaded.get("id", "")),
        file_name=str(uploaded.get("name", filename)),
        web_link=uploaded.get("webViewLink"),
    )
