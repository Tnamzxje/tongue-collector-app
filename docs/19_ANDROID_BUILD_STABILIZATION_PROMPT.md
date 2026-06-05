# Android Build Stabilization Prompt

## Goal

Make the Flutter mobile app build and run reliably from terminal on Windows + Android Emulator.

This task is for build/runtime environment stabilization only.

## Current status

The project backend, dashboard, and mobile code have already passed validation.

Flutter environment now works:

- git --version works
- flutter --version works
- adb version works
- flutter doctor shows Android toolchain OK
- flutter pub get works
- flutter analyze runs with only info-level warnings
- flutter test passes

Current issue:

`flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000`

starts Android build, but Gradle fails with:

```text
Gradle build daemon disappeared unexpectedly
JVM crash log found: mobile/android/hs_err_pid31260.log
Error: Gradle task assembleDebug failed with exit code 1
```

During first build, Gradle downloaded/installed Android NDK, Build-Tools 36, Android SDK Platform 36/35, then crashed around 25%.

## Strict scope

Do not add product features.

Do not modify:

- backend business logic
- API behavior
- mobile collection flow
- auth flow
- camera flow
- offline sync logic
- dashboard features

Do not implement:

- AI diagnosis
- doctor labeling
- annotation
- segmentation
- YOLO/SAM
- disease prediction
- dataset management
- audit logs

Only fix Android/Flutter build configuration and test scripts if needed.

## Tasks

### 1. Inspect Android project configuration

Check:

- mobile/android/gradle.properties
- mobile/android/settings.gradle
- mobile/android/build.gradle or build.gradle.kts
- mobile/android/app/build.gradle or build.gradle.kts
- mobile/pubspec.yaml
- mobile/android/hs_err_pid31260.log if it exists

Identify likely cause of Gradle daemon crash.

### 2. Apply safe build-stability fixes

If needed, update `mobile/android/gradle.properties` with conservative settings:

```properties
org.gradle.daemon=false
org.gradle.parallel=false
org.gradle.configureondemand=false
org.gradle.jvmargs=-Xmx2048m -XX:MaxMetaspaceSize=512m -XX:+HeapDumpOnOutOfMemoryError -Dfile.encoding=UTF-8
android.useAndroidX=true
android.enableJetifier=true
```

If memory is still risky, use:

```properties
org.gradle.jvmargs=-Xmx1536m -XX:MaxMetaspaceSize=384m -XX:+HeapDumpOnOutOfMemoryError -Dfile.encoding=UTF-8
```

Choose the safest option for this project.

### 3. Check Android SDK/NDK compatibility

Inspect compileSdk, targetSdk, minSdk, Gradle plugin, Kotlin configuration, and camera plugin requirements.

Do not upgrade major dependencies unless necessary.

Avoid large dependency changes.

### 4. Clean and rebuild

Run or instruct the following commands:

```powershell
cd mobile
cd android
.\gradlew --stop
cd ..

flutter clean
flutter pub get
flutter analyze
flutter test
flutter build apk --debug
```

If `flutter build apk --debug` passes, run:

```powershell
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

### 5. If build still fails

Read the latest crash log:

```text
mobile/android/hs_err_pid*.log
```

Summarize the cause.

Apply only minimal fixes based on the crash log.

### 6. Add helper script if useful

If helpful, create a Windows helper script:

```text
scripts/mobile_android_build_check.ps1
```

or

```text
mobile/scripts/android_build_check.ps1
```

The script should run:

- flutter clean
- flutter pub get
- flutter analyze
- flutter test
- flutter build apk --debug

Do not require backend to be running for build check.

## Expected output

Report:

1. What was inspected
2. Root cause or most likely cause
3. Files changed
4. Commands run
5. Whether these passed:
   - flutter pub get
   - flutter analyze
   - flutter test
   - flutter build apk --debug
   - flutter run

6. If flutter run was not executed, explain exactly why
7. Remaining manual steps, if any

## Decision

End with one of:

- ANDROID_BUILD_READY
- NEEDS_LOCAL_MANUAL_RETRY
- NOT_READY
