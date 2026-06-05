# Mobile Responsiveness & ANR Fix Prompt

## Goal

Fix mobile app freezing / ANR issues on Android emulator or device.

The app currently runs, but Android shows:

```text
tongue_collect_mobile isn't responding
```

This task is performance and responsiveness stabilization only.

## Current context

The MVP scope is already complete:

- Login
- Token restore
- Create capture session
- Consent flow
- Camera flow
- 3-image capture
- Preview and best-image selection
- Upload images
- Quality report display
- Offline queue
- Manual retry sync
- Dashboard backend

Do not add new product features.

## Strict rules

Do not implement:

- AI diagnosis
- doctor labeling
- annotation
- segmentation
- YOLO/SAM
- disease prediction
- dataset management
- audit logs
- new dashboard features

Do not change backend behavior unless a timeout or API error-handling issue requires a small client-side adjustment.

## Main issue

The Android app becomes unresponsive, especially around HomeScreen / sync list / upload queue.

Investigate likely causes:

1. Long synchronous file I/O on UI thread
2. Large JSON offline queue parsing during widget build
3. Network requests without timeout
4. Infinite or repeated refresh loop in HomeScreen
5. Calling sync/refresh inside build()
6. Heavy image file copying or image decoding on UI thread
7. setState loops or notifyListeners loops
8. Loading local sessions repeatedly without caching
9. Upload retry loop that does not stop on error
10. Futures not awaited safely or hanging forever

## Tasks

### 1. Inspect mobile responsiveness hotspots

Inspect these files:

- mobile/lib/main.dart
- mobile/lib/state/app_state.dart
- mobile/lib/screens/home_screen.dart
- mobile/lib/screens/upload_status_screen.dart
- mobile/lib/screens/camera_screen.dart
- mobile/lib/services/api_client.dart
- mobile/lib/services/offline_upload_store.dart
- mobile/lib/services/image_file_store.dart
- mobile/lib/models/local_capture_session.dart

Find any code that may block the UI.

### 2. Fix UI-thread blocking

Apply minimal safe fixes:

- Do not perform heavy work inside build()
- Do not repeatedly call async loading in build()
- Move startup loading to initState or app initialization
- Add loading states instead of blocking UI
- Cache local queue after loading
- Avoid decoding/copying large image files during widget build
- Avoid automatic sync loops on HomeScreen
- Manual sync should run only when user taps retry/sync

### 3. Add timeouts to network calls

In API client, add reasonable timeout to all HTTP calls:

```dart
const Duration apiTimeout = Duration(seconds: 20);
```

Use `.timeout(apiTimeout)` on:

- login
- create session
- upload image
- list sessions
- dashboard requests if used by mobile

On timeout, return a controlled error and keep session in pending_upload or upload_failed.

### 4. Prevent duplicate refresh loops

Check whether HomeScreen does something like:

- load queue inside build()
- sync automatically every build
- refresh list after every setState causing another reload
- notifyListeners causing immediate rebuild and reload

Fix by ensuring data load runs once, or only when user taps refresh.

### 5. Improve offline queue loading

If offline queue is stored as JSON:

- Load it once into AppState
- Use async method with loading indicator
- Do not parse JSON repeatedly in build()
- Handle corrupted JSON safely
- If parsing fails, do not freeze app; show empty queue or error message

### 6. Improve upload retry behavior

Manual retry should:

- Set status uploading
- Upload pending items sequentially
- Use timeout per request
- Stop gracefully if backend is unavailable
- Never enter infinite loop
- Always return UI control to user

### 7. Add defensive logging

Add simple debugPrint logs around:

- app startup
- token restore
- offline queue load
- home refresh
- sync start/end
- upload start/end
- timeout/error

Do not log patient private data or image paths unnecessarily.

### 8. Run checks

Run:

```powershell
cd mobile
flutter analyze
flutter test
flutter build apk --debug
```

If possible, run:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

### 9. Expected output

Report:

1. Likely cause of ANR
2. Files changed
3. What was fixed
4. Commands run and pass/fail result
5. How to manually test responsiveness
6. Remaining limitations

## Manual responsiveness test

After fixes, the app should:

- Open without freezing
- Stay responsive on HomeScreen
- Let user tap refresh without ANR
- Let user tap create session without delay
- Fail gracefully if backend is offline
- Keep offline sessions without freezing
- Retry sync without UI hanging

## Decision

End with one of:

- MOBILE_RESPONSIVENESS_FIXED
- NEEDS_DEVICE_LOGS
- NOT_READY
