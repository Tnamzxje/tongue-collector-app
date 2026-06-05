---

### `docs/08_QUALITY_CHECK.md`

````md
# Image Quality Check

## MVP quality checks

### Blur detection

Use Laplacian variance.
If blur_score < threshold, mark image as blurry.

### Brightness detection

Use average pixel intensity.
If brightness_score too low, image is too dark.
If brightness_score too high, image is overexposed.

### Resolution check

Minimum recommended resolution:

- width >= 1080
- height >= 1080

## Output

```json
{
  "blur_score": 120.5,
  "brightness_score": 138.2,
  "resolution_passed": true,
  "quality_status": "passed",
  "message": "Image quality is acceptable"
}
```
````
