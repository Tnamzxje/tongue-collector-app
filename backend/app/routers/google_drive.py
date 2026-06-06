import html
from uuid import UUID, uuid4

from fastapi import APIRouter, Depends, HTTPException, Query, status
from fastapi.responses import HTMLResponse, RedirectResponse
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from sqlalchemy.orm import Session

from app.config import get_settings
from app.database import get_db
from app.models import User
from app.services.auth_service import decode_access_token
from app.services.google_drive_service import (
    DriveSyncDisabled,
    DriveSyncError,
    build_oauth_authorization_url,
    complete_oauth_authorization,
    disconnect_oauth_user,
    get_drive_connection_status,
)

router = APIRouter(prefix="/google-drive", tags=["google-drive"])
drive_bearer_scheme = HTTPBearer(auto_error=False)


def _require_admin(
    credentials: HTTPAuthorizationCredentials | None = Depends(drive_bearer_scheme),
    access_token: str | None = Query(default=None),
    db: Session = Depends(get_db),
) -> User:
    token = credentials.credentials if credentials is not None else access_token
    if not token:
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Missing access token.",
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
            detail="Invalid or expired access token.",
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


@router.get("/auth")
def start_google_drive_auth(current_user: User = Depends(_require_admin)) -> RedirectResponse:
    try:
        authorization_url = build_oauth_authorization_url(state=f"{current_user.id}-{uuid4().hex}")
    except DriveSyncDisabled as exc:
        raise HTTPException(status_code=status.HTTP_400_BAD_REQUEST, detail=str(exc)) from exc
    except DriveSyncError as exc:
        raise HTTPException(status_code=status.HTTP_500_INTERNAL_SERVER_ERROR, detail=str(exc)) from exc
    return RedirectResponse(authorization_url)


@router.get("/oauth2callback", response_class=HTMLResponse)
def google_drive_oauth_callback(
    code: str | None = Query(default=None),
    state: str | None = Query(default=None),
    error: str | None = Query(default=None),
) -> HTMLResponse:
    if error:
        message = f"Google Drive từ chối kết nối: {html.escape(error)}"
        return _oauth_result_page("Không thể kết nối Google Drive", message, success=False)
    if not code:
        return _oauth_result_page(
            "Không thể kết nối Google Drive",
            "Callback OAuth không có mã xác thực.",
            success=False,
        )

    try:
        complete_oauth_authorization(code=code, state=state)
    except (DriveSyncDisabled, DriveSyncError) as exc:
        return _oauth_result_page(
            "Không thể kết nối Google Drive",
            html.escape(str(exc)),
            success=False,
        )

    return _oauth_result_page(
        "Đã kết nối Google Drive thành công",
        "Bạn có thể quay lại dashboard và đồng bộ phiên thu thập.",
        success=True,
    )


@router.get("/status")
def google_drive_status(current_user: User = Depends(_require_admin)) -> dict[str, object]:
    _ = current_user
    drive_status = get_drive_connection_status()
    return {
        "enabled": drive_status.enabled,
        "auth_mode": drive_status.auth_mode,
        "connected": drive_status.connected,
        "folder_id": drive_status.folder_id,
        "user_email": drive_status.user_email,
        "message": drive_status.message,
    }


@router.post("/disconnect")
def disconnect_google_drive(current_user: User = Depends(_require_admin)) -> dict[str, object]:
    _ = current_user
    disconnect_oauth_user()
    drive_status = get_drive_connection_status()
    return {
        "enabled": drive_status.enabled,
        "auth_mode": drive_status.auth_mode,
        "connected": drive_status.connected,
        "folder_id": drive_status.folder_id,
        "user_email": drive_status.user_email,
        "message": drive_status.message,
    }


def _oauth_result_page(title: str, message: str, *, success: bool) -> HTMLResponse:
    color = "#00796b" if success else "#c62828"
    safe_title = html.escape(title)
    safe_message = message
    return HTMLResponse(
        content=f"""<!doctype html>
<html lang="vi">
  <head>
    <meta charset="utf-8" />
    <meta name="viewport" content="width=device-width, initial-scale=1" />
    <title>{safe_title}</title>
    <style>
      body {{
        margin: 0;
        background: #f7faf9;
        color: #1f2933;
        font-family: Arial, sans-serif;
      }}
      main {{
        max-width: 560px;
        margin: 80px auto;
        padding: 28px;
        background: #fff;
        border: 1px solid #e0e7e5;
        border-radius: 18px;
        box-shadow: 0 12px 32px rgba(31, 41, 51, 0.08);
      }}
      h1 {{ color: {color}; margin: 0 0 12px; }}
      p {{ line-height: 1.6; }}
      a {{
        display: inline-flex;
        margin-top: 14px;
        padding: 12px 18px;
        border-radius: 12px;
        background: #00796b;
        color: white;
        font-weight: 700;
        text-decoration: none;
      }}
    </style>
  </head>
  <body>
    <main>
      <h1>{safe_title}</h1>
      <p>{safe_message}</p>
      <a href="/admin/">Quay lại dashboard</a>
    </main>
  </body>
</html>""",
    )
