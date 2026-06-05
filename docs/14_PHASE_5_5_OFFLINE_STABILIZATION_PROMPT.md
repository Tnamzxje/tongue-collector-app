# Phase 5.5 Offline Sync Stabilization Prompt

## Goal

Stabilize the existing Phase 5 offline sync implementation.

## Current limitations

Phase 5 implemented offline queue, but has these known limitations:

1. Auth tokens are not persisted.
2. Captured image paths are persisted, but image files are not copied into permanent app storage.
3. Retrying after partial upload may duplicate image records.

## Scope

Fix only these issues:

1. Persist auth token locally.
2. Restore logged-in state after app restart.
3. Copy captured images into permanent app document storage before saving local queue.
4. Avoid duplicate upload records during retry if possible.
5. Improve retry behavior after partial upload.

## Do not implement

- AI diagnosis
- Doctor labeling
- Tongue segmentation
- YOLO/SAM
- Disease prediction
- Background sync worker
- New dashboard features

## Mobile requirements

### Token persistence

- Save bearer token after successful login.
- Load token when app starts.
- If token exists, allow user to continue without logging in again.
- Add logout button to clear token and local app session state.

### Permanent image storage

- When images are captured, copy them into app document directory.
- Store the copied file paths in the offline queue.
- Do not rely only on temporary camera cache paths.

### Duplicate prevention

- Add client_upload_id for each image upload.
- Use stable client_upload_id generated locally.
- Send client_upload_id with image upload request.
- Backend should ignore or reuse duplicate client_upload_id if the same image is retried.

## Backend requirements

Only modify backend if needed for duplicate prevention.

Suggested:

- Add client_upload_id field to image records.
- Add unique constraint or lookup by client_upload_id.
- If an image with the same client_upload_id already exists, return the existing image record instead of creating a duplicate.

## Expected output

After implementation, report:

1. What was fixed
2. Files changed
3. How to test app restart token persistence
4. How to test offline image persistence
5. How to test retry without duplicate upload
6. Known limitations
