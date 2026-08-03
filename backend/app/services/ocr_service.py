import io
from PIL import Image, ImageStat
from app.core.errors import AppError


def read_text(image_bytes: bytes) -> tuple[str, float | None, list[str]]:
    try:
        import pytesseract
    except ImportError as exc:
        raise AppError("Server OCR unavailable.", "Use on-device text recognition or install Tesseract.", 503) from exc
    image = Image.open(io.BytesIO(image_bytes)).convert("RGB")
    warnings: list[str] = []
    if ImageStat.Stat(image.convert("L")).stddev[0] < 18:
        warnings.append("The image may be blurry or low contrast. Move closer and hold the camera steady.")
    data = pytesseract.image_to_data(image, output_type=pytesseract.Output.DICT)
    words, scores = [], []
    for word, raw_score in zip(data["text"], data["conf"]):
        word = word.strip()
        score = float(raw_score)
        if word and score >= 0:
            words.append(word)
            scores.append(score)
    text = " ".join(words)
    if not text:
        warnings.append("No readable text was found. Improve lighting and try again.")
    confidence = round(sum(scores) / len(scores) / 100, 3) if scores else None
    return text, confidence, warnings
