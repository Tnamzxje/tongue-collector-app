# Fix Mobile Stale Image After Retake Prompt

## Goal

Fix a mobile UI bug where old captured images are still displayed after the user retakes new images.

Current observed issue:

- User captures images again on the mobile app.
- Admin dashboard shows the newly uploaded image correctly.
- But on the mobile app preview/selection screen, the old image is still displayed.
- This means backend upload may be correct, but mobile UI/state/cache is stale.

This task is a bug fix only.

## Strict scope

Fix only stale image display after retake / recapture.

Do not add new product features.

Do not implement:

- AI diagnosis
- doctor labeling
- annotation
- segmentation
- YOLO/SAM
- disease prediction
- dataset management
- audit logs
- unrelated UI changes

Do not break:

- login
- session creation
- auto patient code
- device info
- camera capture
- ellipse overlay
- crop/standardization
- pre-upload quality gate
- offline sync
- dashboard
- Google Drive sync

---

# Current expected workflow

The mobile app workflow is:

```text
Create session
→ Capture 3 candidate images
→ Run local quality check
→ Preview all 3 images
→ Select 1 passing image
→ Upload selected image only
```

When user chooses to retake or recapture:

```text
Old candidate images should disappear
Old selected image should be cleared
Old quality results should be cleared
Old local paths should not be reused in UI
New captured images should be shown immediately
```

---

# Bug symptoms

The mobile UI may still show old image because:

1. `candidateImages` or captured image list is not cleared before retake.
2. `selectedImage` is not reset.
3. `qualityResult` is not reset.
4. New standardized/cropped image overwrites the same file path.
5. Flutter `Image.file` cache keeps showing the old bitmap for the same path.
6. Image widgets do not use unique keys.
7. Offline queue/local session state still points to old image paths.

---

# Files to inspect

Inspect and update:

```text
mobile/lib/state/app_state.dart
mobile/lib/screens/camera_screen.dart
mobile/lib/screens/image_preview_screen.dart
mobile/lib/screens/upload_status_screen.dart
mobile/lib/services/image_file_store.dart
mobile/lib/services/image_standardization_service.dart
mobile/lib/services/offline_upload_store.dart
mobile/lib/models/captured_image.dart
mobile/lib/models/local_capture_session.dart
```

---

# Required fixes

## 1. Clear old capture state before retake

When user taps:

```text
Chụp lại
Chụp lại 3 ảnh
Retake
```

the app must clear:

```text
capturedImages / candidateImages
selectedImage
selectedImageIndex
quality results
upload result for previous selected image if still in current flow
temporary local candidate paths if safe
```

Add a clear method if needed:

```dart
void resetCurrentCaptureImages()
```

or similar in `AppState`.

Do not clear logged-in user/session token.

Do not clear the current session metadata unless starting a completely new session.

---

## 2. Use unique file names for every captured candidate

Do not overwrite the same local file path when recapturing.

Each captured/standardized image should use a unique filename such as:

```text
<patient_code>_candidate_1_<timestamp>.jpg
<patient_code>_candidate_2_<timestamp>.jpg
<patient_code>_candidate_3_<timestamp>.jpg
```

The final selected upload can still be sent to backend as:

```text
BN0001.jpg
```

But local temporary image paths should not be reused during preview.

This avoids Flutter image cache showing stale images.

---

## 3. Evict image cache when replacing images

If the same path must be reused for any reason, explicitly evict cache:

```dart
final provider = FileImage(File(path));
await provider.evict();
```

Prefer unique paths first. Use cache eviction as extra safety.

---

## 4. Add keys to Image widgets

In `ImagePreviewScreen`, when displaying `Image.file`, use a unique key:

```dart
Image.file(
  File(image.path),
  key: ValueKey('${image.path}-${image.updatedAtOrClientUploadId}'),
)
```

If the model has no timestamp, add a `createdAtMillis` or use `clientUploadId`.

This ensures Flutter rebuilds the image widget when the file changes.

---

## 5. Reset selected image after retake

After a retake, do not keep the previous selected image.

New behavior:

- If new candidates contain at least one passed image, auto-select the first passed image.
- If all fail, selected image remains null and upload is disabled.

---

## 6. Offline queue should use selected new image only

After retake and final selection:

- Offline queue should store only the newly selected image path.
- It should not store old candidate image paths.
- Old failed/candidate images can be deleted if they are not selected and not needed.

Do not delete the selected image before upload succeeds.

---

## 7. Do not break backend naming

Backend should still store/download selected image as:

```text
BN0001.jpg
```

This prompt focuses on mobile stale UI/local state.

Only touch backend if current backend expects candidate image paths that no longer exist.

---

# Validation

Run:

```powershell
cd mobile
flutter analyze
flutter test
flutter build apk --debug
```

Manual phone test:

1. Start backend.
2. Open app on real phone.
3. Create a new session.
4. Capture 3 images of object A.
5. Go to preview screen and confirm object A images show.
6. Tap `Chụp lại 3 ảnh`.
7. Capture 3 images of object B.
8. Confirm preview now shows object B, not object A.
9. Select a passing image.
10. Upload.
11. Confirm dashboard shows object B.
12. Repeat retake once more and confirm no stale images appear.
13. Test offline mode if possible:
    - capture object C while backend off
    - retake object D
    - sync later
    - dashboard should show object D only.

---

# Expected output

Report:

1. Root cause found.
2. Files changed.
3. Whether image paths are now unique.
4. Whether image cache eviction was added.
5. Whether capture state reset was added.
6. Commands run and pass/fail.
7. Manual test steps.
8. Any limitations.

## Decision

End with one of:

- STALE_IMAGE_RETAKE_FIXED
- NEEDS_REAL_PHONE_RETAKE_TEST
- NOT_READY
