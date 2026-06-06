# Google Drive OAuth Final Test Prompt

## Goal

Fix and fully validate Google Drive OAuth user sync for TongueCollect.

The user has already downloaded the Google OAuth Client JSON file from Google Cloud Console and placed it inside:

```text
backend/secrets/
```

Current issue:

When clicking `Kết nối Google Drive`, browser shows:

```json
{ "detail": "Google OAuth client secret file was not found." }
```

This means the backend routes exist, but the backend cannot find or load the OAuth client JSON file.

## Strict scope

Fix and test Google Drive OAuth sync only.

Do not change:

- mobile app
- capture flow
- image quality logic
- image crop logic
- session creation flow
- dashboard layout except Drive status/error if needed
- backend image upload logic
- ZIP format unless required for Drive sync

Do not add:

- AI diagnosis
- doctor labeling
- annotation
- segmentation
- YOLO/SAM
- dataset workflow
- audit logs
- unrelated features

---

## Current expected Drive mode

The project should use OAuth user mode, not service account mode.

Expected env:

```env
GOOGLE_DRIVE_ENABLED=true
GOOGLE_DRIVE_AUTH_MODE=oauth_user
GOOGLE_DRIVE_FOLDER_ID=1CqZlhE51FNoby28gjA3YR0OMaVuj0JDO
GOOGLE_OAUTH_CLIENT_SECRET_FILE=secrets/oauth-client.json
GOOGLE_OAUTH_TOKEN_FILE=secrets/google-drive-token.json
GOOGLE_OAUTH_REDIRECT_URI=http://127.0.0.1:8000/google-drive/oauth2callback
```

Important:

- Do not use `service-account.json` for OAuth user mode.
- Do not print secrets, client secret, refresh token, or private credentials.
- Do not commit files in `backend/secrets/*.json`.

---

## Task 1: Inspect backend secrets

Check:

```text
backend/secrets/
```

Find JSON files.

If the OAuth client JSON exists but has a different name, for example:

```text
client_secret_XXXXX.apps.googleusercontent.com.json
```

then either:

1. Rename it to:

```text
oauth-client.json
```

or

2. Update `.env` to point to the actual file name.

Preferred:

```text
backend/secrets/oauth-client.json
```

Do not expose file contents.

---

## Task 2: Validate OAuth JSON format

Open the JSON safely and validate structure.

Expected OAuth Web Client JSON:

```json
{
  "web": {
    "client_id": "...",
    "project_id": "...",
    "auth_uri": "...",
    "token_uri": "...",
    "client_secret": "...",
    "redirect_uris": ["http://127.0.0.1:8000/google-drive/oauth2callback"]
  }
}
```

If JSON contains:

```json
{
  "type": "service_account"
}
```

then it is the wrong file. Report:

```text
This is a service account JSON, not an OAuth Web Client JSON.
```

---

## Task 3: Verify `.env`

Find which `.env` file backend actually reads.

Check both if needed:

```text
.env
backend/.env
```

Make sure Drive OAuth config is correct.

Expected:

```env
GOOGLE_DRIVE_ENABLED=true
GOOGLE_DRIVE_AUTH_MODE=oauth_user
GOOGLE_DRIVE_FOLDER_ID=1CqZlhE51FNoby28gjA3YR0OMaVuj0JDO
GOOGLE_OAUTH_CLIENT_SECRET_FILE=secrets/oauth-client.json
GOOGLE_OAUTH_TOKEN_FILE=secrets/google-drive-token.json
GOOGLE_OAUTH_REDIRECT_URI=http://127.0.0.1:8000/google-drive/oauth2callback
```

If backend is running on port `8001`, either:

- change backend to run on `8000`, preferred, or
- update redirect URI in `.env` and Google Cloud Console to use `8001`.

Prefer port `8000`.

---

## Task 4: Verify Google OAuth redirect URI

The OAuth client in Google Cloud Console must include exactly:

```text
http://127.0.0.1:8000/google-drive/oauth2callback
```

If the app runs on port 8001, it must include:

```text
http://127.0.0.1:8001/google-drive/oauth2callback
```

If `redirect_uri_mismatch` occurs during manual test, report the exact redirect URI that must be added.

---

## Task 5: Test backend config

Run:

```powershell
cd backend
.\.venv\Scripts\Activate.ps1
pip install -r requirements.txt
python -m compileall app
```

Then start backend:

```powershell
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

If this blocks the terminal, report that backend is running and continue test through browser/dashboard.

---

## Task 6: Test Drive status route

Test:

```text
GET /google-drive/status
```

Expected before Google authorization:

```json
{
  "enabled": true,
  "auth_mode": "oauth_user",
  "connected": false,
  "folder_id": "1CqZlhE51FNoby28gjA3YR0OMaVuj0JDO"
}
```

It should no longer say:

```text
Google OAuth client secret file was not found.
```

If it still says this, fix file path/env before continuing.

---

## Task 7: Test Google OAuth connection

Open dashboard:

```text
http://127.0.0.1:8000/admin/
```

Login:

```text
admin.local@example.com / AdminTest123!
```

Click:

```text
Kết nối Google Drive
```

Expected:

1. Browser redirects to Google OAuth consent screen.
2. User logs in with Google account.
3. User grants permission.
4. Backend receives callback.
5. Backend creates:

```text
backend/secrets/google-drive-token.json
```

6. `/google-drive/status` returns:

```json
{
  "connected": true
}
```

If Google blocks because app is in testing, confirm the user's Google email is added as a Test User in OAuth consent screen.

---

## Task 8: Test one-session Drive sync

After OAuth connected:

1. Open dashboard.
2. Select one uploaded session.
3. Click:

```text
Đồng bộ Drive
```

Expected:

- ZIP uploads to Google Drive folder.
- Dashboard shows Drive synced status.
- Session receives:
  - drive_sync_status = uploaded
  - drive_file_id
  - drive_file_name
  - drive_web_link

Check Google Drive folder manually.

---

## Task 9: Test bulk Drive sync

Click:

```text
Đồng bộ tất cả lên Drive
```

Expected:

- Uploaded sessions sync sequentially.
- Already synced sessions are skipped.
- Failed sessions return clear error but do not stop all sync.
- Summary shows synced/skipped/failed counts.

---

## Task 10: Friendly error handling

If dashboard shows raw technical JSON errors, improve dashboard message minimally.

User-facing Vietnamese messages:

```text
Chưa tìm thấy file OAuth client. Vui lòng kiểm tra backend/secrets/oauth-client.json.
Google Drive chưa được kết nối. Vui lòng bấm Kết nối Google Drive trước.
Đồng bộ Google Drive thất bại. Vui lòng kiểm tra cấu hình hoặc quyền truy cập.
```

Keep technical details in backend logs.

---

## Validation

Run:

```powershell
python -m compileall app
node --check backend/app/static/dashboard/app.js
```

If tests exist:

```powershell
python -m pytest
```

---

## Expected report

Report:

1. OAuth JSON file found path.
2. Whether JSON is valid OAuth Web Client JSON.
3. Whether `.env` was corrected.
4. Whether `/google-drive/status` works.
5. Whether OAuth consent flow works.
6. Whether `google-drive-token.json` was created.
7. Whether one-session sync works.
8. Whether bulk sync works.
9. Files changed.
10. Commands run and pass/fail.
11. Remaining manual steps, if any.

## Decision

End with one of:

- GOOGLE_DRIVE_OAUTH_SYNC_WORKING
- NEEDS_GOOGLE_CLOUD_REDIRECT_FIX
- NEEDS_MANUAL_GOOGLE_CONSENT
- NOT_READY
