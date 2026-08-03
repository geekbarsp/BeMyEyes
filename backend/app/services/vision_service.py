import base64
import httpx
from functools import lru_cache
from app.core.config import get_settings
from app.core.errors import AppError
from app.prompts.vision import SYSTEM_PROMPT


@lru_cache(maxsize=1)
def _http_client() -> httpx.AsyncClient:
    return httpx.AsyncClient(
        timeout=35,
        limits=httpx.Limits(max_keepalive_connections=5, max_connections=10),
    )


async def _analyze_locally(image: bytes, prompt: str) -> str:
    settings = get_settings()
    response = await _http_client().post(
        f"{settings.ollama_url.rstrip('/')}/api/chat",
        json={
            "model": settings.ollama_vision_model,
            "stream": False,
            "messages": [{
                "role": "user",
                "content": (
                    "You are Yuji, the Eyes4Me visual assistant for a blind user. "
                    "Inspect the image carefully, read visible labels, and answer "
                    "concisely. Never force branded packaging into broad categories "
                    "such as book, cup, or remote. Say when uncertain.\n\n" + prompt
                ),
                "images": [base64.b64encode(image).decode("ascii")],
            }],
            "options": {"temperature": 0, "num_predict": 180},
            "keep_alive": "10m",
        },
        timeout=60,
    )
    response.raise_for_status()
    answer = response.json()["message"]["content"].strip()
    if not answer:
        raise ValueError("Local vision returned no answer")
    return answer


async def analyze(
    image: bytes,
    mime: str,
    prompt: str,
    *,
    detail: str = "low",
    max_tokens: int = 300,
) -> str:
    settings = get_settings()
    if settings.prefer_local_vision:
        try:
            return await _analyze_locally(image, prompt)
        except (httpx.HTTPError, KeyError, TypeError, ValueError):
            # Fall through to the configured cloud provider when available.
            pass
    if not settings.vision_api_key:
        raise AppError(
            "Vision service is not configured.",
            "Set VISION_API_KEY on the backend and try again.",
            503,
        )
    encoded = base64.b64encode(image).decode("ascii")
    payload = {
        "model": settings.vision_model,
        "temperature": 0.1,
        "max_tokens": max_tokens,
        "messages": [
            {"role": "system", "content": SYSTEM_PROMPT},
            {"role": "user", "content": [
                {"type": "text", "text": prompt},
                {"type": "image_url", "image_url": {"url": f"data:{mime};base64,{encoded}", "detail": detail}},
            ]},
        ],
    }
    try:
        response = await _http_client().post(
            settings.vision_api_url,
            headers={"Authorization": f"Bearer {settings.vision_api_key}"},
            json=payload,
        )
        response.raise_for_status()
        result = response.json()
        return result["choices"][0]["message"]["content"].strip()
    except (httpx.HTTPError, KeyError, IndexError, TypeError) as exc:
        try:
            return await _analyze_locally(image, prompt)
        except (httpx.HTTPError, KeyError, TypeError, ValueError):
            raise AppError(
                "Unable to analyze the image.",
                "Check the backend vision provider configuration and try again.",
                502,
            ) from exc
