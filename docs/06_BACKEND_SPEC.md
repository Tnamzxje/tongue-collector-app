# Backend Spec

## Responsibilities

The backend stores:

- users
- anonymized patients
- capture sessions
- image metadata
- image file path
- quality check results

## Suggested modules

```text
app/
  main.py
  config.py
  database.py
  models/
  schemas/
  routers/
    auth.py
    sessions.py
    images.py
    dashboard.py
  services/
    storage_service.py
    quality_service.py
```
