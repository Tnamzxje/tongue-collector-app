29_GOOGLE_DRIVE_AUTO_UPLOAD_PROMPT.md

# Google Drive Auto Upload Prompt

## Goal

Add optional automatic Google Drive upload for completed TongueCollect sessions.

When a session is successfully uploaded to the backend, the backend should be able to upload a session ZIP to Google Drive.

This is a data backup/export feature only.

## Current project

TongueCollect is a smartphone-based tongue image collection MVP.

Already implemented:

- Mobile login
- Session creation
- Auto patient code
- Device info capture
- Camera capture
- Image standardization/crop if implemented
- Upload to backend
- Quality check
- Offline sync
- Admin dashboard
- Session ZIP download

## Strict scope

Do not implement:

- AI diagnosis
- doctor labeling
- annotation
- segmentation
- YOLO/SAM
- disease prediction
- dataset management workflow
- audit logs
- hospital EMR integration

Do not change mobile capture flow.

Prefer backend-side Drive upload only.

---

# Desired behavior

When a session becomes fully uploaded:

1. Backend creates or reuses the existing session ZIP logic.
2. Backend uploads that ZIP to Google Drive.
3. Backend stores Drive sync result:
   - drive_sync_status
   - drive_file_id
   - drive_file_name
   - drive_web_link if available
   - drive_synced_at
   - drive_error_message if failed
4. Dashboard shows Drive sync status.
5. Admin can manually retry Drive upload if it fails.

Auto-upload should be optional and controlled by environment variables.

---

# Google Drive strategy

Use Google Drive API from backend.

Preferred MVP approach:

- Use a Google service account.
- Admin creates a Google Drive folder, for example `TongueCollect`.
- Admin shares that folder with the service account email.
- Backend uploads session ZIP files into that folder.

Do not put service account JSON content directly into source code.

Use environment variables:

```env
GOOGLE_DRIVE_ENABLED=false
GOOGLE_DRIVE_FOLDER_ID=
GOOGLE_SERVICE_ACCOUNT_FILE=
```
