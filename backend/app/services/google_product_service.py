import base64
import json
import re

import httpx

from app.core.config import get_settings


PRODUCT_WORDS = (
    "deodorant", "antiperspirant", "anti-perspirant", "wipes", "lotion",
    "cream", "shampoo", "conditioner", "soap", "toothpaste", "sanitizer",
    "perfume", "water", "juice", "milk",
)


def _product_word(text: str) -> str | None:
    normalized = re.sub(r"\s+", " ", text.lower())
    for word in PRODUCT_WORDS:
        if word in normalized:
            return "deodorant" if "perspirant" in word else word
    return None


async def identify_product(image: bytes, visible_text: str = "") -> dict:
    settings = get_settings()
    product = _product_word(visible_text)
    # Gemma examines the actual package, label, and shape together. Unlike the
    # obstacle detector, it is not restricted to COCO's broad object classes.
    try:
        prompt = (
            "Identify the single clearest branded retail product in this image. "
            "Read the visible label carefully and return the brand plus specific "
            "product type, for example 'Nivea deodorant' or 'baby wipes'. Never "
            "call product packaging a book, cup, remote, or phone. If the brand or "
            "product type is not visually supported, use label 'unknown'. Return "
            "only one JSON object exactly like {\"label\":\"Nivea deodorant\"}. "
            f"Phone OCR text (may contain errors): {visible_text[:1200]}"
        )
        async with httpx.AsyncClient(timeout=45) as client:
            local_response = await client.post(
                f"{settings.ollama_url.rstrip('/')}/api/chat",
                json={
                    "model": settings.ollama_vision_model,
                    "stream": False,
                    "format": "json",
                    "messages": [{
                        "role": "user",
                        "content": prompt,
                        "images": [base64.b64encode(image).decode("ascii")],
                    }],
                    "options": {"temperature": 0, "num_predict": 80},
                    "keep_alive": "10m",
                },
            )
            local_response.raise_for_status()
        content = local_response.json()["message"]["content"]
        parsed = json.loads(content)
        label = str(parsed.get("label", "")).strip().strip(". ")
        if label and label.lower() not in {"unknown", "uncertain", "none"}:
            return {
                "label": label,
                "source": "Google Gemma 3 local vision",
                "confidence": 0.88,
                "google_configured": bool(settings.google_vision_api_key),
            }
    except (httpx.HTTPError, KeyError, TypeError, ValueError, json.JSONDecodeError):
        pass

    if not settings.google_vision_api_key:
        return {
            "label": product,
            "source": "on-device text",
            "confidence": 0.65 if product else 0.0,
            "google_configured": False,
        }

    payload = {
        "requests": [{
            "image": {"content": base64.b64encode(image).decode("ascii")},
            "features": [
                {"type": "LOGO_DETECTION", "maxResults": 5},
                {"type": "WEB_DETECTION", "maxResults": 8},
                {"type": "TEXT_DETECTION", "maxResults": 10},
            ],
        }]
    }
    try:
        async with httpx.AsyncClient(timeout=20) as client:
            response = await client.post(
                "https://vision.googleapis.com/v1/images:annotate",
                params={"key": settings.google_vision_api_key},
                json=payload,
            )
            response.raise_for_status()
        annotation = response.json().get("responses", [{}])[0]
        logos = annotation.get("logoAnnotations", [])
        web = annotation.get("webDetection", {})
        guesses = web.get("bestGuessLabels", [])
        entities = web.get("webEntities", [])
        cloud_text = " ".join(
            item.get("description", "")
            for item in annotation.get("textAnnotations", [])[:4]
        )
        product = _product_word(f"{visible_text} {cloud_text}") or product
        brand = logos[0].get("description") if logos else None
        best_guess = guesses[0].get("label") if guesses else None
        if not best_guess:
            best_guess = next(
                (item.get("description") for item in entities
                 if item.get("description") and item.get("score", 0) >= 0.5),
                None,
            )
        if brand and product:
            label = f"{brand} {product}"
        else:
            label = best_guess or brand or product
        confidence = float(logos[0].get("score", 0.75)) if logos else (0.72 if best_guess else 0.6 if product else 0.0)
        return {
            "label": label,
            "source": "Google Cloud Vision",
            "confidence": round(confidence, 3),
            "google_configured": True,
        }
    except (httpx.HTTPError, KeyError, IndexError, TypeError, ValueError):
        return {
            "label": product,
            "source": "on-device text fallback",
            "confidence": 0.6 if product else 0.0,
            "google_configured": True,
        }
