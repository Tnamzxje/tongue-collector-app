# Google Drive Bulk Sync Prompt

## Goal

Add a one-click admin action to sync all uploaded sessions to Google Drive.

Currently, the admin dashboard has a per-session button:

```text
Đồng bộ Drive
```

This works for one session at a time. We now need a safe bulk sync button:

```text
Đồng bộ tất cả lên Drive
```

This is still a backend-side Google Drive sync/export feature only.

## Current context

The project already has:

- Backend FastAPI
- Admin dashboard
- Session ZIP download
- Per-session Google Drive sync
- Endpoint: `POST /sessions/{session_id}/drive-sync`
- Google Drive env config:
  - `GOOGLE_DRIVE_ENABLED`
  - `GOOGLE_DRIVE_FOLDER_ID`
  - `GOOGLE_SERVICE_ACCOUNT_FILE`

- Session drive fields:
  - `drive_sync_status`
  - `drive_file_id`
  - `drive_file_name`
  - `drive_web_link`
  - `drive_synced_at`
  - `drive_error_message`

## Strict scope

Implement only bulk Google Drive sync.

Do not implement:

- AI diagnosis
- doctor labeling
- annotation tools
- segmentation
- YOLO/SAM
- disease prediction
- dataset management workflow
- audit logs
- unrelated dashboard features
- mobile capture changes

Do not change the mobile app.

---

# Desired behavior

Admin can click one button in the dashboard:

```text
Đồng bộ tất cả lên Drive
```

The backend should:

1. Find all sessions that are eligible for Drive sync.
2. Skip sessions already synced successfully.
3. Skip sessions that are not uploaded yet.
4. Upload session ZIP files sequentially.
5. Save each session's Drive sync status.
6. Return a detailed summary.

## Eligible sessions

Only sync sessions where:

```text
upload_status = uploaded
```

or the current project equivalent status indicates the session has uploaded images.

Skip sessions where:

```text
drive_sync_status = uploaded
```

unless the request explicitly asks to force retry.

For MVP, default behavior should be:

```text
skip already uploaded to Drive
```

---

# Backend API

Add a protected admin endpoint:

```text
POST /sessions/drive-sync-all
```

Request body optional:

```json
{
  "retry_failed": true,
  "force": false
}
```

If body handling is unnecessary, use default behavior:

- retry failed sessions
- skip already uploaded sessions
- skip not-uploaded sessions

## Response format

Return JSON like:

```json
{
  "total_sessions": 13,
  "eligible_sessions": 10,
  "synced_count": 8,
  "skipped_count": 2,
  "failed_count": 0,
  "results": [
    {
      "session_id": "SESSION_1780586204574845",
      "patient_code": "BN004",
      "status": "uploaded",
      "drive_sync_status": "uploaded",
      "action": "synced",
      "drive_file_id": "...",
      "drive_web_link": "..."
    },
    {
      "session_id": "SESSION_...",
      "patient_code": "BN005",
      "action": "skipped",
      "reason": "Already synced"
    }
  ]
}
```

## Important

Do not upload all sessions in parallel.

Use sequential processing for MVP:

```text
for session in sessions:
    sync one session
    update result
```

This avoids Drive API quota issues and keeps debugging simple.

---

# Reuse existing Drive sync logic

Do not duplicate ZIP creation logic.

Refactor if needed so both endpoints reuse the same service:

- per-session sync: `POST /sessions/{session_id}/drive-sync`
- bulk sync: `POST /sessions/drive-sync-all`

Suggested service function:

```python
sync_session_to_drive(session_id, db) -> DriveSyncResult
```

Suggested bulk function:

```python
sync_all_uploaded_sessions_to_drive(db, retry_failed=True, force=False)
```

---

# Failure handling

If one session fails, the whole bulk operation should not crash.

Expected:

- mark that session as `failed`
- store `drive_error_message`
- continue to next session
- include failure in response

If Google Drive is disabled:

Return clear error:

```json
{
  "detail": "Google Drive sync is not enabled."
}
```

Dashboard should show Vietnamese message:

```text
Google Drive chưa được bật hoặc chưa cấu hình.
```

---

# Dashboard UI

Update dashboard files:

```text
backend/app/static/dashboard/index.html
backend/app/static/dashboard/app.js
backend/app/static/dashboard/styles.css
```

Add a button near dashboard summary/header:

```text
Đồng bộ tất cả lên Drive
```

Behavior:

1. Button only works after admin login.
2. When clicked, ask confirm:

```text
Bạn có muốn đồng bộ tất cả phiên đã upload lên Google Drive không?
```

3. Disable the button while sync is running.
4. Show progress text:

```text
Đang đồng bộ lên Google Drive...
```

5. After completion, show summary:

```text
Hoàn tất: Đã đồng bộ 8, bỏ qua 2, lỗi 0.
```

6. Refresh dashboard/session list after success.

If backend returns errors, show friendly Vietnamese message.

Do not add React or any new frontend framework.

---

# Backend files to inspect

Inspect:

```text
backend/app/routers/sessions.py
backend/app/routers/dashboard.py
backend/app/services/google_drive_service.py
backend/app/services/session_zip_service.py
backend/app/models/core.py
backend/app/schemas/sessions.py
backend/app/static/dashboard/index.html
backend/app/static/dashboard/app.js
backend/app/static/dashboard/styles.css
README.md
```

---

# README update

Add a short section:

```text
## Google Drive bulk sync

Admin dashboard has:
- Đồng bộ Drive: sync one session
- Đồng bộ tất cả lên Drive: sync all uploaded sessions

Bulk sync:
- skips sessions already uploaded to Drive
- skips sessions not uploaded yet
- retries failed sessions
- processes sessions sequentially
```

---

# Validation

Run:

```powershell
cd backend
python -m compileall app
```

If backend tests exist:

```powershell
python -m pytest
```

Check dashboard JS:

```powershell
node --check backend/app/static/dashboard/app.js
```

Manual test:

1. Start backend with `GOOGLE_DRIVE_ENABLED=false`.
2. Click "Đồng bộ tất cả lên Drive".
3. Confirm dashboard shows Drive not enabled message, no crash.
4. Configure Drive credentials.
5. Restart backend.
6. Login admin.
7. Click "Đồng bộ tất cả lên Drive".
8. Confirm only uploaded sessions are synced.
9. Confirm already-synced sessions are skipped.
10. Confirm Drive folder contains ZIP files.
11. Confirm dashboard summary/session statuses update.

## Expected output

Report:

1. Endpoint added
2. Bulk sync behavior
3. Files changed
4. How skipped/synced/failed sessions are counted
5. Commands run and pass/fail
6. Manual test steps
7. Any limitations

## Decision

End with one of:

- GOOGLE_DRIVE_BULK_SYNC_READY
- NEEDS_GOOGLE_CREDENTIALS_MANUAL_TEST
- NOT_READY
