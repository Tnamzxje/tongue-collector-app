import json
import re
from dataclasses import dataclass
from datetime import UTC, datetime
from io import BytesIO

from app.config import get_settings


DRIVE_SCOPES = ("https://www.googleapis.com/auth/drive.file",)
OAUTH_USER_MODE = "oauth_user"
SERVICE_ACCOUNT_MODE = "service_account"


class DriveSyncDisabled(Exception):
    pass


class DriveSyncError(Exception):
    pass


@dataclass(frozen=True)
class DriveUploadResult:
    file_id: str
    file_name: str
    web_link: str | None


@dataclass(frozen=True)
class DriveConnectionStatus:
    enabled: bool
    auth_mode: str
    connected: bool
    folder_id: str
    user_email: str | None
    message: str | None = None


def build_oauth_authorization_url(*, state: str | None = None) -> str:
    settings = get_settings()
    _ensure_base_drive_config(settings)
    if _auth_mode(settings) != OAUTH_USER_MODE:
        raise DriveSyncDisabled("Google Drive auth mode is not oauth_user.")

    client_secret_file = settings.resolved_google_oauth_client_secret_file
    if client_secret_file is None:
        raise DriveSyncDisabled("GOOGLE_OAUTH_CLIENT_SECRET_FILE is not configured.")
    if not client_secret_file.exists() or not client_secret_file.is_file():
        raise DriveSyncDisabled("Google OAuth client secret file was not found.")

    try:
        from google_auth_oauthlib.flow import Flow
    except ImportError as exc:
        raise DriveSyncError(
            "Google OAuth dependencies are not installed. Run pip install -r backend/requirements.txt.",
        ) from exc

    flow = Flow.from_client_secrets_file(str(client_secret_file), scopes=list(DRIVE_SCOPES))
    flow.redirect_uri = settings.google_oauth_redirect_uri
    authorization_url, returned_state = flow.authorization_url(
        access_type="offline",
        include_granted_scopes="true",
        prompt="consent",
        state=state,
    )
    _save_oauth_flow_state(returned_state, flow.code_verifier)
    return authorization_url


def complete_oauth_authorization(*, code: str, state: str | None = None) -> DriveConnectionStatus:
    settings = get_settings()
    _ensure_base_drive_config(settings)

    client_secret_file = settings.resolved_google_oauth_client_secret_file
    if client_secret_file is None:
        raise DriveSyncDisabled("GOOGLE_OAUTH_CLIENT_SECRET_FILE is not configured.")
    if not client_secret_file.exists() or not client_secret_file.is_file():
        raise DriveSyncDisabled("Google OAuth client secret file was not found.")

    try:
        from google_auth_oauthlib.flow import Flow
    except ImportError as exc:
        raise DriveSyncError(
            "Google OAuth dependencies are not installed. Run pip install -r backend/requirements.txt.",
        ) from exc

    code_verifier = _load_oauth_flow_state(state)
    flow = Flow.from_client_secrets_file(
        str(client_secret_file),
        scopes=list(DRIVE_SCOPES),
        code_verifier=code_verifier,
    )
    flow.redirect_uri = settings.google_oauth_redirect_uri
    try:
        flow.fetch_token(code=code)
    except Exception as exc:  # noqa: BLE001 - Google client raises several transport/auth errors.
        raise DriveSyncError(f"Google OAuth authorization failed: {exc}") from exc

    _save_oauth_credentials(flow.credentials)
    _delete_oauth_flow_state(state)
    return get_drive_connection_status()


def disconnect_oauth_user() -> None:
    token_file = get_settings().resolved_google_oauth_token_file
    if token_file.exists() and token_file.is_file():
        token_file.unlink()


def get_drive_connection_status() -> DriveConnectionStatus:
    settings = get_settings()
    auth_mode = _auth_mode(settings)
    folder_id = settings.google_drive_folder_id.strip()
    if not settings.google_drive_enabled:
        return DriveConnectionStatus(
            enabled=False,
            auth_mode=auth_mode,
            connected=False,
            folder_id=folder_id,
            user_email=None,
            message="Google Drive sync is disabled.",
        )
    if not folder_id:
        return DriveConnectionStatus(
            enabled=True,
            auth_mode=auth_mode,
            connected=False,
            folder_id=folder_id,
            user_email=None,
            message="GOOGLE_DRIVE_FOLDER_ID is not configured.",
        )

    if auth_mode == OAUTH_USER_MODE:
        client_secret_file = settings.resolved_google_oauth_client_secret_file
        if client_secret_file is None or not client_secret_file.exists():
            return DriveConnectionStatus(
                enabled=True,
                auth_mode=auth_mode,
                connected=False,
                folder_id=folder_id,
                user_email=None,
                message="Google OAuth client secret file was not found.",
            )
        token_file = settings.resolved_google_oauth_token_file
        if not token_file.exists():
            return DriveConnectionStatus(
                enabled=True,
                auth_mode=auth_mode,
                connected=False,
                folder_id=folder_id,
                user_email=None,
                message="Google Drive is not connected.",
            )
        try:
            _load_oauth_credentials(settings)
        except DriveSyncDisabled as exc:
            return DriveConnectionStatus(
                enabled=True,
                auth_mode=auth_mode,
                connected=False,
                folder_id=folder_id,
                user_email=None,
                message=str(exc),
            )
        except DriveSyncError as exc:
            return DriveConnectionStatus(
                enabled=True,
                auth_mode=auth_mode,
                connected=False,
                folder_id=folder_id,
                user_email=None,
                message=str(exc),
            )
        return DriveConnectionStatus(
            enabled=True,
            auth_mode=auth_mode,
            connected=True,
            folder_id=folder_id,
            user_email=None,
        )

    if auth_mode == SERVICE_ACCOUNT_MODE:
        service_account_file = settings.resolved_google_service_account_file
        connected = service_account_file is not None and service_account_file.exists()
        return DriveConnectionStatus(
            enabled=True,
            auth_mode=auth_mode,
            connected=connected,
            folder_id=folder_id,
            user_email=None,
            message=None if connected else "Google service account file was not found.",
        )

    return DriveConnectionStatus(
        enabled=True,
        auth_mode=auth_mode,
        connected=False,
        folder_id=folder_id,
        user_email=None,
        message=f"Unsupported GOOGLE_DRIVE_AUTH_MODE: {auth_mode}.",
    )


def ensure_drive_sync_configured() -> None:
    settings = get_settings()
    _ensure_base_drive_config(settings)

    auth_mode = _auth_mode(settings)
    if auth_mode == OAUTH_USER_MODE:
        _load_oauth_credentials(settings)
        return
    if auth_mode == SERVICE_ACCOUNT_MODE:
        _load_service_account_credentials(settings)
        return
    raise DriveSyncDisabled(f"Unsupported GOOGLE_DRIVE_AUTH_MODE: {auth_mode}.")


def upload_file_to_drive(*, filename: str, content: bytes, mime_type: str) -> DriveUploadResult:
    settings = get_settings()
    _ensure_base_drive_config(settings)

    try:
        from googleapiclient.discovery import build
        from googleapiclient.errors import HttpError
        from googleapiclient.http import MediaIoBaseUpload
    except ImportError as exc:
        raise DriveSyncError(
            "Google Drive dependencies are not installed. Run pip install -r backend/requirements.txt.",
        ) from exc

    credentials = _load_credentials(settings)
    drive = build("drive", "v3", credentials=credentials, cache_discovery=False)
    media = MediaIoBaseUpload(
        BytesIO(content),
        mimetype=mime_type,
        resumable=False,
    )
    metadata = {
        "name": filename,
        "parents": [settings.google_drive_folder_id.strip()],
        "mimeType": mime_type,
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


def upload_zip_to_drive(*, filename: str, content: bytes) -> DriveUploadResult:
    return upload_file_to_drive(
        filename=filename,
        content=content,
        mime_type="application/zip",
    )


def _auth_mode(settings) -> str:
    return (settings.google_drive_auth_mode or SERVICE_ACCOUNT_MODE).strip().lower()


def _ensure_base_drive_config(settings) -> None:
    if not settings.google_drive_enabled:
        raise DriveSyncDisabled("Google Drive sync is disabled.")
    if not settings.google_drive_folder_id.strip():
        raise DriveSyncDisabled("GOOGLE_DRIVE_FOLDER_ID is not configured.")


def _load_credentials(settings):
    auth_mode = _auth_mode(settings)
    if auth_mode == OAUTH_USER_MODE:
        return _load_oauth_credentials(settings)
    if auth_mode == SERVICE_ACCOUNT_MODE:
        return _load_service_account_credentials(settings)
    raise DriveSyncDisabled(f"Unsupported GOOGLE_DRIVE_AUTH_MODE: {auth_mode}.")


def _load_service_account_credentials(settings):
    service_account_file = settings.resolved_google_service_account_file
    if service_account_file is None:
        raise DriveSyncDisabled("GOOGLE_SERVICE_ACCOUNT_FILE is not configured.")
    if not service_account_file.exists() or not service_account_file.is_file():
        raise DriveSyncDisabled("Google service account file was not found.")

    try:
        from google.oauth2 import service_account
    except ImportError as exc:
        raise DriveSyncError(
            "Google Drive dependencies are not installed. Run pip install -r backend/requirements.txt.",
        ) from exc

    return service_account.Credentials.from_service_account_file(
        str(service_account_file),
        scopes=list(DRIVE_SCOPES),
    )


def _load_oauth_credentials(settings):
    token_file = settings.resolved_google_oauth_token_file
    if not token_file.exists() or not token_file.is_file():
        raise DriveSyncDisabled("Google Drive is not connected. Click Connect Google Drive first.")

    try:
        from google.auth.exceptions import RefreshError
        from google.auth.transport.requests import Request
        from google.oauth2.credentials import Credentials
    except ImportError as exc:
        raise DriveSyncError(
            "Google OAuth dependencies are not installed. Run pip install -r backend/requirements.txt.",
        ) from exc

    try:
        credentials = Credentials.from_authorized_user_file(str(token_file), scopes=list(DRIVE_SCOPES))
    except Exception as exc:  # noqa: BLE001 - token JSON can fail in several ways.
        raise DriveSyncError("Google Drive token file is invalid. Please reconnect Google Drive.") from exc

    if credentials.expired and credentials.refresh_token:
        try:
            credentials.refresh(Request())
        except RefreshError as exc:
            raise DriveSyncDisabled("Google Drive authorization expired. Please reconnect Google Drive.") from exc
        _save_oauth_credentials(credentials)

    if not credentials.valid:
        raise DriveSyncDisabled("Google Drive is not connected. Please reconnect Google Drive.")
    return credentials


def _save_oauth_credentials(credentials) -> None:
    token_file = get_settings().resolved_google_oauth_token_file
    token_file.parent.mkdir(parents=True, exist_ok=True)
    token_file.write_text(credentials.to_json(), encoding="utf-8")


def _save_oauth_flow_state(state: str | None, code_verifier: str | None) -> None:
    if not state or not code_verifier:
        return
    state_file = _oauth_flow_state_file(state)
    state_file.parent.mkdir(parents=True, exist_ok=True)
    state_file.write_text(
        json.dumps(
            {
                "state": state,
                "code_verifier": code_verifier,
                "created_at": datetime.now(UTC).isoformat(),
            },
        ),
        encoding="utf-8",
    )


def _load_oauth_flow_state(state: str | None) -> str | None:
    if not state:
        raise DriveSyncDisabled("Google OAuth session expired. Please click Connect Google Drive again.")
    state_file = _oauth_flow_state_file(state)
    if not state_file.exists() or not state_file.is_file():
        raise DriveSyncDisabled("Google OAuth session expired. Please click Connect Google Drive again.")
    try:
        payload = json.loads(state_file.read_text(encoding="utf-8"))
        code_verifier = payload.get("code_verifier")
    except (OSError, json.JSONDecodeError) as exc:
        raise DriveSyncError("Google OAuth session file is invalid. Please reconnect Google Drive.") from exc
    if not isinstance(code_verifier, str) or not code_verifier:
        raise DriveSyncError("Google OAuth session file is invalid. Please reconnect Google Drive.")
    return code_verifier


def _delete_oauth_flow_state(state: str | None) -> None:
    if not state:
        return
    state_file = _oauth_flow_state_file(state)
    if state_file.exists() and state_file.is_file():
        state_file.unlink()


def _oauth_flow_state_file(state: str):
    token_file = get_settings().resolved_google_oauth_token_file
    safe_state = re.sub(r"[^A-Za-z0-9_.-]", "_", state)
    return token_file.parent / "google-oauth-state" / f"{safe_state}.json"
