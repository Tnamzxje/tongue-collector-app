# Code Review Checklist

## Backend

- API has validation
- Upload file type is checked
- Secrets are not hardcoded
- Patient identity is anonymized
- Error responses are clear

## Mobile

- Camera flow works
- User can retake image
- Metadata is saved
- Offline data is not lost
- Upload status is visible

## Data

- session_id is unique
- patient_code is anonymized
- image metadata is linked to session
- quality report is saved

## Security

- No real patient name
- No phone number
- No national ID
- No hardcoded API keys
