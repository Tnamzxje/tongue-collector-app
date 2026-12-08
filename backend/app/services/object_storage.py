import logging
from pathlib import Path
from urllib.parse import quote
from uuid import uuid4

import httpx

from app.config import get_settings
from app.services.storage_service import ALLOWED_IMAGE_MIME_TYPES, StoredFile

log = logging.getLogger(__name__)
OBJECT_PREFIX = "supabase:"


class ObjectStorageUnavailable(Exception):
    pass


def store_cloud_image(file: StoredFile) -> str:
    object_name = f"captures/{uuid4().hex}{ALLOWED_IMAGE_MIME_TYPES[file.mime_type]}"
    try:
        with file.absolute_path.open("rb") as body:
            _request("POST", object_name, content=body.read(), content_type=file.mime_type)
    except ObjectStorageUnavailable:
        # An upload can finish remotely even when the response is lost.
        discard_cloud_image(OBJECT_PREFIX + object_name)
        raise
    return OBJECT_PREFIX + object_name


def discard_cloud_image(storage_path: str) -> None:
    try:
        _request("DELETE", storage_path.removeprefix(OBJECT_PREFIX))
    except FileNotFoundError:
        pass
    except ObjectStorageUnavailable:
        log.warning("An unreferenced capture object could not be deleted: %s", storage_path)


def local_image_path(storage_path: str) -> Path:
    root = get_settings().resolved_local_storage_path.resolve()
    path = (root / storage_path.replace("\\", "/")).resolve()
    path.relative_to(root)
    if not path.is_file():
        raise FileNotFoundError(storage_path)
    return path


def read_image_bytes(storage_path: str) -> bytes:
    if storage_path.startswith(OBJECT_PREFIX):
        return _request("GET", storage_path.removeprefix(OBJECT_PREFIX)).content
    return local_image_path(storage_path).read_bytes()


def _request(
    method: str, object_name: str, *, content: bytes | None = None, content_type: str | None = None
) -> httpx.Response:
    settings = get_settings()
    if not settings.supabase_service_role_key or not settings.supabase_url:
        raise ObjectStorageUnavailable("Image storage is not configured.")
    key = settings.supabase_service_role_key.get_secret_value()
    headers = {"apikey": key}
    if not key.startswith("sb_secret_"):
        # Legacy service-role JWTs also authenticate as a bearer token.
        headers["Authorization"] = f"Bearer {key}"
    if content_type:
        headers.update({"Content-Type": content_type, "x-upsert": "false"})
    bucket = quote(settings.supabase_bucket, safe="")
    endpoint = "object/authenticated" if method == "GET" else "object"
    path = quote(object_name, safe="/")
    url = f"{settings.supabase_url.rstrip('/')}/storage/v1/{endpoint}/{bucket}/{path}"
    try:
        response = httpx.request(
            method, url, headers=headers, content=content,
            timeout=httpx.Timeout(25, connect=5), trust_env=False,
        )
    except httpx.RequestError as exc:
        raise ObjectStorageUnavailable("Image storage is temporarily unavailable.") from exc
    if response.status_code == 404 and method in {"GET", "DELETE"}:
        raise FileNotFoundError(object_name)
    if not response.is_success:
        log.warning("Image storage %s returned HTTP %d", method, response.status_code)
        raise ObjectStorageUnavailable("Image storage is temporarily unavailable.")
    return response
