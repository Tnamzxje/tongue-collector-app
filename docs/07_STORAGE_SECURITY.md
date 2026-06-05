---

### `docs/07_STORAGE_SECURITY.md`

````md
# Storage and Security

## Privacy rules

- Do not store patient name
- Do not store phone number
- Do not store national ID
- Do not store full face image if avoidable
- Use patient_code only

## Storage structure

```text
storage/
  sessions/
    SESSION_000001/
      image_1.jpg
      image_2.jpg
      image_3.jpg
      selected.jpg
      metadata.json
      quality_report.json
```
````
