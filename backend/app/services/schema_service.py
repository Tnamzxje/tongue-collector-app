from sqlalchemy import text
from sqlalchemy.orm import Session


_drive_schema_checked = False


def ensure_drive_sync_schema(db: Session) -> None:
    global _drive_schema_checked
    if _drive_schema_checked:
        return

    db.execute(
        text(
            "ALTER TABLE capture_sessions "
            "ADD COLUMN IF NOT EXISTS drive_sync_status VARCHAR(32) NOT NULL DEFAULT 'not_synced'",
        ),
    )
    db.execute(text("ALTER TABLE capture_sessions ADD COLUMN IF NOT EXISTS drive_file_id VARCHAR(255)"))
    db.execute(text("ALTER TABLE capture_sessions ADD COLUMN IF NOT EXISTS drive_file_name VARCHAR(255)"))
    db.execute(text("ALTER TABLE capture_sessions ADD COLUMN IF NOT EXISTS drive_web_link TEXT"))
    db.execute(text("ALTER TABLE capture_sessions ADD COLUMN IF NOT EXISTS drive_synced_at TIMESTAMPTZ"))
    db.execute(text("ALTER TABLE capture_sessions ADD COLUMN IF NOT EXISTS drive_error_message TEXT"))
    db.execute(
        text(
            "CREATE INDEX IF NOT EXISTS idx_capture_sessions_drive_sync_status "
            "ON capture_sessions(drive_sync_status)",
        ),
    )
    db.commit()
    _drive_schema_checked = True
