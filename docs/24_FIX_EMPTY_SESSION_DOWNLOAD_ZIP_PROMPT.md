# Fix Empty Session Download ZIP Prompt

## Goal

Fix admin session download ZIP endpoint.

Current issue:

In admin dashboard, clicking "Tải phiên này" downloads a ZIP file, but the ZIP is empty.

Example session:

```text
SESSION_1780586204574845
patient_code: BN004
status: uploaded
device: Xiaomi M2012K11AG POCO / Android 13 / SDK 33 / DEVICE_174A4A69
```

The downloaded file name is similar to:

```text
tongue_session_SESSION_1780586204574845.zip
```

But Windows Explorer shows:

```text
This folder is empty.
0 items
```

This is a bug.

## Strict scope

Fix only the session download ZIP behavior.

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
- unrelated dashboard changes

## Expected behavior

When admin clicks "Tải phiên này", the downloaded ZIP should contain:

```text
SESSION_<session_id>/
  metadata.json
  quality_reports.json
  images/
    image_1.jpg
    image_2.jpg
    image_3.jpg
    selected.jpg
```

If some image files are missing on disk, the ZIP must still include:

```text
SESSION_<session_id>/
  metadata.json
  quality_reports.json
  missing_files.json
```

The ZIP should never be empty for a valid session.

## Backend files to inspect

Inspect:

- backend/app/routers/sessions.py
- backend/app/routers/dashboard.py
- backend/app/routers/images.py
- backend/app/services/storage_service.py
- backend/app/models/core.py
- backend/app/schemas/sessions.py
- backend/db/schema.sql

Find the current download endpoint, likely:

```text
GET /sessions/{session_id}/download
```

or similar.

## Things to verify

### 1. Endpoint is protected

The endpoint should require a valid bearer token.

Admin role is preferred for download.

### 2. Correct session lookup

Use the exact session_id from dashboard.

If session does not exist, return 404.

### 3. Correct image lookup

Query all image records for the session.

Make sure the query uses the same session_id format stored in image_metadata.

Example:

```text
SESSION_1780586204574845
```

Do not accidentally query by numeric DB id if images store string session_id.

### 4. Correct file path resolution

Image records may store paths like:

```text
sessions/SESSION_xxx/image_1_xxx.jpg
```

or similar.

Resolve them safely relative to the configured storage root.

Do not use unsafe path joins that allow path traversal.

Recommended:

```python
storage_root = settings.storage_dir
image_path = storage_root / image_record.image_path
image_path = image_path.resolve()
assert image_path is inside storage_root.resolve()
```

If file exists, add it to ZIP.

If file does not exist, record it in `missing_files.json`.

### 5. ZIP buffer correctness

If using `io.BytesIO`, ensure:

```python
zip_buffer.seek(0)
```

before returning the response.

If using `ZipFile`, ensure the zip file is closed before returning.

### 6. Always include metadata

Even if there are no images, include:

```text
metadata.json
quality_reports.json
```

This prevents empty ZIP and helps debugging.

### 7. Correct response headers

Return:

```text
media_type="application/zip"
```

and header:

```text
Content-Disposition: attachment; filename="tongue_session_<session_id>.zip"
```

### 8. Dashboard button

Inspect:

- backend/app/static/dashboard/app.js
- backend/app/static/dashboard/index.html

Confirm the button calls the correct endpoint with the bearer token.

Confirm it downloads the response blob correctly.

Make sure the JS does not silently download an error page or empty blob.

If the server returns non-200, show a Vietnamese error:

```text
Không thể tải phiên này. Vui lòng kiểm tra lại dữ liệu ảnh.
```

## ZIP content format

Use this structure:

```text
SESSION_<session_id>/
  metadata.json
  quality_reports.json
  images/
    image_1.jpg
    image_2.jpg
    image_3.jpg
    selected.jpg
  missing_files.json
```

`metadata.json` should include:

- session_id
- patient_code
- age_group
- gender
- department
- device info
- capture_time
- consent_status
- upload status

`quality_reports.json` should include one quality report per image if available.

`missing_files.json` should include any image records whose files are missing on disk.

## Tests / validation

Add or update a smoke test if possible.

At minimum, run a local smoke validation:

1. Create or use a session with uploaded images.
2. Call the download endpoint with admin token.
3. Save ZIP to disk.
4. Open ZIP with Python `zipfile`.
5. Assert the ZIP contains at least:
   - metadata.json
   - quality_reports.json

6. If images exist in storage, assert image files are included.
7. Assert ZIP is not empty.

Suggested quick Python validation:

```python
import zipfile
from pathlib import Path

zip_path = Path("downloaded_test.zip")
with zipfile.ZipFile(zip_path, "r") as z:
    names = z.namelist()
    print(names)
    assert names, "ZIP is empty"
    assert any(name.endswith("metadata.json") for name in names)
    assert any(name.endswith("quality_reports.json") for name in names)
```

Run backend checks:

```powershell
cd backend
python -m compileall app
python -m pytest
```

If pytest is not configured, run compile and a manual smoke test.

## Manual test after fix

1. Start backend.
2. Open admin dashboard.
3. Login as admin.
4. Open an uploaded session.
5. Click "Tải phiên này".
6. Open the ZIP.
7. Confirm ZIP is not empty.
8. Confirm it contains metadata, quality report, and uploaded images.
9. If images are missing, confirm `missing_files.json` explains which files were missing.

## Expected output

Report:

1. Root cause of empty ZIP
2. Files changed
3. Endpoint fixed
4. ZIP structure implemented
5. Commands run and pass/fail
6. Manual test steps
7. Whether existing sessions can now be downloaded or only new sessions

## Decision

End with one of:

- SESSION_DOWNLOAD_ZIP_FIXED
- NEEDS_MANUAL_DOWNLOAD_TEST
- NOT_READY
