# Requirements

## Functional requirements

### Authentication

- Collector can log in.
- Admin can view collected sessions.

### Capture session

Each session must include:

- session_id
- patient_code
- age_group
- gender
- department
- collector_id
- device_name
- capture_time
- consent_status

### Image capture

- Show capture instructions
- Open camera
- Show tongue alignment overlay
- Capture 3 images
- Allow preview
- Allow retake
- Allow selecting best image

### Quality check

The app should check:

- blur_score
- brightness_score
- image_resolution
- quality_status: passed/failed

### Offline mode

- Save data locally when network is unavailable
- Mark session as pending_upload
- Sync when network returns

### Upload

Upload:

- selected image
- optional extra images
- metadata JSON
- quality report

### Dashboard

Show:

- total sessions
- uploaded sessions
- pending upload sessions
- passed images
- failed images
