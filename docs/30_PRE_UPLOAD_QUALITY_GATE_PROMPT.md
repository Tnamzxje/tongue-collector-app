# Pre-upload Quality Gate Prompt

## Goal

Improve the TongueCollect image collection flow so low-quality images are detected before upload.

Currently, the app captures 3 images, lets the user select one image, uploads it, and only then the backend/dashboard shows whether the image passed or failed quality check.

This causes bad images to still enter the backend/dashboard.

New desired behavior:

```text
Capture 3 candidate images
→ Check quality for all 3 images on the phone
→ Show quality status for each image in preview screen
→ Allow user to select only a passing image
→ If no image passes, require retake
→ Upload only the selected passing image
```

## Strict scope

Implement only pre-upload image quality checking and selection gating.

Do not implement:

- AI diagnosis
- doctor labeling
- annotation
- segmentation
- YOLO/SAM
- disease prediction
- dataset management
- audit logs
- unrelated dashboard changes

Do not break:

- login
- session creation
- auto patient code
- device info
- camera capture
- image crop/standardization
- offline sync
- backend upload
- dashboard
- Google Drive sync

---

# Current workflow

The app currently:

- captures 3 candidate images
- shows preview screen
- user selects best image
- uploads selected image
- backend performs quality check after upload

## New workflow

The new flow should be:

1. User captures 3 images.
2. App standardizes/crops images as currently implemented.
3. App runs local quality check for each candidate image.
4. Preview screen shows all 3 images with quality result.
5. User can only select images with `quality_status = passed`.
6. If selected image fails quality, upload button is disabled.
7. If all 3 images fail, show clear retake message and button:
   - `Chụp lại 3 ảnh`

8. Upload only the selected passing image.
9. Backend still runs its own quality check after upload as final validation.

---

# Mobile quality check

Add or update a mobile quality service:

```text
mobile/lib/services/mobile_quality_service.dart
```

or reuse existing image standardization service if appropriate.

The mobile quality check should compute:

- brightness_score
- blur_score or sharpness_score
- width
- height
- resolution_passed
- quality_status
- messages

Use the same practical thresholds as backend as much as possible.

## Recommended thresholds

Use MVP-friendly thresholds:

```text
Resolution:
- Hard fail if short side < 600
- Hard fail if total pixels < 600,000
- 691 x 922 should pass resolution

Brightness:
- Fail if brightness_score < 45
- Fail if brightness_score > 225
- Warning if 45-70 or 200-225
- Pass if 70-200

Blur / sharpness:
- Fail if blur_score < 80
- Warning if 80-120
- Pass if >= 120
```

Example from dashboard:

```text
Độ nét: 301.64
Độ sáng: 44.14
Kích thước: 691 x 922
Result: failed because image is too dark
```

This behavior is correct. Such image should not be selectable/uploadable.

## Blur implementation note

If exact Laplacian variance is already implemented in backend Python, implement a similar lightweight Dart version.

If exact Laplacian is too heavy, use a simple edge/gradient variance approximation.

Do not block UI thread for long. If needed, use `compute()` to process image bytes in isolate.

---

# Candidate quality model

Add or update model:

```text
mobile/lib/models/image_quality_result.dart
```

Suggested fields:

```dart
class ImageQualityResult {
  final double blurScore;
  final double brightnessScore;
  final int width;
  final int height;
  final bool resolutionPassed;
  final String qualityStatus; // passed / failed
  final List<String> messages;
}
```

Each captured image should carry its quality result:

```dart
CapturedImage(
  path: ...,
  clientUploadId: ...,
  qualityResult: ...
)
```

---

# Preview screen requirements

Update:

```text
mobile/lib/screens/image_preview_screen.dart
```

## Display

Show all 3 candidate images clearly.

For each image card show:

- Ảnh 1 / Ảnh 2 / Ảnh 3
- Badge:
  - Đạt
  - Không đạt

- Brightness
- Blur/sharpness
- Resolution
- Messages

Example:

```text
Ảnh 1
Không đạt
Độ sáng: 44.14
Độ nét: 301.64
Kích thước: 691 x 922
Lý do: Ảnh quá tối
```

## Selection behavior

- Passing images can be selected.
- Failed images cannot be selected.
- If user taps failed image, show SnackBar:

```text
Ảnh này không đạt chất lượng. Vui lòng chọn ảnh khác hoặc chụp lại.
```

- If at least one image passes, auto-select the first passing image.
- If no image passes, show:

```text
Cả 3 ảnh đều chưa đạt chất lượng. Vui lòng chụp lại.
```

and show button:

```text
Chụp lại 3 ảnh
```

## Upload button behavior

- Upload button enabled only when selected image exists and passes quality.
- Button label:

```text
Tải ảnh đã chọn lên
```

- If no passing image:

```text
Không thể tải lên
```

or hide upload button.

---

# Camera flow requirements

When user chooses retake:

- Return to CameraScreen.
- Clear old candidate images.
- Capture 3 new images.
- Run quality check again.
- Return to preview.

Do not upload failed images.

---

# Offline sync requirements

Offline queue should only store the selected passing image.

Do not store failed candidate images permanently.

If user captures 3 images and only 1 passes:

- Keep selected passing image for upload/retry.
- Candidate images can be deleted after selection if safe.

Do not delete the selected image before successful upload.

---

# Backend behavior

Backend quality check should remain.

Backend should still validate uploaded image quality and store quality report.

If backend marks uploaded image as failed due to stricter backend rule, show failed result after upload. But ideally mobile thresholds and backend thresholds should be aligned.

Do not remove backend quality check.

---

# User-friendly error messages

Do not show raw exceptions in UI.

Use Vietnamese messages:

```text
Ảnh quá tối. Vui lòng chụp lại ở nơi đủ sáng.
Ảnh quá mờ. Vui lòng giữ điện thoại ổn định và chụp lại.
Độ phân giải ảnh quá thấp. Vui lòng chụp lại.
Ảnh quá sáng. Vui lòng tránh ánh sáng chiếu trực tiếp.
Ảnh đạt chất lượng.
```

---

# Files to inspect

Inspect and update:

```text
mobile/lib/screens/camera_screen.dart
mobile/lib/screens/image_preview_screen.dart
mobile/lib/screens/upload_status_screen.dart
mobile/lib/services/image_standardization_service.dart
mobile/lib/services/image_file_store.dart
mobile/lib/services/offline_upload_store.dart
mobile/lib/services/api_client.dart
mobile/lib/state/app_state.dart
mobile/lib/models/captured_image.dart
mobile/lib/models/local_capture_session.dart
mobile/lib/models/image_upload_result.dart
mobile/pubspec.yaml
```

If backend thresholds need alignment, inspect:

```text
backend/app/services/quality_service.py
```

Only change backend thresholds if they conflict with mobile and cause valid pre-checked images to fail after upload.

---

# Validation

Run mobile checks:

```powershell
cd mobile
flutter analyze
flutter test
flutter build apk --debug
```

Run backend compile if backend quality threshold is touched:

```powershell
cd backend
python -m compileall app
```

Manual test on phone:

1. Start backend.
2. Open app on phone.
3. Create session.
4. Capture 3 intentionally bad images in dark lighting.
5. Confirm preview marks all 3 as Không đạt.
6. Confirm upload is disabled.
7. Tap Chụp lại 3 ảnh.
8. Capture 3 better images.
9. Confirm at least one image shows Đạt.
10. Confirm failed images cannot be selected.
11. Select a passing image.
12. Upload.
13. Confirm dashboard shows only selected image.
14. Confirm backend quality result matches.

---

# Expected output

Report:

1. Whether local pre-upload quality check was added.
2. Quality thresholds used.
3. Whether failed images are blocked from upload.
4. Whether first passing image is auto-selected.
5. Files changed.
6. Commands run and pass/fail.
7. Manual test steps.
8. Any limitations.

## Decision

End with one of:

- PRE_UPLOAD_QUALITY_GATE_READY
- NEEDS_REAL_PHONE_QUALITY_TEST
- NOT_READY
