# Standardized Tongue Image Crop Prompt

## Goal

Improve the captured/downloaded image format so that tongue images are standardized around the mouth/tongue region instead of saving the full wide camera frame.

Current issue:

Images downloaded or previewed from dashboard are too wide / include too much surrounding area, even though the mobile camera UI asks users to place the tongue inside an overlay region.

We need the saved/uploaded image to better match the capture guide overlay.

## Current MVP scope

The app is a smartphone-based tongue image data collection system.

Already implemented:

- Mobile login
- Session creation
- Auto patient code / device info if already implemented
- Camera capture
- 3-image capture
- Best image selection
- Upload to backend
- Quality check
- Offline sync
- Admin dashboard
- Session image preview/download

## Strict rules

Do not implement:

- AI diagnosis
- doctor labeling
- annotation
- segmentation
- YOLO
- SAM
- disease prediction
- dataset management
- audit logs

Do not add complex computer vision.

This task is only about image standardization/cropping based on the capture frame.

---

# Desired behavior

When a user captures an image:

1. Keep or preserve the raw camera image if feasible.
2. Create a standardized cropped image centered on the tongue/mouth capture frame.
3. Upload the standardized cropped image for dashboard preview, quality check, and session download.
4. Make the crop match the visible camera overlay as much as possible.
5. Avoid stretching or distorting the image.
6. Keep image orientation correct.

Dashboard and downloaded images should show a tighter portrait crop around the mouth/tongue area, not a wide full-frame image.

---

# Image crop policy

For MVP, use a simple deterministic crop, not AI.

Recommended:

- Use center crop.
- Use portrait aspect ratio.
- Recommended crop aspect ratio: 3:4 or 4:5.
- Crop should keep the central mouth/tongue region.
- Resize output to a reasonable max dimension, for example:
  - max long side: 1280 px
  - JPEG quality: 90-95

- Do not upscale small images.

Example:

If raw image is 720 x 1280:

- Keep portrait orientation.
- Crop central region matching overlay ratio.
- Output can remain around 720 x 960 or similar depending on chosen ratio.

If raw image is landscape:

- Center crop to portrait ROI if possible.
- Preserve orientation metadata or rotate correctly.

---

# Mobile implementation

Inspect:

- mobile/lib/screens/camera_screen.dart
- mobile/lib/services/image_file_store.dart
- mobile/lib/models/captured_image.dart
- mobile/lib/state/app_state.dart
- mobile/lib/screens/image_preview_screen.dart
- mobile/lib/screens/upload_status_screen.dart
- mobile/pubspec.yaml

Add a service if useful:

```text
mobile/lib/services/image_standardization_service.dart
```

Suggested package:

```text
image
```

Use the Dart `image` package to:

- read captured image bytes
- decode image
- apply orientation if supported
- center crop to target aspect ratio
- resize if needed
- encode JPEG with quality around 92
- save as a new standardized image file in app document storage

Do not perform heavy image processing inside widget build().
Run image standardization after capture or when copying image into app storage.

---

# Overlay alignment

Update the camera overlay so the user understands what area will be kept.

Requirements:

- Overlay should visually match the standardized crop ratio.
- Add instruction text:
  - "Đặt lưỡi trong khung. Ảnh sẽ được cắt theo vùng này."

- Keep UI simple.
- Do not block camera preview.

---

# Raw vs cropped image handling

Preferred behavior:

- Store both:
  - raw_image_path locally for traceability if simple
  - standardized_image_path for upload/preview/download

- Upload standardized image by default.

If storing both is too complex, at minimum:

- Replace the copied local image with the standardized cropped image before upload.
- Do not crop before the user sees preview.
- Preview should show the standardized image that will be uploaded.

Do not delete pending images before upload succeeds.

---

# Backend/dashboard behavior

If backend already stores uploaded images only:

- No major backend change is required if mobile uploads standardized images.
- Dashboard will naturally preview standardized images.
- Download ZIP will naturally include standardized images.

If backend stores image role/name:

- Name standardized files clearly:
  - image_1_standardized.jpg
  - image_2_standardized.jpg
  - image_3_standardized.jpg
  - selected_standardized.jpg

Do not add a new dataset management feature.

---

# Quality check behavior

Quality check should run on the uploaded standardized image.

Because crop changes resolution, make sure current quality thresholds still accept practical cropped images.

Expected:

- A standardized crop around 720 x 960 should pass if blur and brightness are acceptable.
- Do not fail only because image is no longer 720 x 1280.

If necessary, adjust the resolution threshold consistently with the previous quality threshold tuning:

- Hard fail only if short side < 600 or total pixels < 600,000.
- Warning for moderate resolution, but not automatic fail.

---

# Tests and validation

Run:

```powershell
cd mobile
flutter analyze
flutter test
flutter build apk --debug
```

If backend quality service needs adjustment:

```powershell
cd backend
python -m compileall app
python -m pytest
```

Manual test:

1. Run backend.
2. Run app on real phone.
3. Open camera.
4. Confirm overlay clearly shows crop region.
5. Capture 3 images.
6. Preview images.
7. Confirm preview shows tighter crop around mouth/tongue.
8. Upload.
9. Open dashboard.
10. Confirm dashboard preview is not too wide.
11. Download session ZIP.
12. Confirm downloaded images are standardized/cropped.
13. Confirm quality report still works.

---

# Expected output

Report:

1. What crop ratio was chosen and why
2. Whether raw images are preserved or only standardized images are uploaded
3. Files changed
4. Commands run and pass/fail
5. Manual test steps
6. Any limitations

## Decision

End with one of:

- STANDARDIZED_CROP_READY
- NEEDS_MANUAL_CAMERA_TEST
- NOT_READY
