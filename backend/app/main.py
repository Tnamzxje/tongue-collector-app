from pathlib import Path

from fastapi import FastAPI
from fastapi.staticfiles import StaticFiles

from app.config import get_settings
from app.routers import auth, dashboard, google_drive, images, sessions

settings = get_settings()

app = FastAPI(title=settings.app_name, version=settings.app_version)


@app.get("/health", tags=["system"])
def health_check() -> dict[str, str]:
    return {
        "status": "ok",
        "app_env": settings.app_env,
        "storage_backend": settings.storage_backend,
    }


app.include_router(auth.router)
app.include_router(sessions.router)
app.include_router(images.router)
app.include_router(google_drive.router)
app.include_router(dashboard.router)

dashboard_static_dir = Path(__file__).resolve().parent / "static" / "dashboard"
if dashboard_static_dir.exists():
    app.mount("/admin", StaticFiles(directory=dashboard_static_dir, html=True), name="admin")
