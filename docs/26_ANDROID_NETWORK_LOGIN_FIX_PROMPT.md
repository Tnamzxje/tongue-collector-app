# Android Network Login Fix Prompt

## Goal

Fix Android real-device login network error after APK size optimization.

The optimized APK is now around 18MB, which is good. However, on a real Android phone, login fails with:

```text
ClientException with SocketException: Connection failed
OS Error: Operation not permitted, errno = 1
address = 192.168.1.26, port = 8000
uri=http://192.168.1.26:8000/auth/login
```

The same phone can access backend Swagger in browser:

```text
http://192.168.1.26:8000/docs
```

So backend, Wi-Fi, IP, and firewall are working. The issue is likely Android app network permission / cleartext HTTP configuration.

## Strict scope

Fix only Android network/login connectivity.

Do not add product features.

Do not implement:

- AI diagnosis
- doctor labeling
- annotation
- segmentation
- YOLO/SAM
- disease prediction
- dataset management
- audit logs
- unrelated UI changes

Do not change backend API behavior unless absolutely necessary.

---

# Expected behavior

The Android APK should be able to call:

```text
http://192.168.1.26:8000/auth/login
```

from a real Android phone.

Login should work with valid backend-created credentials, for example:

```text
collector@example.com / password
admin@example.com / password
```

or whatever users exist in the backend database.

---

# Files to inspect

Inspect:

```text
mobile/android/app/src/main/AndroidManifest.xml
mobile/android/app/src/debug/AndroidManifest.xml
mobile/android/app/src/profile/AndroidManifest.xml
mobile/android/app/src/main/res/xml/
mobile/lib/services/api_client.dart
mobile/lib/main.dart
mobile/pubspec.yaml
README.md
```

---

# Required Android fixes

## 1. INTERNET permission

Ensure this permission exists in the main Android manifest, outside the `<application>` tag:

```xml
<uses-permission android:name="android.permission.INTERNET" />
```

Also keep camera permission if already present:

```xml
<uses-permission android:name="android.permission.CAMERA" />
```

## 2. Allow local HTTP backend for MVP

Because the app currently calls a local FastAPI backend over HTTP, configure cleartext traffic for development/demo.

Preferred simple MVP fix:

In `<application>` add:

```xml
android:usesCleartextTraffic="true"
```

If a network security config is already used, update it instead of duplicating config.

Optional safer approach:

Create:

```text
mobile/android/app/src/main/res/xml/network_security_config.xml
```

with a config allowing local cleartext traffic, then reference it in AndroidManifest:

```xml
android:networkSecurityConfig="@xml/network_security_config"
```

For MVP, allowing cleartext globally is acceptable, but document that production should use HTTPS.

## 3. Keep release build working

The fix must apply to release APK, not only debug.

Do not place the INTERNET permission or cleartext config only in `src/debug`.

It must be available for `flutter build apk --release --split-per-abi`.

---

# API client validation

Inspect `mobile/lib/services/api_client.dart`.

Confirm:

- API_BASE_URL is read correctly from `--dart-define`.
- The app is really using `http://192.168.1.26:8000`.
- Login endpoint is `/auth/login`.
- HTTP timeout exists.
- Error message is user-readable.

Do not hardcode the IP in source code.

Keep:

```dart
const String.fromEnvironment('API_BASE_URL')
```

or the current project equivalent.

---

# README update

Update README with a troubleshooting note:

For real Android phone:

1. Backend must run with:

```powershell
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

2. Phone and laptop must be on same Wi-Fi.
3. Phone browser should open:

```text
http://<LAPTOP_IP>:8000/docs
```

4. Build/run app with:

```powershell
flutter run -d <DEVICE_ID> --dart-define=API_BASE_URL=http://<LAPTOP_IP>:8000
```

5. For release APK:

```powershell
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=http://<LAPTOP_IP>:8000
```

Install:

```text
app-arm64-v8a-release.apk
```

---

# Validation commands

Run:

```powershell
cd mobile
flutter analyze
flutter test
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=http://192.168.1.26:8000
```

If a real device is connected, run:

```powershell
flutter run -d 6a282050 --dart-define=API_BASE_URL=http://192.168.1.26:8000
```

If backend is running, test login manually on phone.

---

# Manual test

1. Start backend:

```powershell
cd backend
uvicorn app.main:app --host 0.0.0.0 --port 8000 --reload
```

2. Confirm phone browser opens:

```text
http://192.168.1.26:8000/docs
```

3. Build/run app on phone:

```powershell
cd mobile
flutter run -d 6a282050 --dart-define=API_BASE_URL=http://192.168.1.26:8000
```

4. Login with valid account.

5. Confirm login reaches HomeScreen.

6. Create session and upload one test image.

---

# Expected output

Report:

1. Root cause found
2. Files changed
3. Whether INTERNET permission was missing
4. Whether cleartext HTTP was blocked
5. Build/test results
6. Manual real-phone login test result if performed
7. Final APK path to install

## Decision

End with one of:

- ANDROID_LOGIN_NETWORK_FIXED
- NEEDS_REAL_DEVICE_RETEST
- NOT_READY
