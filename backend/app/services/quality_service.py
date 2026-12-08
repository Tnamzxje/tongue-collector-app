from dataclasses import dataclass
from pathlib import Path

from PIL import Image, ImageOps, ImageStat, UnidentifiedImageError


MIN_HARD_FAIL_SHORT_SIDE = 600
MIN_PASS_SHORT_SIDE = 720
MIN_HIGH_QUALITY_SHORT_SIDE = 1080
MIN_HARD_FAIL_TOTAL_PIXELS = 600_000

BLUR_FAIL_THRESHOLD = 80.0
BLUR_WARNING_THRESHOLD = 120.0

BRIGHTNESS_DARK_FAIL = 45.0
BRIGHTNESS_DARK_WARNING = 70.0
BRIGHTNESS_BRIGHT_WARNING = 200.0
BRIGHTNESS_BRIGHT_FAIL = 225.0
MAX_BLUR_SAMPLE_SIZE = 512
MAX_IMAGE_PIXELS = 24_000_000


@dataclass(frozen=True)
class QualityResult:
    blur_score: float
    brightness_score: float
    width: int
    height: int
    resolution_passed: bool
    quality_status: str
    messages: list[str]


class QualityCheckError(Exception):
    pass


def check_image_quality(image_path: Path) -> QualityResult:
    try:
        with Image.open(image_path) as image:
            if image.width * image.height > MAX_IMAGE_PIXELS:
                raise QualityCheckError("Image exceeds the 24 megapixel limit.")
            image = ImageOps.exif_transpose(image)
            width, height = image.size
            grayscale = image.convert("L")
    except Image.DecompressionBombError as exc:
        raise QualityCheckError("Image exceeds the 24 megapixel limit.") from exc
    except (OSError, UnidentifiedImageError) as exc:
        raise QualityCheckError("Uploaded file is not a valid image.") from exc

    blur_score = _laplacian_variance(grayscale)
    brightness_score = float(ImageStat.Stat(grayscale).mean[0])
    short_side = min(width, height)
    total_pixels = width * height
    resolution_hard_failed = (
        short_side < MIN_HARD_FAIL_SHORT_SIDE or total_pixels < MIN_HARD_FAIL_TOTAL_PIXELS
    )
    resolution_passed = not resolution_hard_failed

    messages: list[str] = []
    warnings: list[str] = []

    if blur_score < BLUR_FAIL_THRESHOLD:
        messages.append("Image is too blurry")
    elif blur_score < BLUR_WARNING_THRESHOLD:
        warnings.append("Image is slightly blurry but acceptable")

    if brightness_score < BRIGHTNESS_DARK_FAIL:
        messages.append("Image is too dark")
    elif brightness_score < BRIGHTNESS_DARK_WARNING:
        warnings.append("Image is slightly dark but acceptable")
    elif brightness_score > BRIGHTNESS_BRIGHT_FAIL:
        messages.append("Image is too bright")
    elif brightness_score > BRIGHTNESS_BRIGHT_WARNING:
        warnings.append("Image is slightly bright but acceptable")

    if resolution_hard_failed:
        messages.append("Image resolution is too low")
    elif short_side < MIN_HIGH_QUALITY_SHORT_SIDE:
        if short_side < MIN_PASS_SHORT_SIDE:
            warnings.append("Image resolution is low but acceptable")
        else:
            warnings.append("Image resolution is moderate but acceptable")

    if not messages:
        messages.extend(warnings or ["Image quality is acceptable"])

    return QualityResult(
        blur_score=round(blur_score, 2),
        brightness_score=round(brightness_score, 2),
        width=width,
        height=height,
        resolution_passed=resolution_passed,
        quality_status=(
            "failed"
            if any(_is_hard_failure_message(message) for message in messages)
            else "passed"
        ),
        messages=messages,
    )


def _laplacian_variance(grayscale: Image.Image) -> float:
    sample = grayscale.copy()
    sample.thumbnail((MAX_BLUR_SAMPLE_SIZE, MAX_BLUR_SAMPLE_SIZE))
    width, height = sample.size
    if width < 3 or height < 3:
        return 0.0

    pixels = list(sample.getdata())
    values: list[float] = []
    for y in range(1, height - 1):
        row_offset = y * width
        for x in range(1, width - 1):
            index = row_offset + x
            laplacian = (
                -4 * pixels[index]
                + pixels[index - 1]
                + pixels[index + 1]
                + pixels[index - width]
                + pixels[index + width]
            )
            values.append(float(laplacian))

    if not values:
        return 0.0

    mean = sum(values) / len(values)
    return sum((value - mean) ** 2 for value in values) / len(values)


def _is_hard_failure_message(message: str) -> bool:
    return message in {
        "Image is too blurry",
        "Image is too dark",
        "Image is too bright",
        "Image resolution is too low",
    }
