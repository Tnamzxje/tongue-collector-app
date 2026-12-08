import asyncio
from typing import Literal

import httpx
from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile
from fastapi.responses import JSONResponse

from app.config import get_settings
from app.dependencies import get_current_user

router = APIRouter(tags=["segmentation"])
_inference_slot = asyncio.Semaphore(1)
_max_image_bytes = 15 * 1024 * 1024


@router.post("/segment", dependencies=[Depends(get_current_user)])
async def segment(
    file: UploadFile = File(...),
    detector: Literal["DET-D1", "DET-D2", "DET-D3"] = Form("DET-D1"),
    pipeline: Literal["A1", "A6"] = Form("A6"),
) -> JSONResponse:
    return await forward_segment(file, detector, pipeline)


async def forward_segment(
    file: UploadFile, detector: str, pipeline: str
) -> JSONResponse:
    settings = get_settings()
    if not settings.inference_upstream_url or not settings.inference_api_key:
        raise HTTPException(503, "Máy chủ chưa cấu hình dịch vụ phân đoạn.")
    if file.content_type not in {"image/jpeg", "image/png"}:
        raise HTTPException(415, "Chỉ hỗ trợ ảnh JPEG hoặc PNG.")
    if file.size is not None and file.size > _max_image_bytes:
        raise HTTPException(413, "Ảnh vượt quá giới hạn 15 MB.")
    if _inference_slot.locked():
        raise HTTPException(
            429,
            "Máy chủ đang phân đoạn ảnh khác. Hãy thử lại sau.",
            headers={"Retry-After": "3"},
        )

    async with _inference_slot:
        payload = await file.read(_max_image_bytes + 1)
        if not payload:
            raise HTTPException(400, "Tệp ảnh trống.")
        if len(payload) > _max_image_bytes:
            raise HTTPException(413, "Ảnh vượt quá giới hạn 15 MB.")
        try:
            url = settings.inference_upstream_url.rstrip("/") + "/segment"
            async with httpx.AsyncClient(
                timeout=httpx.Timeout(90, connect=5), trust_env=False
            ) as client:
                response = await client.post(
                    url,
                    headers={"X-Inference-Key": settings.inference_api_key},
                    data={"detector": detector, "pipeline": pipeline},
                    files={"file": ("capture", payload, file.content_type)},
                )
        except httpx.TimeoutException as exc:
            raise HTTPException(504, "Máy chủ phân đoạn xử lý quá lâu. Hãy thử lại.") from exc
        except httpx.RequestError as exc:
            raise HTTPException(503, "Tạm thời không kết nối được dịch vụ phân đoạn.") from exc

    if response.status_code in {400, 413, 415, 422}:
        raise HTTPException(response.status_code, "Ảnh hoặc cấu hình phân đoạn không hợp lệ.")
    if response.status_code == 503:
        raise HTTPException(503, "Mô hình chưa sẵn sàng. Hãy thử lại sau.")
    if not response.is_success:
        raise HTTPException(502, "Dịch vụ phân đoạn trả về lỗi.")
    try:
        result = response.json()
        if not isinstance(result, dict) or result.get("status") not in {"ok", "detector_miss"}:
            raise ValueError("Invalid result")
    except ValueError as exc:
        raise HTTPException(502, "Dịch vụ phân đoạn trả về kết quả không hợp lệ.") from exc
    return JSONResponse(result, headers={"Cache-Control": "no-store"})
