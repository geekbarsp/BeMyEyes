import io
from PIL import Image, UnidentifiedImageError
from fastapi import UploadFile
from app.core.config import get_settings
from app.core.errors import AppError

ALLOWED_TYPES = {"image/jpeg", "image/png", "image/webp"}


async def validated_image(upload: UploadFile) -> bytes:
    settings = get_settings()
    if upload.content_type not in ALLOWED_TYPES:
        raise AppError("Invalid image type.", "Use a JPEG, PNG, or WebP image.", 415)
    data = await upload.read(settings.max_upload_mb * 1024 * 1024 + 1)
    await upload.close()
    if not data or len(data) > settings.max_upload_mb * 1024 * 1024:
        raise AppError("Invalid image size.", f"Images must be under {settings.max_upload_mb} MB.", 413)
    try:
        with Image.open(io.BytesIO(data)) as image:
            image.verify()
    except (UnidentifiedImageError, OSError):
        raise AppError("Invalid image.", "The uploaded file could not be decoded.", 400)
    return data
