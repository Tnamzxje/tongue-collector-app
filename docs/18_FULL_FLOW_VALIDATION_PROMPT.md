# Full Flow Validation Prompt

Read AGENTS.md, README.md, docs/16_COLLECTION_WORKFLOW.md, docs/17_TEST_DEMO_CHECKLIST.md, and the current project code.

## Goal

Validate the entire MVP flow before final manual device testing.

This is a validation-only task. Do not add new features.

## Current MVP Scope

The project goal is to build a mobile app for collecting tongue image data using smartphones in a hospital-like environment.

The MVP includes:

- Collector/admin login
- Mobile capture session creation
- Anonymized metadata input
- Consent confirmation
- Tongue image capture with camera
- 3-image capture flow
- Best-image selection
- Upload to backend
- Backend image storage
- Basic quality check
- Offline sync and retry
- Duplicate upload prevention using client_upload_id
- Admin dashboard for monitoring collected data

## Strict Rules

Do not implement:

- AI diagnosis
- Doctor labeling
- Annotation tools
- Segmentation
- YOLO
- SAM
- Disease prediction
- Dataset management phase
- Audit logs
- New research workflow features

Do not expand the product scope.

## Validation Tasks

### 1. Project structure validation

Check whether the project structure is clear and consistent:

- backend/
- mobile/
- docs/
- README.md
- AGENTS.md
- docker-compose.yml

Report if any important file is missing.

### 2. Backend validation

Validate:

- FastAPI app imports successfully
- Routes are registered correctly
- No /dataset route exists
- /auth/login works
- /sessions works with bearer token
- /images/upload works with bearer token
- /images/{image_id}/preview works with bearer token
- /dashboard/summary works with bearer token
- /admin/ serves dashboard HTML

Run available backend checks if possible:

- Python compile check
- FastAPI import check
- Route list check
- Docker Compose config check

### 3. Database validation

Check:

- Required tables exist in schema.sql
- No audit_logs table remains
- User table supports login
- Sessions table supports anonymized metadata
- Images table supports uploaded image metadata
- Quality report data is persisted
- client_upload_id exists for duplicate prevention

### 4. Mobile validation

Inspect mobile code and validate:

- Login screen calls backend /auth/login
- Token is saved locally
- Token is restored on app startup
- Logout clears token
- Create session flow exists
- Consent flow exists
- Camera flow exists
- 3-image capture logic exists
- Retake last image exists
- Preview and best-image selection exist
- Upload status screen exists
- Offline queue exists
- Captured images are copied to durable app storage
- Manual retry sync exists
- client_upload_id is sent during image upload

Run Flutter checks if Flutter is available:

- flutter pub get
- flutter analyze
- flutter test

If Flutter is not available, clearly report that mobile runtime validation was not performed.

### 5. End-to-end backend smoke test

If possible, run a backend smoke test:

1. Start or assume PostgreSQL is running
2. Create collector/admin user
3. Login as collector
4. Create a session
5. Upload a real or generated JPEG image
6. Verify quality_report is returned
7. Retry upload with the same client_upload_id
8. Confirm the same image record is returned
9. Login as admin
10. Check dashboard summary
11. Check image preview endpoint
12. Check /admin/ returns dashboard HTML

### 6. Scope leak check

Search the codebase for unwanted features:

- diagnosis
- disease prediction
- doctor labeling
- annotation
- segmentation
- YOLO
- SAM
- dataset export
- audit log

Report whether these are absent, or if any leftover code exists.

### 7. Documentation validation

Check whether README and docs explain:

- How to run backend
- How to run mobile
- How to use Android emulator API_BASE_URL
- How to run dashboard
- How to test upload
- How to test offline sync
- How to prepare demo screenshots/video

### 8. Final readiness report

Return a structured report with:

## Validation Summary

Use this format:

| Area           | Status            | Notes |
| -------------- | ----------------- | ----- |
| Backend        | PASS/PARTIAL/FAIL | ...   |
| Database       | PASS/PARTIAL/FAIL | ...   |
| Mobile Code    | PASS/PARTIAL/FAIL | ...   |
| Mobile Runtime | PASS/PARTIAL/FAIL | ...   |
| Dashboard      | PASS/PARTIAL/FAIL | ...   |
| Offline Sync   | PASS/PARTIAL/FAIL | ...   |
| Documentation  | PASS/PARTIAL/FAIL | ...   |
| Scope Control  | PASS/PARTIAL/FAIL | ...   |

## Issues Found

List issues by severity:

- Critical
- High
- Medium
- Low

## Minimal Fix Suggestions

If issues are found, suggest minimal fixes only.
Do not implement fixes unless explicitly asked.

## Final Manual Test Checklist

Generate a final checklist for the user to test on emulator or real device.

## Decision

End with one of:

- READY_FOR_FINAL_DEVICE_TEST
- NEEDS_SMALL_FIXES_BEFORE_DEVICE_TEST
- NOT_READY
