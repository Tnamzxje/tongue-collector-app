# AGENTS.md

You are helping build TongueCollect Mobile, a smartphone-based hospital tongue image data collection app.

## Project goal

Build an MVP app to collect tongue images and basic anonymized metadata in a hospital setting.

## Current phase

Do not build diagnosis AI or doctor annotation yet.
Focus only on data collection, image capture, metadata, quality check, offline saving, upload, and dashboard.

## Tech stack

- Mobile: Flutter
- Backend: FastAPI
- Database: PostgreSQL
- Image storage: MinIO or local storage for MVP
- Dashboard: simple web admin, React optional

## Coding rules

- Make small changes per task.
- Explain what files were changed.
- Do not introduce unnecessary complex architecture.
- Prioritize clear folder structure and readable code.
- Use environment variables for secrets.
- Never store real patient names or phone numbers.
- Use anonymized patient_code only.

## Before coding

Read:

1. docs/00_PROJECT_OVERVIEW.md
2. docs/01_REQUIREMENTS.md
3. docs/09_DEVELOPMENT_PLAN.md

## Output style

After each task, report:

- What was implemented
- Files changed
- How to run/test
- What remains
