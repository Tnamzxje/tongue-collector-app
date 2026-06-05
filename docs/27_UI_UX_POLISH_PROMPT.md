# UI/UX Polish Prompt

## Goal

Improve the visual design and usability of TongueCollect Mobile and the simple admin dashboard while preserving the existing MVP functionality.

This task is UI/UX polish only.

The app is already functionally working:

- Login
- Session creation
- Auto patient code
- Device info capture
- Consent flow
- Camera capture
- Standardized image crop if implemented
- Preview/best image selection
- Upload
- Quality report
- Offline sync
- Admin dashboard
- Session download

## Design direction

Use a clean, modern medical/research data collection style:

- Calm
- Trustworthy
- Minimal
- Easy to use in hospital workflow
- Vietnamese-first UI
- Large touch targets
- Clear status messages
- No technical error messages shown directly to users

Use Material 3 design principles where possible.
Flutter supports Material Design and Material 3 component styling.

## Visual style

### Color palette

Use a consistent palette:

```text
Primary: #00796B or #00897B
Primary dark: #005B4F
Background: #F7FAF9
Surface/Card: #FFFFFF
Border: #E0E7E5
Text primary: #1F2933
Text secondary: #607D8B
Success: #2E7D32
Warning: #F9A825
Error: #C62828
```

Do not use too many colors.

### Shape and spacing

- Card radius: 16-20
- Button radius: 16-24
- Screen padding: 20-24
- Card padding: 16-20
- Use consistent vertical spacing
- Avoid cramped forms

### Typography

Use clear hierarchy:

- Screen title: large and bold
- Section title: medium bold
- Body text: readable
- Helper text: muted secondary color
- Error text: concise and Vietnamese

Do not use tiny text for important instructions.

---

# Mobile UI tasks

Inspect and polish these files:

```text
mobile/lib/main.dart
mobile/lib/widgets/
mobile/lib/screens/login_screen.dart
mobile/lib/screens/home_screen.dart
mobile/lib/screens/create_session_screen.dart
mobile/lib/screens/capture_guide_screen.dart
mobile/lib/screens/camera_screen.dart
mobile/lib/screens/image_preview_screen.dart
mobile/lib/screens/upload_status_screen.dart
mobile/lib/state/app_state.dart
mobile/lib/services/api_client.dart
```

Create reusable widgets if helpful:

```text
mobile/lib/widgets/app_card.dart
mobile/lib/widgets/status_badge.dart
mobile/lib/widgets/section_header.dart
mobile/lib/widgets/primary_action_button.dart
```

Keep changes minimal and stable.

---

# 1. App theme

Update app theme to use Material 3 if not already:

```dart
ThemeData(
  useMaterial3: true,
  colorScheme: ColorScheme.fromSeed(seedColor: Color(0xFF00796B)),
)
```

Set consistent:

- scaffoldBackgroundColor
- input decoration theme
- elevated button theme
- outlined button theme
- card theme
- snackbar theme

Do not introduce heavy UI packages.

---

# 2. Login screen

Improve login screen:

- Centered medical/research icon or existing icon
- App name: TongueCollect
- Subtitle: Ứng dụng thu thập ảnh lưỡi
- Form inside clean white card
- Email and password fields with icons
- Primary button: Đăng nhập
- Error messages should be user-friendly Vietnamese

Do not show raw error like:

```text
ClientException with SocketException...
```

Map network errors to:

```text
Không thể kết nối máy chủ. Vui lòng kiểm tra Wi-Fi hoặc địa chỉ backend.
```

Map auth errors to:

```text
Email hoặc mật khẩu không đúng.
```

---

# 3. Home screen

Improve HomeScreen:

- Header: Trang chủ
- User info card: Người dùng / vai trò
- Data privacy reminder card:
  - Chỉ dùng mã bệnh nhân ẩn danh
  - Không nhập tên hoặc số điện thoại

- Sync summary cards:
  - Đã đồng bộ
  - Chờ đồng bộ
  - Lỗi đồng bộ

- Clear primary button:
  - - Tạo phiên mới

- Sync list should be readable:
  - patient code
  - status badge
  - capture time
  - retry button if failed/pending

- Refresh button should not cause freeze
- Disable repeated taps while loading

---

# 4. Create session screen

Improve create session form:

- Section: Thông tin phiên
- Show patient code as:
  - Mã bệnh nhân sẽ được tạo tự động

- Fields:
  - Nhóm tuổi
  - Giới tính
  - Khoa

- Device info:
  - Hiển thị thiết bị sẽ được ghi nhận tự động

- Consent card:
  - checkbox
  - text: Người tham gia đồng ý sử dụng ảnh lưỡi cho mục đích nghiên cứu, dữ liệu được ẩn danh.

- Button:
  - Tiếp tục

- Form validation should be friendly.

---

# 5. Capture guide screen

Improve capture guide:

- Title: Hướng dẫn chụp ảnh lưỡi
- Checklist cards:
  - Ngồi thẳng, giữ điện thoại ổn định
  - Đưa lưỡi tự nhiên, không gồng
  - Đặt lưỡi trong khung
  - Đảm bảo đủ sáng
  - Không để răng/môi che quá nhiều

- Add note:
  - Ứng dụng sẽ chụp 3 ảnh và chọn ảnh tốt nhất để tải lên.

- Button:
  - Bắt đầu chụp

---

# 6. Camera screen

Improve camera UX:

- Clear overlay matching crop area
- Instruction text:
  - Đặt lưỡi trong khung. Ảnh sẽ được cắt theo vùng này.

- Counter:
  - Ảnh 1/3

- Big capture button
- Secondary button:
  - Chụp lại ảnh cuối

- Avoid blocking UI during camera init.
- Show loading indicator while camera initializes.
- Show friendly error if camera permission is denied.

---

# 7. Image preview screen

Improve preview screen:

- Title: Chọn ảnh tốt nhất
- Show 3 images in cards
- Selected image has:
  - green border
  - badge: Đang chọn

- Buttons:
  - Tải lên
  - Chụp lại

- Show note:
  - Ảnh được chọn sẽ được dùng làm ảnh chính của phiên.

---

# 8. Upload status screen

Improve upload status:

- Overall status card:
  - Đang tải lên
  - Đã tải lên
  - Có lỗi khi tải lên

- Each image card:
  - image label
  - status badge: Đạt / Không đạt
  - blur, brightness, resolution
  - warning/error messages

- If backend is offline:
  - Phiên đã được lưu offline. Bạn có thể đồng bộ lại sau.

- Retry button:
  - Thử đồng bộ lại

- Do not show raw exception text directly unless in debug logs.

---

# Admin dashboard UI tasks

Inspect:

```text
backend/app/static/dashboard/index.html
backend/app/static/dashboard/styles.css
backend/app/static/dashboard/app.js
```

Polish without changing backend logic.

## Dashboard improvements

- Clean header:
  - TongueCollect
  - Dashboard thu thập ảnh lưỡi

- Summary cards:
  - Tổng phiên
  - Đã tải lên
  - Chờ/lỗi
  - Ảnh đạt
  - Ảnh không đạt

- Session list:
  - readable cards or table
  - patient code
  - created time
  - status badge

- Session detail:
  - metadata grid
  - device info
  - image grid
  - download button clear: Tải phiên này

- Quality status badges:
  - Đạt: green
  - Không đạt: red
  - Cảnh báo: yellow if used

- ZIP download errors should show Vietnamese message.

Do not add React or new frontend framework.

---

# Error message cleanup

Search mobile code for raw exception display.

Replace raw technical messages with friendly Vietnamese messages.

Keep debugPrint logs for technical details.

Recommended user-facing messages:

```text
Không thể kết nối máy chủ. Vui lòng kiểm tra Wi-Fi hoặc địa chỉ backend.
Phiên đã được lưu offline. Bạn có thể đồng bộ lại sau.
Email hoặc mật khẩu không đúng.
Không thể mở camera. Vui lòng cấp quyền camera.
Không thể tải ảnh lên. Vui lòng thử lại.
```

---

# Validation

Run:

```powershell
cd mobile
flutter analyze
flutter test
flutter build apk --debug
```

If dashboard files changed, run backend compile:

```powershell
cd backend
python -m compileall app
```

Manual test:

1. App opens without freeze.
2. Login screen looks clean.
3. Invalid backend shows friendly Vietnamese error.
4. Create session screen no longer feels cluttered.
5. Capture guide is clear.
6. Camera overlay is readable.
7. Preview selected image is clear.
8. Upload status is understandable.
9. Dashboard looks cleaner and still downloads sessions.
10. No existing functionality is broken.

## Expected output

Report:

1. Design approach used
2. Files changed
3. Screens improved
4. Error messages improved
5. Commands run and pass/fail
6. Manual test checklist
7. Any limitations

## Decision

End with one of:

- UI_UX_POLISHED
- NEEDS_MANUAL_VISUAL_REVIEW
- NOT_READY
