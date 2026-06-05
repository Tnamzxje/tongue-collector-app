from __future__ import annotations

from datetime import datetime
from decimal import Decimal
from uuid import UUID

from sqlalchemy import Boolean, CheckConstraint, DateTime, ForeignKey, Integer, Numeric, String, Text, text
from sqlalchemy.dialects.postgresql import UUID as PostgresUUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.database import Base


class User(Base):
    __tablename__ = "users"
    __table_args__ = (CheckConstraint("role IN ('collector', 'admin')", name="users_role_check"),)

    id: Mapped[UUID] = mapped_column(
        PostgresUUID(as_uuid=True),
        primary_key=True,
        server_default=text("gen_random_uuid()"),
    )
    email: Mapped[str] = mapped_column(String(255), unique=True, nullable=False)
    password_hash: Mapped[str] = mapped_column(Text, nullable=False)
    role: Mapped[str] = mapped_column(String(32), nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=text("now()"))

    sessions: Mapped[list[CaptureSession]] = relationship(back_populates="collector")


class CaptureSession(Base):
    __tablename__ = "capture_sessions"
    __table_args__ = (
        CheckConstraint(
            "upload_status IN ('pending_upload', 'uploaded', 'failed')",
            name="capture_sessions_upload_status_check",
        ),
        CheckConstraint(
            "drive_sync_status IN ('not_synced', 'synced', 'failed', 'disabled')",
            name="capture_sessions_drive_sync_status_check",
        ),
        CheckConstraint("char_length(patient_code) >= 3", name="capture_sessions_patient_code_length_check"),
    )

    session_id: Mapped[str] = mapped_column(String(64), primary_key=True)
    patient_code: Mapped[str] = mapped_column(String(64), nullable=False, index=True)
    age_group: Mapped[str] = mapped_column(String(32), nullable=False)
    gender: Mapped[str] = mapped_column(String(32), nullable=False)
    department: Mapped[str] = mapped_column(String(120), nullable=False)
    collector_id: Mapped[UUID] = mapped_column(PostgresUUID(as_uuid=True), ForeignKey("users.id"), nullable=False)
    device_name: Mapped[str] = mapped_column(String(120), nullable=False)
    capture_time: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=text("now()"))
    consent_status: Mapped[bool] = mapped_column(Boolean, nullable=False, server_default=text("false"))
    upload_status: Mapped[str] = mapped_column(String(32), nullable=False, server_default=text("'pending_upload'"))
    drive_sync_status: Mapped[str] = mapped_column(String(32), nullable=False, server_default=text("'not_synced'"))
    drive_file_id: Mapped[str | None] = mapped_column(String(255))
    drive_file_name: Mapped[str | None] = mapped_column(String(255))
    drive_web_link: Mapped[str | None] = mapped_column(Text)
    drive_synced_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True))
    drive_error_message: Mapped[str | None] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=text("now()"))
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=text("now()"))

    collector: Mapped[User] = relationship(back_populates="sessions")
    images: Mapped[list[ImageMetadata]] = relationship(back_populates="session", cascade="all, delete-orphan")
    quality_reports: Mapped[list[QualityReport]] = relationship(back_populates="session", cascade="all, delete-orphan")


class ImageMetadata(Base):
    __tablename__ = "image_metadata"
    __table_args__ = (
        CheckConstraint(
            "image_role IN ('image_1', 'image_2', 'image_3', 'selected', 'extra')",
            name="image_metadata_role_check",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        PostgresUUID(as_uuid=True),
        primary_key=True,
        server_default=text("gen_random_uuid()"),
    )
    session_id: Mapped[str] = mapped_column(
        String(64),
        ForeignKey("capture_sessions.session_id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    image_role: Mapped[str] = mapped_column(String(32), nullable=False)
    file_name: Mapped[str] = mapped_column(String(255), nullable=False)
    storage_path: Mapped[str] = mapped_column(Text, nullable=False)
    client_upload_id: Mapped[str | None] = mapped_column(String(120), unique=True)
    mime_type: Mapped[str] = mapped_column(String(80), nullable=False)
    file_size_bytes: Mapped[int | None] = mapped_column(Integer)
    width: Mapped[int | None] = mapped_column(Integer)
    height: Mapped[int | None] = mapped_column(Integer)
    captured_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=text("now()"))
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=text("now()"))

    session: Mapped[CaptureSession] = relationship(back_populates="images")
    quality_reports: Mapped[list[QualityReport]] = relationship(back_populates="image")


class QualityReport(Base):
    __tablename__ = "quality_reports"
    __table_args__ = (
        CheckConstraint(
            "quality_status IN ('pending', 'passed', 'failed')",
            name="quality_reports_status_check",
        ),
    )

    id: Mapped[UUID] = mapped_column(
        PostgresUUID(as_uuid=True),
        primary_key=True,
        server_default=text("gen_random_uuid()"),
    )
    session_id: Mapped[str] = mapped_column(
        String(64),
        ForeignKey("capture_sessions.session_id", ondelete="CASCADE"),
        nullable=False,
        index=True,
    )
    image_id: Mapped[UUID | None] = mapped_column(
        PostgresUUID(as_uuid=True),
        ForeignKey("image_metadata.id", ondelete="SET NULL"),
    )
    blur_score: Mapped[Decimal | None] = mapped_column(Numeric(10, 2))
    brightness_score: Mapped[Decimal | None] = mapped_column(Numeric(10, 2))
    resolution_width: Mapped[int | None] = mapped_column(Integer)
    resolution_height: Mapped[int | None] = mapped_column(Integer)
    resolution_passed: Mapped[bool | None] = mapped_column(Boolean)
    quality_status: Mapped[str] = mapped_column(String(32), nullable=False, server_default=text("'pending'"))
    message: Mapped[str | None] = mapped_column(Text)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=text("now()"))

    session: Mapped[CaptureSession] = relationship(back_populates="quality_reports")
    image: Mapped[ImageMetadata | None] = relationship(back_populates="quality_reports")
