# TongueCollect Mobile

MVP workspace for a hospital tongue image data collection app.

Current status includes Phase 1 setup through Phase 6 Collection Dashboard:

- FastAPI backend skeleton
- Flutter mobile skeleton
- PostgreSQL schema
- Environment configuration
- Auth login API
- Capture session API
- Local image upload API
- Dashboard summary API
- Mobile login flow
- Mobile capture session flow
- Mobile camera capture flow
- Mobile preview and upload status flow
- Basic backend image quality check
- Mobile upload quality result display
- Mobile local capture-session queue
- Manual retry sync for pending uploads
- Local bearer-token restore after app restart
- Permanent copied image files for offline retry
- Stable `client_upload_id` de-duplication for retried uploads
- Web collection dashboard at `/admin/`

It does not include AI diagnosis, doctor labeling, segmentation, or disease prediction.

## Prerequisites

- Docker Desktop for local PostgreSQL
- Python 3.11+
- Flutter SDK for mobile builds
- Android Studio/Android SDK for Android emulator or a real Android device

## Backend

```powershell
Copy-Item .env.example .env
docker compose up -d postgres
python -m venv backend/.venv
backend/.venv/Scripts/Activate.ps1
pip install -r backend/requirements.txt
Set-Location backend
uvicorn app.main:app --reload
```

Health check:

```text
http://127.0.0.1:8000/health
```

Create a local collector user after Postgres is running:

```powershell
Set-Location backend
python scripts/create_user.py --email collector@example.com --role collector
```

Main Phase 2 endpoints:

```text
POST /auth/login
POST /sessions
GET /sessions
GET /sessions/{session_id}
POST /images/upload
GET /dashboard/summary
GET /sessions
GET /sessions/{session_id}
GET /images/{image_id}/preview
GET /sessions/{session_id}/download
GET /google-drive/auth
GET /google-drive/oauth2callback
GET /google-drive/status
POST /google-drive/disconnect
POST /sessions/{session_id}/drive-sync
POST /sessions/drive-sync-all
```

Backend smoke test checklist:

1. Start PostgreSQL and the backend.
2. Create one collector user and one admin user.
3. Log in as collector.
4. Create a capture session with anonymized `patient_code`.
5. Upload a JPEG/PNG image with a stable `client_upload_id`.
6. Repeat the same upload with the same `client_upload_id` and confirm the same image record is returned.
7. Log in as admin.
8. Open `/admin/`, select the session, and confirm the preview image and quality report are visible.

Google Drive sync uploads only the selected image file for each session, named like `BN001.jpg`. Dashboard session download still returns a ZIP with metadata, quality reports, and the selected image for local review.

`POST /images/upload` saves the image, stores a quality report, and returns image metadata plus:

```json
{
  "client_upload_id": "LOCAL_123_image_1",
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

Retries should send the same `client_upload_id`. The backend returns the existing image record when that ID was already uploaded.

## Mobile

```powershell
Set-Location mobile
flutter pub get
flutter test
flutter run --dart-define=API_BASE_URL=http://127.0.0.1:8000
```

For Android emulator access to a backend running on the host machine, use:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

For installing on a real Android phone, build split release APKs with the backend
LAN IP:

```powershell
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=http://<BACKEND_IP>:8000
```

Install `build/app/outputs/flutter-apk/app-arm64-v8a-release.apk` for most
modern Android phones. Use `app-debug.apk` only for development; it is much
larger because it contains debug runtime data and multiple ABIs.

Real Android phone network checklist:

1. Start the backend with LAN access: `uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload`.
2. Keep the phone and laptop on the same Wi-Fi.
3. Confirm the phone browser opens `http://<BACKEND_IP>:8000/docs`.
4. Build or run the app with `--dart-define=API_BASE_URL=http://<BACKEND_IP>:8000`.
5. Install `app-arm64-v8a-release.apk` on most modern Android phones.

For future store-style distribution, build an Android App Bundle:

```powershell
flutter build appbundle --release --dart-define=API_BASE_URL=http://<BACKEND_IP>:8000
```

Offline sync test flow:

1. Log in while the backend is available.
2. Stop the backend or disconnect networking.
3. Create a session, capture 3 images, choose the best image, and try syncing.
4. Confirm the session appears on Home with `Đồng bộ thất bại` or `Chưa đồng bộ`.
5. Start the backend again.
6. Tap `Thử đồng bộ lại`.
7. Confirm the session changes to `Đã đồng bộ`.

Token restore test:

1. Log in successfully.
2. Close and reopen the app without tapping logout.
3. Confirm the app returns to Home without another login.
4. Tap logout and reopen the app.
5. Confirm login is required again.

Dashboard test flow:

1. Start the backend.
2. Create an admin user if needed: `python scripts/create_user.py --email admin@example.com --role admin`.
3. Open `http://127.0.0.1:8000/admin/`.
4. Log in.
5. Review summary statistics, select a session, and confirm uploaded images and quality reports appear.

Google Drive sync is optional and backend-side only. For personal Google Drive, use OAuth user mode:

```env
GOOGLE_DRIVE_ENABLED=false
GOOGLE_DRIVE_AUTH_MODE=oauth_user
GOOGLE_DRIVE_FOLDER_ID=
GOOGLE_OAUTH_CLIENT_SECRET_FILE=secrets/oauth-client.json
GOOGLE_OAUTH_TOKEN_FILE=secrets/google-drive-token.json
GOOGLE_OAUTH_REDIRECT_URI=http://127.0.0.1:8000/google-drive/oauth2callback
```

OAuth user mode setup:

1. Open Google Cloud Console.
2. Enable Google Drive API.
3. Go to APIs & Services -> OAuth consent screen.
4. Configure the app name and add your Google account as a test user if the app is in testing.
5. Go to APIs & Services -> Credentials.
6. Create Credentials -> OAuth client ID.
7. Choose application type `Web application`.
8. Add this authorized redirect URI:

```text
http://127.0.0.1:8000/google-drive/oauth2callback
```

9. Download the OAuth client JSON.
10. Save it as `backend/secrets/oauth-client.json`.
11. Copy your Google Drive folder ID.
12. Set these values in your private `.env`:

```env
GOOGLE_DRIVE_ENABLED=true
GOOGLE_DRIVE_AUTH_MODE=oauth_user
GOOGLE_DRIVE_FOLDER_ID=<DRIVE_FOLDER_ID>
GOOGLE_OAUTH_CLIENT_SECRET_FILE=secrets/oauth-client.json
GOOGLE_OAUTH_TOKEN_FILE=secrets/google-drive-token.json
GOOGLE_OAUTH_REDIRECT_URI=http://127.0.0.1:8000/google-drive/oauth2callback
```

13. Restart the backend.
14. Open `/admin/`, log in as admin, and click `Kết nối Google Drive`.
15. Complete Google consent. The backend stores the token in `backend/secrets/google-drive-token.json`.
16. Select an uploaded session and click `Đồng bộ Drive`, or click `Đồng bộ tất cả lên Drive`.
    Drive sync uploads only the selected `.jpg` image for each uploaded session.

Legacy service account setup for Google Workspace Shared Drive only:

1. Create a Google Cloud service account and download its JSON key.
2. Store the JSON outside source control, for example `backend/secrets/service-account.json`.
3. Create a Google Drive folder such as `TongueCollect`.
4. Share that folder with the service account email.
5. Copy the folder ID from the Drive folder URL.
6. Set these values in your private `.env`:

```env
GOOGLE_DRIVE_ENABLED=true
GOOGLE_DRIVE_AUTH_MODE=service_account
GOOGLE_DRIVE_FOLDER_ID=<DRIVE_FOLDER_ID>
GOOGLE_SERVICE_ACCOUNT_FILE=secrets/service-account.json
```

Restart the backend after changing `.env`. Then open `/admin/`, select an
uploaded session, and click `Đồng bộ Drive`. The dashboard will show the Drive
status, file name/link, sync time, or error message. Never commit the service
account JSON file.

Google Drive bulk sync:

- `Đồng bộ Drive`: sync the selected `.jpg` image for one uploaded session.
- `Đồng bộ tất cả lên Drive`: sync selected `.jpg` images for all uploaded sessions.
- Bulk sync skips sessions already synced successfully.
- Bulk sync skips sessions that are not uploaded yet.
- Bulk sync retries failed Drive sessions by default.
- Bulk sync processes sessions sequentially, not in parallel.

If Android/iOS platform runner folders are not present yet, generate them with the local Flutter SDK:

```powershell
Set-Location mobile
flutter create --project-name tongue_collect_mobile --org org.tonguecollect --platforms=android,ios .
```

Android camera permission check:

1. Generate Android platform files if missing.
2. Run `flutter run` on an emulator or real device.
3. Open the Camera screen.
4. Confirm Android asks for camera permission on first use.
5. Allow permission and confirm the live camera preview appears.
6. Deny permission in a separate test and confirm the app shows a camera error instead of crashing.

## Database Schema

The PostgreSQL schema lives in `backend/db/schema.sql` and is mounted by Docker Compose when the database volume is first created.

## Documentation

- Collection workflow: `docs/16_COLLECTION_WORKFLOW.md`
- Test and demo checklist: `docs/17_TEST_DEMO_CHECKLIST.md`
