# APK Size Optimization Prompt

## Goal

Reduce Android APK size for TongueCollect Mobile while preserving app quality and the current data collection workflow.

Current issue:

The APK size is around 200MB, which is too large for a mobile app whose main purpose is:

- login
- create collection session
- capture tongue images
- preview/select images
- upload images
- offline sync
- show quality result

This task is APK/build-size and local storage optimization only.

## Strict scope

Do not add new product features.

Do not implement:

- AI diagnosis
- doctor labeling
- annotation tools
- segmentation
- YOLO
- SAM
- disease prediction
- dataset management
- audit logs

Do not reduce medical image usefulness.

Do not aggressively compress uploaded tongue images if it harms data quality.

---

# Step 1: Measure current APK sizes

Run and report sizes for:

```powershell
cd mobile

flutter clean
flutter pub get

flutter build apk --debug --dart-define=API_BASE_URL=http://192.168.1.26:8000

flutter build apk --release --dart-define=API_BASE_URL=http://192.168.1.26:8000

flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=http://192.168.1.26:8000
```

Then report file sizes from:

```text
build/app/outputs/flutter-apk/
```

Use PowerShell if needed:

```powershell
Get-ChildItem build\app\outputs\flutter-apk\*.apk | Select-Object Name,Length
```

Important:

- Do not judge app size from debug APK.
- The APK to install on a real Android phone should usually be `app-arm64-v8a-release.apk`.

---

# Step 2: Identify why APK is large

Inspect:

- mobile/pubspec.yaml
- mobile/android/app/build.gradle or build.gradle.kts
- mobile/android/build.gradle or build.gradle.kts
- mobile/android/gradle.properties
- mobile/android/app/src/main/AndroidManifest.xml

Report:

1. Whether the 200MB file is debug APK or release APK.
2. Whether APK contains multiple ABIs.
3. Whether release build uses shrinking/minification.
4. Which dependencies contribute most to APK size.
5. Whether unused assets are included.

---

# Step 3: Enable safe release shrinking

If safe and compatible, enable Android release shrinking.

For Groovy Gradle:

```gradle
buildTypes {
    release {
        minifyEnabled true
        shrinkResources true
        proguardFiles getDefaultProguardFile('proguard-android-optimize.txt'), 'proguard-rules.pro'
    }
}
```

For Kotlin DSL, use equivalent syntax.

Do not break debug builds.

If `proguard-rules.pro` is missing, create a minimal safe file.

Do not add aggressive ProGuard rules that could break Flutter plugins.

---

# Step 4: Prefer split-per-ABI release builds

Update README with recommended build commands:

```powershell
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=http://<BACKEND_IP>:8000
```

Explain:

- Use `app-arm64-v8a-release.apk` for most real Android phones.
- Use debug APK only for development.
- Use release split APK for demo/install.

---

# Step 5: Optional appbundle

Add README command:

```powershell
flutter build appbundle --release --dart-define=API_BASE_URL=http://<BACKEND_IP>:8000
```

This is for future distribution, not needed for local testing.

---

# Step 6: Avoid unnecessary dependencies/assets

Inspect `pubspec.yaml`.

Keep required dependencies:

- camera
- http
- path_provider
- device_info_plus if used
- image if used for standardization/crop

Do not remove required dependencies.

Remove unused asset declarations only if clearly unused.

Do not upgrade major dependencies unless necessary.

---

# Step 7: Optimize local image storage usage

This is not APK size, but app storage usage after capture.

Ensure:

- Pending or failed uploads keep local image files for retry.
- Successfully uploaded sessions do not keep unnecessary local copied images forever.
- After all images in a session are uploaded and results are persisted, delete local copied image files if they are no longer needed for retry.
- Do not delete files before upload success.
- Do not reduce uploaded image quality aggressively.
- If thumbnails exist, they can be kept small; uploaded image should remain research-useful.

If cleanup already exists, verify it.

If cleanup does not exist, implement minimal safe cleanup after confirmed upload success.

---

# Step 8: Analyze build size if possible

Try:

```powershell
flutter build apk --release --split-per-abi --analyze-size --dart-define=API_BASE_URL=http://192.168.1.26:8000
```

If not supported or fails, skip and report why.

---

# Step 9: Validation

Run:

```powershell
cd mobile

flutter analyze
flutter test
flutter build apk --release --split-per-abi --dart-define=API_BASE_URL=http://192.168.1.26:8000
```

If possible, install/run on device:

```powershell
flutter install -d 6a282050
```

or:

```powershell
flutter run -d 6a282050 --release --dart-define=API_BASE_URL=http://192.168.1.26:8000
```

Do not require backend to be running for build checks.

---

# Expected output

Report:

## Size Report

| Build type          | APK file                    | Size |
| ------------------- | --------------------------- | ---- |
| debug               | app-debug.apk               | ...  |
| release fat         | app-release.apk             | ...  |
| release arm64       | app-arm64-v8a-release.apk   | ...  |
| release armeabi-v7a | app-armeabi-v7a-release.apk | ...  |
| release x86_64      | app-x86_64-release.apk      | ...  |

## Changes Made

List changed files.

## Optimization Summary

Explain:

- Whether 200MB was debug/fat APK.
- Which APK should be installed on the real phone.
- Whether minify/shrink was enabled.
- Whether local image cleanup was added or verified.
- Whether uploaded image quality was preserved.

## Commands Run

Report pass/fail for:

- flutter analyze
- flutter test
- flutter build apk --release --split-per-abi

## Manual Test

Tell user to install:

```text
app-arm64-v8a-release.apk
```

on Android phone and verify:

- app opens
- login works
- camera works
- capture/upload works
- dashboard receives images

## Decision

End with one of:

- APK_SIZE_OPTIMIZED
- NEEDS_MANUAL_SIZE_CHECK
- NOT_READY
