# Phase 4 Quality Check Prompt

## Goal

Implement Phase 4 only: basic image quality checking for tongue image collection.

Backend and Mobile MVP already exist:

- Backend auth/session/image upload APIs work
- Mobile can login, create session, capture 3 images, select best image, and upload images

## Scope

Add simple quality checks:

1. Blur score
2. Brightness score
3. Resolution check
4. Quality status
5. Save quality report with uploaded image

## Do not implement

- AI diagnosis
- Doctor labeling
- Tongue segmentation
- YOLO/SAM
- Disease prediction
- Complex ML model

## Backend requirements

Add or complete a quality service that computes:

### Blur score

Use Laplacian variance or a simple image sharpness metric.

### Brightness score

Use average pixel intensity.

### Resolution check

Minimum acceptable:

- width >= 1080
- height >= 1080

### Quality status

Return:

- passed
- failed

Also return human-readable messages:

- Image is too blurry
- Image is too dark
- Image is too bright
- Image resolution is too low
- Image quality is acceptable

## API behavior

When image is uploaded via:

POST /images/upload

The backend should:

1. Save image
2. Run quality check
3. Save quality result in database
4. Return image metadata + quality report

Example response:

```json
{
  "image_id": "IMG_000001",
  "session_id": "SESSION_000001",
  "image_path": "storage/sessions/SESSION_000001/image_1.jpg",
  "quality_report": {
    "blur_score": 120.5,
    "brightness_score": 138.2,
    "width": 3024,
    "height": 4032,
    "resolution_passed": true,
    "quality_status": "passed",
    "messages": ["Image quality is acceptable"]
  }
}
```
