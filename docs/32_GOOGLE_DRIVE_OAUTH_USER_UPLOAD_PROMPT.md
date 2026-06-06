# Google Drive OAuth User Upload Prompt

## Goal

Fix Google Drive upload for personal Google Drive accounts.

Current issue:

Google Drive sync using service account fails with:

```text
HttpError 403:
Service Accounts do not have storage quota.
Leverage shared drives or use OAuth delegation instead.
```

This happens because service accounts cannot own Drive files and do not have Drive storage quota.

The user is using a personal Google Drive folder, not a Google Workspace Shared Drive.

Therefore, switch Drive sync to OAuth user authorization.

## Current implementation

The backend currently supports:

- Google Drive sync using service account JSON
- Per-session Drive sync
- Bulk Drive sync
- Session ZIP generation
- Dashboard buttons:
  - Đồng bộ Drive
  - Đồng bộ tất cả lên Drive

Current env:

```env
GOOGLE_DRIVE_ENABLED=true
GOOGLE_DRIVE_FOLDER_ID=
GOOGLE_SERVICE_ACCOUNT_FILE=secrets/service-account.json
```

## Strict scope

Fix Google Drive upload authentication only.

Do not change:

- mobile capture flow
- image upload flow
- quality check flow
- session ZIP format
- dashboard session display except Drive auth controls
- backend core collection API

Do not implement:

- AI diagnosis
- doctor labeling
- annotation
- segmentation
- YOLO/SAM
- dataset management workflow
- audit logs
- unrelated features

---

# New desired behavior

Use OAuth 2.0 user authorization for Google Drive upload.

Admin should authorize Google Drive once from dashboard or a simple backend route.

Flow:

```text
Admin opens dashboard
→ clicks "Kết nối Google Drive"
→ browser opens Google OAuth consent screen
→ admin grants Drive file/folder permission
→ backend stores OAuth token/refresh token locally
→ Drive sync uploads ZIP files using the admin's Google account quota
```

Then existing buttons should work:

```text
Đồng bộ Drive
Đồng bộ tất cả lên Drive
```

Files should appear in the configured Google Drive folder owned by the admin/user.

---

# OAuth credentials

Use OAuth Client ID instead of service account.

Required env:

```env
GOOGLE_DRIVE_ENABLED=true
GOOGLE_DRIVE_AUTH_MODE=oauth_user
GOOGLE_DRIVE_FOLDER_ID=<folder_id>
GOOGLE_OAUTH_CLIENT_SECRET_FILE=secrets/oauth-client.json
GOOGLE_OAUTH_TOKEN_FILE=secrets/google-drive-token.json
GOOGLE_OAUTH_REDIRECT_URI=http://127.0.0.1:8000/google-drive/oauth2callback
```

Keep backward compatibility if possible:

```env
GOOGLE_DRIVE_AUTH_MODE=service_account
GOOGLE_SERVICE_ACCOUNT_FILE=secrets/service-account.json
```

But default recommendation for personal Drive should be:

```env
GOOGLE_DRIVE_AUTH_MODE=oauth_user
```

Never commit OAuth client secret or token files.

Update `.gitignore` to ignore:

```text
backend/secrets/*.json
```

---

# Google scopes

Use the least broad practical scope.

Recommended:

```text
https://www.googleapis.com/auth/drive.file
```

This allows the app to create/manage files it creates.

If uploading into an existing folder by ID fails with drive.file, use:

```text
https://www.googleapis.com/auth/drive
```

but document that it is broader.

Prefer starting with `drive.file`.

---

# Backend routes to add

Add routes:

```text
GET /google-drive/auth
GET /google-drive/oauth2callback
GET /google-drive/status
POST /google-drive/disconnect
```

## GET /google-drive/auth

- Require admin login if easy, or generate URL for admin.
- Redirect user to Google OAuth consent screen.

## GET /google-drive/oauth2callback

- Handle authorization code.
- Exchange code for tokens.
- Save token to `GOOGLE_OAUTH_TOKEN_FILE`.
- Show simple success page:
  - "Đã kết nối Google Drive thành công. Bạn có thể quay lại dashboard."

## GET /google-drive/status

Return:

```json
{
  "enabled": true,
  "auth_mode": "oauth_user",
  "connected": true,
  "folder_id": "...",
  "user_email": "optional if available"
}
```

## POST /google-drive/disconnect

- Delete token file
- Mark disconnected

---

# Dashboard changes

Add a small Drive connection section:

```text
Google Drive
Trạng thái: Chưa kết nối / Đã kết nối
Button: Kết nối Google Drive
Button: Ngắt kết nối
```

If not connected, disable or warn when user clicks:

```text
Đồng bộ Drive
Đồng bộ tất cả lên Drive
```

Show Vietnamese-friendly messages:

```text
Google Drive chưa được kết nối. Vui lòng bấm Kết nối Google Drive trước.
```

---

# Drive upload service changes

Update:

```text
backend/app/services/google_drive_service.py
```

Requirements:

1. Support OAuth user credentials.
2. Load credentials from `GOOGLE_OAUTH_TOKEN_FILE`.
3. If token expired, refresh automatically.
4. If no token exists, raise friendly "not connected" error.
5. Upload session ZIP to `GOOGLE_DRIVE_FOLDER_ID`.
6. Return:
   - file_id
   - file_name
   - web_link

7. Keep service account path if `GOOGLE_DRIVE_AUTH_MODE=service_account`, but document it only works with Shared Drive or Workspace delegation.

Use Google client libraries:

```text
google-auth-oauthlib
google-auth
google-api-python-client
```

Add dependency:

```text
google-auth-oauthlib
```

---

# Google Cloud setup instructions

Update README:

## OAuth user mode setup

1. Google Cloud Console
2. Enable Google Drive API
3. APIs & Services → OAuth consent screen
4. Configure app name
5. Add yourself as test user if app is in testing
6. APIs & Services → Credentials
7. Create Credentials → OAuth client ID
8. Application type: Web application
9. Authorized redirect URI:

```text
http://127.0.0.1:8000/google-drive/oauth2callback
```

10. Download JSON
11. Save as:

```text
backend/secrets/oauth-client.json
```

12. Set `.env`:

```env
GOOGLE_DRIVE_ENABLED=true
GOOGLE_DRIVE_AUTH_MODE=oauth_user
GOOGLE_DRIVE_FOLDER_ID=<your_folder_id>
GOOGLE_OAUTH_CLIENT_SECRET_FILE=secrets/oauth-client.json
GOOGLE_OAUTH_TOKEN_FILE=secrets/google-drive-token.json
GOOGLE_OAUTH_REDIRECT_URI=http://127.0.0.1:8000/google-drive/oauth2callback
```

13. Restart backend
14. Open dashboard
15. Click "Kết nối Google Drive"

---

# Important localhost note

OAuth redirect should use:

```text
http://127.0.0.1:8000/google-drive/oauth2callback
```

not:

```text
http://192.168.1.26:8000/...
```

for Google OAuth setup unless explicitly added as redirect URI.

---

# Tests and validation

Run:

```powershell
cd backend
pip install -r requirements.txt
python -m compileall app
```

If possible:

```powershell
node --check backend/app/static/dashboard/app.js
```

Manual test:

1. Set OAuth env.
2. Restart backend.
3. Open dashboard.
4. Click "Kết nối Google Drive".
5. Complete Google consent.
6. Confirm token file is created:
   - `backend/secrets/google-drive-token.json`

7. Click "Đồng bộ Drive" for one uploaded session.
8. Confirm ZIP appears in Drive folder.
9. Click "Đồng bộ tất cả lên Drive".
10. Confirm already synced sessions are skipped and remaining sessions upload.

---

# Expected output

Report:

1. Root cause of service account failure.
2. New OAuth env variables.
3. Files changed.
4. Routes added.
5. How admin connects Drive.
6. Commands run and pass/fail.
7. Manual setup steps.
8. Whether service account mode remains supported.
9. Security notes.

## Decision

End with one of:

- GOOGLE_DRIVE_OAUTH_READY
- NEEDS_GOOGLE_OAUTH_MANUAL_TEST
- NOT_READY
