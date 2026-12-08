import re
from dataclasses import dataclass
from pathlib import Path
from uuid import uuid4

from fastapi import UploadFile

from app.config import get_settings


ALLOWED_IMAGE_MIME_TYPES = {
    "image/jpeg": ".jpg",
    "image/png": ".png",
}


@dataclass(frozen=True)
class StoredFile:
    file_name: str
    storage_path: str
    absolute_path: Path
    mime_type: str
    file_size_bytes: int


async def save_image_upload(
    *,
    session_id: str,
    image_role: str,
    upload_file: UploadFile,
    preferred_file_name: str | None = None,
) -> StoredFile:
    settings = get_settings()
    storage_root = settings.resolved_local_storage_path
    session_dir = storage_root / "sessions" / _safe_path_part(session_id)
    session_dir.mkdir(parents=True, exist_ok=True)

    original_name = Path(upload_file.filename or "image").name
    suffix = ALLOWED_IMAGE_MIME_TYPES.get(
        upload_file.content_type or "",
        Path(original_name).suffix.lower(),
    )
    if preferred_file_name:
        preferred_path = Path(preferred_file_name)
        preferred_suffix = preferred_path.suffix.lower() or suffix
        file_name = _available_file_name(
            session_dir,
            _safe_path_part(preferred_path.stem),
            preferred_suffix,
        )
    else:
        file_name = f"{_safe_path_part(image_role)}_{uuid4().hex}{suffix}"
    stored_name = f"{uuid4().hex}{suffix}" if settings.storage_backend == "supabase" else file_name
    target_path = (session_dir / stored_name).resolve()

    _ensure_inside_storage(storage_root.resolve(), target_path)

    file_size = 0
    try:
        with target_path.open("wb") as output:
            while chunk := await upload_file.read(1024 * 1024):
                file_size += len(chunk)
                output.write(chunk)
    except BaseException:
        target_path.unlink(missing_ok=True)
        raise

    return StoredFile(
        file_name=file_name,
        storage_path=str(target_path.relative_to(storage_root.resolve())),
        absolute_path=target_path,
        mime_type=upload_file.content_type or "application/octet-stream",
        file_size_bytes=file_size,
    )


def _safe_path_part(value: str) -> str:
    return re.sub(r"[^A-Za-z0-9_-]+", "_", value).strip("_") or "item"


def _available_file_name(directory: Path, stem: str, suffix: str) -> str:
    safe_suffix = (
        suffix
        if suffix.lower() in {".jpg", ".jpeg", ".png"}
        else ".jpg"
    )
    candidate = f"{stem}{safe_suffix}"
    counter = 2
    while (directory / candidate).exists():
        candidate = f"{stem}_{counter}{safe_suffix}"
        counter += 1
    return candidate


def _ensure_inside_storage(storage_root: Path, target_path: Path) -> None:
    target_path.relative_to(storage_root)
