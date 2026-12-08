from pathlib import Path

from fastapi import FastAPI, HTTPException
from fastapi.staticfiles import StaticFiles
from sqlalchemy import text
from sqlalchemy.exc import SQLAlchemyError

from app.config import get_settings
from app.database import get_engine
from app.routers import auth, dashboard, google_drive, images, privacy, segmentation, sessions

settings = get_settings()

production = settings.app_env == "production"
app = FastAPI(
    title=settings.app_name,
    version=settings.app_version,
    openapi_url=None if production else "/openapi.json",
)


@app.get("/health", tags=["system"])
def health_check() -> dict[str, str]:
    if settings.storage_backend == "supabase":
        try:
            with get_engine().connect() as connection:
                connection.execute(text("SELECT id FROM users LIMIT 1"))
        except (SQLAlchemyError, RuntimeError) as exc:
            raise HTTPException(503, "Application database is unavailable.") from exc
    return {
        "status": "ok",
        "app_env": settings.app_env,
        "storage_backend": settings.storage_backend,
    }


app.include_router(auth.router)
app.include_router(sessions.router)
app.include_router(images.router)
app.include_router(segmentation.router)
app.include_router(privacy.router)
app.include_router(google_drive.router)
app.include_router(dashboard.router)

dashboard_static_dir = Path(__file__).resolve().parent / "static" / "dashboard"
if dashboard_static_dir.exists():
    app.mount("/admin", StaticFiles(directory=dashboard_static_dir, html=True), name="admin")
