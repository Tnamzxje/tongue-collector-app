CREATE EXTENSION IF NOT EXISTS pgcrypto;

CREATE TABLE IF NOT EXISTS users (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    email VARCHAR(255) NOT NULL UNIQUE,
    password_hash TEXT NOT NULL,
    role VARCHAR(32) NOT NULL CHECK (role IN ('collector', 'admin')),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS capture_sessions (
    session_id VARCHAR(64) PRIMARY KEY,
    patient_code VARCHAR(64) NOT NULL,
    age_group VARCHAR(32) NOT NULL,
    gender VARCHAR(32) NOT NULL,
    department VARCHAR(120) NOT NULL,
    collector_id UUID NOT NULL REFERENCES users(id),
    device_name VARCHAR(120) NOT NULL,
    capture_time TIMESTAMPTZ NOT NULL DEFAULT now(),
    consent_status BOOLEAN NOT NULL DEFAULT false,
    upload_status VARCHAR(32) NOT NULL DEFAULT 'pending_upload'
        CHECK (upload_status IN ('pending_upload', 'uploaded', 'failed')),
    drive_sync_status VARCHAR(32) NOT NULL DEFAULT 'not_synced'
        CHECK (drive_sync_status IN ('not_synced', 'synced', 'failed', 'disabled')),
    drive_file_id VARCHAR(255),
    drive_file_name VARCHAR(255),
    drive_web_link TEXT,
    drive_synced_at TIMESTAMPTZ,
    drive_error_message TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    updated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (char_length(patient_code) >= 3)
);

CREATE TABLE IF NOT EXISTS image_metadata (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id VARCHAR(64) NOT NULL REFERENCES capture_sessions(session_id) ON DELETE CASCADE,
    image_role VARCHAR(32) NOT NULL
        CHECK (image_role IN ('image_1', 'image_2', 'image_3', 'selected', 'extra')),
    file_name VARCHAR(255) NOT NULL,
    storage_path TEXT NOT NULL,
    client_upload_id VARCHAR(120),
    mime_type VARCHAR(80) NOT NULL,
    file_size_bytes INTEGER,
    width INTEGER,
    height INTEGER,
    captured_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE IF NOT EXISTS quality_reports (
    id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
    session_id VARCHAR(64) NOT NULL REFERENCES capture_sessions(session_id) ON DELETE CASCADE,
    image_id UUID REFERENCES image_metadata(id) ON DELETE SET NULL,
    blur_score NUMERIC(10, 2),
    brightness_score NUMERIC(10, 2),
    resolution_width INTEGER,
    resolution_height INTEGER,
    resolution_passed BOOLEAN,
    quality_status VARCHAR(32) NOT NULL DEFAULT 'pending'
        CHECK (quality_status IN ('pending', 'passed', 'failed')),
    message TEXT,
    created_at TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_capture_sessions_patient_code
    ON capture_sessions(patient_code);

CREATE INDEX IF NOT EXISTS idx_capture_sessions_upload_status
    ON capture_sessions(upload_status);

CREATE INDEX IF NOT EXISTS idx_capture_sessions_drive_sync_status
    ON capture_sessions(drive_sync_status);

CREATE INDEX IF NOT EXISTS idx_image_metadata_session_id
    ON image_metadata(session_id);

CREATE UNIQUE INDEX IF NOT EXISTS idx_image_metadata_client_upload_id
    ON image_metadata(client_upload_id)
    WHERE client_upload_id IS NOT NULL;

CREATE INDEX IF NOT EXISTS idx_quality_reports_session_id
    ON quality_reports(session_id);
