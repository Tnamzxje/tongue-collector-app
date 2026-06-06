# Simplify Image Collection, Ellipse Capture Frame, and Best Image Selection Prompt

## Goal

Simplify the TongueCollect mobile data collection workflow so the final saved dataset contains only the selected best tongue image for each patient/session, with a clean filename based on patient code.

Also improve the camera capture UI by using an ellipse overlay around the tongue/mouth region and saving a cropped image that is tight enough around the tongue without too much surrounding area.

## Current app

The app currently supports:

- Login
- Create session
- Auto patient code
- Device info capture
- Consent flow
- Camera capture
- 3-image capture
- Preview/best image selection
- Upload
- Quality report
- Offline sync
- Admin dashboard
- Session download
- Optional Google Drive sync

## New desired workflow

The collection workflow should be:

```text
Create session
→ Backend generates patient code, e.g. BN0001
→ Open camera
→ Show ellipse overlay around tongue area
→ Capture 3 candidate images
→ Show all 3 images clearly
→ User selects 1 best image
→ App uploads only the selected image
→ Backend stores/downloads/Drive-syncs only that selected image
→ File name should be based on patient code, e.g. BN0001.jpg
```

## Strict scope

Implement only these app/data-collection improvements:

1. Final dataset stores only selected image.
2. Selected image file name follows patient code.
3. Camera overlay is an ellipse around the tongue area.
4. Preview screen allows clear viewing of all 3 captured images.
5. User selects exactly 1 best image before upload.

Do not implement:

- AI diagnosis
- doctor labeling
- annotation tools
- segmentation
- YOLO
- SAM
- disease prediction
- dataset management workflow
- audit logs
- unrelated UI changes

Do not break existing login, session creation, offline sync, dashboard, or Drive sync.

---

# Feature 1: Final saved data should be selected image only

## Current issue

The system may upload/store multiple images per session: image_1, image_2, image_3, selected.

For the current MVP, this is too much. We only need the selected best image in the final saved dataset.

## Desired behavior

After the user captures 3 candidate images and selects the best image:

- Upload only the selected image to backend.
- Store image role as:

```text
selected
```

- Do not upload candidate images unless explicitly needed for debugging.

The final downloaded ZIP / Google Drive ZIP should contain:

```text
SESSION_<session_id>/
  images/
    BN0001.jpg
```

If keeping metadata JSON is still required for internal dashboard, it is acceptable, but the image folder should contain only the selected image.

If the user wants image-only export/download, add a mode or adjust session ZIP so it prioritizes image-only output.

For now, prefer:

```text
images/BN0001.jpg
metadata.json
quality_reports.json
```

But do not include image_1/image_2/image_3 candidate files in ZIP.

---

# Feature 2: Image filename based on patient code

## Desired filename

Use patient code from backend:

```text
BN0001.jpg
BN0002.jpg
BN0003.jpg
```

Do not use `.img` extension because it is not a normal image viewer format.

If the image is JPEG, use `.jpg`.

## Backend requirements

When saving uploaded selected image:

- If image_role is `selected`, save file name as:

```text
<patient_code>.jpg
```

Example:

```text
BN0001.jpg
```

If filename conflict happens, handle safely:

```text
BN0001.jpg
BN0001_2.jpg
```

or overwrite only if it belongs to the same session and same client_upload_id.

Preferred:

- one selected image per session
- retry with same client_upload_id should return existing selected image record, not duplicate

## Dashboard/download/Drive requirements

Dashboard should display selected image as:

```text
BN0001.jpg
```

Download ZIP should contain:

```text
images/BN0001.jpg
```

Google Drive sync should use the same ZIP logic.

---

# Feature 3: Ellipse overlay for tongue capture

## Current issue

The current crop/frame may still produce images that are too wide or include too much surrounding area.

## Desired camera UI

In CameraScreen:

- Show a large ellipse/oval overlay.
- The ellipse should be vertical and centered around the mouth/tongue region.
- Instruction text:

```text
Đặt lưỡi trong vùng elip. Ảnh sẽ được lưu theo vùng này.
```

- Show counter:

```text
Ảnh 1/3
Ảnh 2/3
Ảnh 3/3
```

- Use a visible border color, for example teal/green.
- Darken area outside ellipse slightly if simple to implement.
- Keep camera preview responsive.

## Crop behavior

When image is captured:

- Crop the saved/uploaded image to a rectangular bounding box around the ellipse.
- Do not save an actual ellipse-shaped image with transparent/black corners.
- The saved file should remain normal rectangular JPEG.
- Crop should include the tongue/mouth area with a little padding.
- Avoid too much face/background.

Recommended crop:

```text
target aspect ratio: 4:5 or 3:4 portrait
center crop based on ellipse bounding rectangle
max long side: 1280 px
JPEG quality: 92
```

Do not upscale small images.

If exact mapping between camera preview overlay and raw image is complicated, use a deterministic center crop matching the ellipse ratio as MVP.

Expected result:

- Captured full frame may be 720x1280.
- Saved image can be around 720x960 or similar.
- Tongue/mouth should remain fully visible.
- Image should not include too much unnecessary top/bottom/side background.

---

# Feature 4: Preview all 3 images and select best one

## Desired preview UI

After capturing 3 images, show ImagePreviewScreen:

- Title:

```text
Chọn ảnh tốt nhất
```

- Display all 3 images large enough to inspect.
- User can tap each image to select it.
- Selected image should have:
  - green border
  - badge: Đang chọn
  - maybe check icon

- Add button:

```text
Xem ảnh lớn
```

or allow tapping image to open full-screen preview.

## Full-screen preview

Add simple full-screen image preview if feasible:

- Tap image card → open full-screen view/dialog.
- User can zoom or at least view image larger.
- Buttons:
  - Chọn ảnh này
  - Quay lại

Do not add heavy image gallery packages unless necessary.

## Upload rule

The user must choose exactly 1 image before upload.

Only selected image is uploaded.

---

# Feature 5: Offline sync compatibility

Offline queue should store:

- session info
- selected image path
- selected image client_upload_id
- patient_code if available
- upload status

It should not require candidate image paths after selected image is finalized.

If candidate images are stored temporarily, they can be deleted after selected image is saved for upload.

Do not delete selected image before upload succeeds.

---

# Backend files to inspect

Inspect and update if needed:

```text
backend/app/routers/images.py
backend/app/routers/sessions.py
backend/app/services/storage_service.py
backend/app/services/session_zip_service.py
backend/app/models/core.py
backend/app/schemas/images.py
backend/app/schemas/sessions.py
backend/app/static/dashboard/app.js
backend/app/static/dashboard/styles.css
backend/db/schema.sql
```

---

# Mobile files to inspect

Inspect and update:

```text
mobile/lib/screens/camera_screen.dart
mobile/lib/screens/image_preview_screen.dart
mobile/lib/screens/upload_status_screen.dart
mobile/lib/services/image_standardization_service.dart
mobile/lib/services/image_file_store.dart
mobile/lib/services/offline_upload_store.dart
mobile/lib/state/app_state.dart
mobile/lib/models/captured_image.dart
mobile/lib/models/local_capture_session.dart
mobile/lib/services/api_client.dart
```

---

# Quality check

Quality check should run on selected cropped image.

Because crop may reduce resolution, use practical thresholds:

- 720x960 should pass if blur/brightness are acceptable.
- Do not fail only due to moderate cropped resolution.
- Fail only if very blurry, very dark/bright, or extremely low resolution.

Do not make quality check too strict.

---

# Validation

Run backend checks:

```powershell
cd backend
python -m compileall app
```

If tests exist:

```powershell
python -m pytest
```

Run mobile checks:

```powershell
cd mobile
flutter analyze
flutter test
flutter build apk --debug
```

Manual test:

1. Start backend.
2. Run app on real phone.
3. Create new session.
4. Confirm patient code is auto-generated, e.g. BN0001.
5. Open camera.
6. Confirm ellipse overlay is visible and instruction is clear.
7. Capture 3 images.
8. Confirm preview shows all 3 images.
9. Tap each image and confirm selection changes.
10. Open full-screen preview if implemented.
11. Select 1 best image.
12. Upload.
13. Confirm backend/dashboard shows only selected image.
14. Confirm downloaded ZIP contains only `images/BNxxxx.jpg` plus metadata/quality reports if retained.
15. Confirm Google Drive sync uploads ZIP with only selected image.

## Expected output

Report:

1. Whether candidates are uploaded or only selected image is uploaded.
2. Final image naming format.
3. Crop ratio and crop behavior.
4. Whether fullscreen preview was implemented.
5. Files changed.
6. Commands run and pass/fail.
7. Manual test steps.
8. Any limitations.

## Decision

End with one of:

- IMAGE_COLLECTION_SIMPLIFIED_READY
- NEEDS_REAL_PHONE_CAMERA_TEST
- NOT_READY
