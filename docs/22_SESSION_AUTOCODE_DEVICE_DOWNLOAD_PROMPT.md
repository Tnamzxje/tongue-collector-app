# Session Auto Code, Device Info, and Admin Download Prompt

## Goal

Improve the existing TongueCollect MVP before APK optimization.

Add three practical collection features:

1. Auto-generate anonymized patient codes.
2. Automatically capture device information from the mobile app.
3. Allow admin to download all images and metadata for a session as a ZIP file.

This is still within the data collection MVP scope.

## Current MVP scope

The app is a smartphone-based tongue image data collection system.

Already implemented:

- Collector/admin login
- Session creation
- Anonymized metadata
- Consent flow
- Camera capture
- 3-image capture
- Best-image selection
- Upload to backend
- Quality check
- Offline sync
- Admin dashboard
- Image preview

## Strict rules

Do not implement:

- AI diagnosis
- doctor labeling
- annotation tools
- segmentation
- YOLO
- SAM
- disease prediction
- dataset management phase
- audit logs
- complex hospital EMR integration

Do not change the main collection flow unnecessarily.

Keep changes minimal and stable.

---

# Feature 1: Auto-generate patient_code

## Problem

Currently the user manually enters patient_code.

This should be automatic to reduce data entry errors.

## Desired behavior

When creating a new capture session:

- Mobile should not require the user to type patient_code.
- Backend should generate the next anonymized patient_code.
- Format should be:

```text
BN0001
BN0002
BN0003
...
```

Use BN0001 instead of BN01 to support more than 99 sessions.

## Backend requirements

Update session creation logic:

- If `patient_code` is missing or empty, generate one automatically.
- Generate the next code based on existing sessions.
- Avoid duplicates.
- Keep the field unique if possible.
- Return the generated patient_code in the create session response.

Suggested logic:

```text
Find latest patient_code matching BN###
Extract number
Increment by 1
Format as BN + zero-padded 3 digits
```

If race-condition-safe DB sequence is simple to implement, use that.
If not, use a minimal safe approach suitable for MVP.

## Mobile requirements

Update CreateSessionScreen:

- Remove or disable manual patient_code input.
- Show text: "Mã bệnh nhân sẽ được tạo tự động"
- After session creation, show generated patient_code on confirmation/home/session detail.

Offline behavior:

- If offline session is created locally before backend creation, create a temporary local code like:

```text
LOCAL_BN_PENDING
```

or leave patient_code blank locally.

- When sync succeeds and backend returns official patient_code, update local session with the backend-generated patient_code.

Do not create final BN code on mobile if it can conflict.

---

# Feature 2: Automatically capture device information

## Problem

Device currently appears as "localhost" or manual/default text.

It should reflect the actual phone used for capture.

## Desired behavior

Mobile app should automatically collect device metadata and send it when creating a session.

Recommended fields:

```json
{
  "device_label": "Xiaomi M2012K11AG",
  "device_platform": "android",
  "device_os_version": "Android 13",
  "device_sdk": "33",
  "device_app_install_id": "DEVICE_xxxxxxxx"
}
```

## Privacy rule

Do not collect IMEI, phone number, real serial number, or sensitive hardware identifiers.

Use a locally generated UUID as `device_app_install_id`.

Generate it once, save it locally, and reuse it for future sessions.

## Mobile requirements

Add a small device info service.

Recommended package:

```text
device_info_plus
```

If adding this package, update `pubspec.yaml`.

Create a service such as:

```text
mobile/lib/services/device_info_service.dart
```

It should return:

- manufacturer
- model
- brand if available
- Android version
- SDK version
- locally generated app install ID

If device_info_plus is not available or fails, fallback safely to:

```text
Unknown Android Device
```

## Backend requirements

Update schema/model if needed to store:

- device_label
- device_platform
- device_os_version
- device_sdk
- device_app_install_id

If adding many columns is too much, minimally store:

```text
device_name = "Xiaomi M2012K11AG / Android 13 / DEVICE_xxxxxxxx"
```

Prefer structured fields if the current model structure allows it safely.

## Dashboard requirements

In session detail, show useful device information:

```text
Thiết bị: Xiaomi M2012K11AG
Hệ điều hành: Android 13
Mã thiết bị app: DEVICE_xxxxxxxx
```

Do not show sensitive hardware identifiers.

---

# Feature 3: Admin download session images

## Problem

Admin can preview images but cannot easily download all images from a session.

## Desired behavior

Add a download button in admin dashboard session detail:

```text
Tải phiên này
```

When clicked, download a ZIP file containing:

```text
SESSION_<session_id>/
  metadata.json
  quality_reports.json
  images/
    image_1.jpg
    image_2.jpg
    image_3.jpg
    selected.jpg
```

## Backend requirements

Add protected admin endpoint:

```text
GET /sessions/{session_id}/download
```

or:

```text
GET /dashboard/sessions/{session_id}/download
```

The endpoint should:

- Require valid bearer token.
- Prefer admin role for download.
- Find the session.
- Include all uploaded image files for the session.
- Include metadata JSON.
- Include quality report JSON.
- Return application/zip.
- Use a safe filename such as:

```text
tongue_session_SESSION_1780557007060929.zip
```

Do not expose files outside the storage directory.

Use safe path handling.

## Dashboard requirements

In session detail page, add button:

```text
Tải phiên này
```

Button should call the download endpoint with the current token.

If download fails, show a clear Vietnamese error message.

---

# Tests and validation

Run backend checks:

```powershell
cd backend
python -m compileall app
python -m pytest
```

If pytest does not exist, at least run compile and smoke import.

Run mobile checks:

```powershell
cd mobile
flutter analyze
flutter test
flutter build apk --debug
```

Manual test:

1. Start backend.
2. Login as collector in mobile.
3. Create new session without entering patient_code.
4. Confirm backend returns BN001 or next BN code.
5. Confirm mobile displays generated patient_code.
6. Confirm device info is not "localhost".
7. Capture and upload images.
8. Open admin dashboard.
9. Confirm session detail shows patient_code and device info.
10. Click "Tải phiên này".
11. Confirm ZIP downloads.
12. Open ZIP and verify images + metadata + quality reports are included.

## Expected output

Report:

1. What was implemented
2. Files changed
3. Patient code generation behavior
4. Device info fields collected
5. Download ZIP format
6. Commands run and pass/fail
7. Any existing data migration notes
8. Manual test instructions

## Decision

End with one of:

- SESSION_DEVICE_DOWNLOAD_READY
- NEEDS_MANUAL_TEST
- NOT_READY
