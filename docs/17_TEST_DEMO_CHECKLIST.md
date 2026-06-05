# Test And Demo Checklist

Use this checklist before a hospital demo or internal review. The current MVP scope is collection, quality check, offline saving, upload, and dashboard monitoring only.

## Local Backend Test

1. Start PostgreSQL:

   ```powershell
   docker compose up -d postgres
   ```

2. Start the backend:

   ```powershell
   backend/.venv/Scripts/Activate.ps1
   Set-Location backend
   uvicorn app.main:app --reload
   ```

3. Confirm health:

   ```text
   http://127.0.0.1:8000/health
   ```

4. Create test users:

   ```powershell
   python scripts/create_user.py --email collector@example.com --role collector
   python scripts/create_user.py --email admin@example.com --role admin
   ```

5. Run the mobile app and upload one real tongue image session.
6. Open the dashboard and verify the uploaded session.

## Android Device Or Emulator Test

1. Install Flutter SDK and Android Studio.
2. Generate Android platform files if the `mobile/android` folder is missing:

   ```powershell
   Set-Location mobile
   flutter create --project-name tongue_collect_mobile --org org.tonguecollect --platforms=android .
   ```

3. List devices:

   ```powershell
   flutter devices
   ```

4. Run on emulator:

   ```powershell
   flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
   ```

5. Run on a real device connected to the same network as the backend:

   ```powershell
   flutter run --dart-define=API_BASE_URL=http://<computer-lan-ip>:8000
   ```

## Camera Permission Test

1. Clear app data or install fresh.
2. Navigate to the Camera screen.
3. Confirm Android displays the camera permission prompt.
4. Tap Allow and confirm live preview appears.
5. Repeat once with Deny and confirm the app shows a camera error state.

## Real Upload Test

1. Log in as collector.
2. Create a session with anonymized metadata.
3. Capture 3 real tongue images.
4. Select the best image.
5. Upload.
6. Confirm quality reports appear on the upload status screen.
7. Confirm backend returns `quality_status`, `blur_score`, `brightness_score`, and resolution fields.

## Offline Sync Test

1. Log in while online.
2. Stop the backend or disconnect the device.
3. Create a session and capture 3 images.
4. Try to sync and confirm the session is marked as failed or pending.
5. Close and reopen the app.
6. Confirm the pending session and local image paths are still present.
7. Restart backend/network.
8. Tap retry sync.
9. Confirm status changes to uploaded.
10. Retry again and confirm duplicate image records are not created.

## Dashboard Demo Shots

Prepare these screenshots:

- Mobile login screen.
- Create session metadata screen.
- Consent screen.
- Capture guide screen.
- Camera screen with permission allowed.
- Image preview and best-image selection.
- Upload status screen with quality report.
- Home screen showing uploaded or pending local session.
- Dashboard summary page.
- Dashboard session detail with image preview and quality report.

Prepare a short demo video with this flow:

1. Collector logs in.
2. Collector creates a session with anonymized `patient_code`.
3. Collector captures 3 images.
4. Collector selects the best image.
5. Collector uploads or retries sync.
6. Admin opens dashboard and checks image preview plus quality report.

Do not show any real patient identifiers in screenshots or videos.
