# Quality Threshold Tuning Prompt

## Goal

Tune the image quality check so it is practical for smartphone tongue image collection.

Currently, almost all uploaded images are marked as failed because the quality thresholds are too strict, especially resolution. Real phone images are being stored/displayed around 720 x 1280 and are marked failed due to "Image resolution is too low".

This task should adjust quality-check thresholds and status logic only.

## Current problem

Dashboard examples show:

- Blur score around 377-383
- Brightness around 112-114
- Resolution 720 x 1280
- Status: failed / Không đạt
- Reason: image resolution too low

But for MVP collection, 720 x 1280 should be acceptable or at least warning-only, not automatic failure.

## Strict rules

Do not add new product features.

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

Do not change mobile capture flow unless necessary.

Focus only on:

- backend quality thresholds
- quality status logic
- quality messages
- dashboard/mobile display if needed

## Desired quality policy

Use a practical MVP policy:

### Hard fail conditions

An image should fail only if:

1. It is extremely blurry
2. It is extremely dark
3. It is extremely bright / overexposed
4. It has very low resolution

### Resolution policy

Accept common smartphone preview sizes:

- 720 x 1280 should pass
- 1080 x 1920 should pass
- 1280 x 720 should pass

Recommended logic:

- Hard fail only if short side < 600 OR total pixels < 600,000
- Warning if short side is between 600 and 1079
- Pass if short side >= 720 and total pixels is reasonable

For 720 x 1280:

- resolution_passed should be true
- quality_status should be passed if blur/brightness are acceptable

### Blur policy

The current blur scores around 377 should pass.

Recommended:

- Fail only if blur_score < 80
- Warning if blur_score is 80-120
- Pass if blur_score >= 120

### Brightness policy

The current brightness around 112 should pass.

Recommended:

- Fail if brightness_score < 45
- Fail if brightness_score > 225
- Warning if brightness_score is 45-70 or 200-225
- Pass if brightness_score is 70-200

## Quality status design

Keep the response simple but more informative.

Use:

```json
{
  "quality_status": "passed",
  "messages": ["Image quality is acceptable"],
  "warnings": ["Image resolution is moderate but acceptable"]
}
```

If adding `warnings` requires too much schema change, include warnings in `messages` but do not make them fail.

## Backend tasks

Inspect and update:

- backend/app/services/quality_service.py
- backend/app/schemas/images.py if needed
- backend/app/routers/images.py if needed

Make thresholds configurable constants at the top of quality_service.py, for example:

```python
MIN_HARD_FAIL_SHORT_SIDE = 600
MIN_PASS_SHORT_SIDE = 720
MIN_HARD_FAIL_TOTAL_PIXELS = 600_000

BLUR_FAIL_THRESHOLD = 80.0
BLUR_WARNING_THRESHOLD = 120.0

BRIGHTNESS_DARK_FAIL = 45.0
BRIGHTNESS_DARK_WARNING = 70.0
BRIGHTNESS_BRIGHT_WARNING = 200.0
BRIGHTNESS_BRIGHT_FAIL = 225.0
```

Expected behavior:

- 720 x 1280, blur 377, brightness 112 => passed
- 720 x 1280, blur 50, brightness 112 => failed due to blur
- 720 x 1280, blur 377, brightness 30 => failed due to darkness
- 400 x 400 => failed due to very low resolution

## Dashboard/mobile display

If dashboard or mobile only shows passed/failed, keep that behavior.

If messages include warning text, display it normally.

Vietnamese display mapping should remain:

- passed => Đạt
- failed => Không đạt

If warning text exists, display as note but not failed.

## Tests

Add or update backend tests if test structure exists.

At minimum, validate quality service behavior with generated images:

1. 720 x 1280 normal brightness sharp-ish image should pass
2. 400 x 400 image should fail resolution
3. Very dark image should fail brightness
4. Very blurry image should fail blur

Run:

```powershell
cd backend
python -m compileall app
```

If existing pytest exists:

```powershell
python -m pytest
```

Then run mobile checks if needed:

```powershell
cd mobile
flutter analyze
flutter test
```

## Expected output

Report:

1. What thresholds changed
2. Files changed
3. Example quality result for 720 x 1280 image
4. Commands run and pass/fail
5. Whether existing uploaded images need re-upload to get new quality results

## Important note

Existing uploaded images may still show old quality reports stored in database. The new thresholds apply to newly uploaded images unless a reprocessing endpoint is implemented. Do not implement a reprocessing endpoint unless explicitly asked.

## Decision

End with one of:

- QUALITY_THRESHOLDS_TUNED
- NEEDS_MANUAL_REUPLOAD_TEST
- NOT_READY
