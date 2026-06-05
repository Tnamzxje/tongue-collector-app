# Phase 5 Offline Sync Prompt

## Goal

Implement Phase 5 only: offline local saving and sync queue for the mobile app.

## Current status

Backend MVP works.
Mobile MVP works.
Image quality check works after upload.

## Scope

Add offline-first behavior to the mobile app:

1. Save capture session locally before upload
2. Save captured image file paths locally
3. Mark session as pending_upload when offline or upload fails
4. Show pending upload list
5. Retry upload when user taps sync
6. Update status to uploaded after successful sync

## Do not implement

- AI diagnosis
- Doctor labeling
- Tongue segmentation
- YOLO/SAM
- Disease prediction
- Complex background sync service

## Mobile requirements

Add or update:

- Local storage service
- Pending upload queue
- Upload status persistence
- Simple sync button
- Pending sessions screen or section on HomeScreen

## Session statuses

Use:

- draft
- captured
- pending_upload
- uploading
- uploaded
- upload_failed

## UI requirements

Use Vietnamese labels:

- Chưa đồng bộ
- Đang đồng bộ
- Đã đồng bộ
- Đồng bộ thất bại
- Thử đồng bộ lại

## Important rules

- Keep it simple.
- Manual sync is enough for MVP.
- Do not add complex background workers.
- Do not modify backend unless absolutely necessary.
- Preserve existing login, capture, preview, upload, and quality display behavior.

## Expected output

After implementation, report:

1. What was implemented
2. Files changed
3. How to run/test offline mode
4. Known limitations
5. What remains for next phase
