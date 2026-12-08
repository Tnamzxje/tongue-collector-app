from html import escape

from fastapi import APIRouter, HTTPException
from fastapi.responses import HTMLResponse

from app.config import get_settings

router = APIRouter(tags=["privacy"])


@router.get("/privacy", response_class=HTMLResponse, include_in_schema=False)
def privacy_policy() -> HTMLResponse:
    settings = get_settings()
    operator, contact, retention = (
        settings.privacy_operator.strip(), settings.privacy_contact.strip(), settings.privacy_retention.strip()
    )
    if not all((operator, contact, retention)):
        raise HTTPException(503, "Chính sách quyền riêng tư đang được thiết lập.")

    drive_text = ""
    if settings.google_drive_enabled:
        drive_text = " Dữ liệu được đồng bộ sang thư mục Google Drive của nhóm khi thực hiện đồng bộ."
    storage_text = ""
    if settings.storage_backend == "supabase":
        storage_text = " Thông tin phiên và ảnh tải lên được lưu trong cơ sở dữ liệu và kho ảnh riêng trên Supabase."

    return HTMLResponse(f"""<!doctype html>
<html lang="vi">
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>Chính sách quyền riêng tư của TongueCollect</title>
<main style="max-width:44rem;margin:2rem auto;padding:0 1rem;font:1rem/1.6 system-ui">
<h1>Chính sách quyền riêng tư của TongueCollect</h1>
<p>Đơn vị vận hành: {escape(operator)}.</p>
<h2>Dữ liệu được xử lý</h2>
<p>Ứng dụng sử dụng email của cộng tác viên để đăng nhập. Khi tạo phiên thu thập,
ứng dụng gửi mã bệnh nhân, nhóm tuổi, giới tính, khoa, thời gian chụp, thông tin
thiết bị và trạng thái đồng ý. Ứng dụng lưu ảnh và phiên chưa đồng bộ trên thiết bị để hỗ trợ làm việc ngoại tuyến.</p>
<h2>Ảnh và mục đích sử dụng</h2>
<p>Ảnh tải lên, thông tin phiên và kết quả kiểm tra chất lượng được dùng cho nghiên cứu và quản lý thu thập.{storage_text}{drive_text}</p>
<p>Yêu cầu phân đoạn chuyển ảnh tới dịch vụ YOLO + SAM để trả mặt nạ. Khi bật chế độ demo Wi-Fi,
ảnh được gửi trực tiếp tới máy demo đã ghép nối trong mạng nội bộ.</p>
<p>Luồng phân đoạn không ghi ảnh vào kho dữ liệu nghiên cứu. Kết quả phân đoạn phục vụ nghiên cứu và không dùng để chẩn đoán.</p>
<h2>Lưu giữ và liên hệ</h2>
<p>{escape(retention)}</p>
<p>Liên hệ {escape(contact)} để hỏi về cách xử lý dữ liệu hoặc gửi yêu cầu xóa.
Cung cấp mã phiên nếu có. Vui lòng không gửi ảnh hoặc mật khẩu qua email.</p>
</main>
</html>""")
