# TongueCollect Collection Workflow

This document describes the Phase 6 data collection workflow. The system is for anonymized image collection only. It does not provide AI diagnosis, doctor labeling, segmentation, YOLO/SAM, or disease prediction.

## Roles

- Collector: logs in on the mobile app, creates capture sessions, captures images, and syncs uploads.
- Admin: logs in to the web dashboard and monitors collected sessions, image previews, and quality reports.

## Data Rules

- Use `patient_code` only.
- Do not enter real patient name, phone number, address, identity number, or EMR number.
- Confirm consent before image capture.
- Capture only tongue images needed for the research dataset.

## Collector Workflow

1. Start the backend and confirm the mobile app points to the correct `API_BASE_URL`.
2. Log in with a collector account.
3. Create a new capture session.
4. Enter anonymized metadata:
   - `patient_code`
   - age group
   - gender
   - department
   - device name
5. Confirm consent.
6. Read the capture guide.
7. Open the camera screen and grant camera permission.
8. Capture 3 tongue images.
9. Retake the last image if needed.
10. Review the images and select the best image.
11. Start upload/sync.
12. Review the quality result:
   - blur score
   - brightness score
   - resolution status
   - quality status
   - quality messages
13. Return to Home and confirm the local session status is uploaded.

## Offline Workflow

1. Log in at least once while online so the token is saved locally.
2. Create a session and capture images while offline or while the backend is unavailable.
3. Confirm the session appears in the local pending upload list.
4. Reopen the app and confirm the session and copied image paths are still available.
5. Restore network/backend connectivity.
6. Tap the manual retry sync button.
7. Confirm the status changes to uploaded.
8. If a partial upload happened earlier, retry should reuse existing uploaded image records through `client_upload_id`.

## Admin Dashboard Workflow

1. Start the backend.
2. Open `http://127.0.0.1:8000/admin/`.
3. Log in with an admin account.
4. Review summary metrics:
   - total sessions
   - uploaded sessions
   - pending/failed sessions
   - total uploaded images
   - quality passed images
   - quality failed images
5. Select a session from the session list.
6. Confirm metadata is visible.
7. Confirm uploaded image previews load.
8. Confirm each image shows the quality report and messages.

## Acceptance Checklist

- Mobile login succeeds.
- Token restore works after app restart.
- Logout clears local login state.
- Camera preview opens after permission is granted.
- Three captured images are copied to permanent app storage.
- Upload sends session metadata and image files to the backend.
- Backend persists image metadata and quality reports.
- Retry upload does not create duplicate image records for the same `client_upload_id`.
- Dashboard displays the uploaded image and quality report.
- Offline pending sessions can be manually retried.
