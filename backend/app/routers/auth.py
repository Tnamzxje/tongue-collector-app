from datetime import timedelta

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import func, select
from sqlalchemy.orm import Session

from app.config import get_settings
from app.database import get_db
from app.models import User
from app.schemas import LoginRequest, LoginResponse
from app.services.auth_service import create_access_token, verify_password

router = APIRouter(prefix="/auth", tags=["auth"])


@router.post("/login", response_model=LoginResponse)
def login(payload: LoginRequest, db: Session = Depends(get_db)) -> LoginResponse:
    settings = get_settings()
    if not settings.auth_token_secret:
        raise HTTPException(
            status_code=status.HTTP_500_INTERNAL_SERVER_ERROR,
            detail="AUTH_TOKEN_SECRET is not configured.",
        )

    user = db.scalar(select(User).where(func.lower(User.email) == payload.email.lower()))
    if user is None or not verify_password(payload.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password.",
        )

    expires_delta = timedelta(minutes=settings.auth_token_expire_minutes)
    access_token = create_access_token(
        subject=str(user.id),
        role=user.role,
        secret=settings.auth_token_secret,
        expires_delta=expires_delta,
    )
    return LoginResponse(
        access_token=access_token,
        expires_in_seconds=int(expires_delta.total_seconds()),
        user_id=user.id,
        role=user.role,
    )
