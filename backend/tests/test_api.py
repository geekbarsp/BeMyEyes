import io
from PIL import Image
from fastapi.testclient import TestClient
from app.main import app

client = TestClient(app)


def image_bytes() -> bytes:
    output = io.BytesIO()
    Image.new("RGB", (32, 32), "white").save(output, "JPEG")
    return output.getvalue()


def test_health():
    response = client.get("/api/health")
    assert response.status_code == 200
    assert response.json()["success"] is True


def test_rejects_invalid_file_type():
    response = client.post("/api/describe-scene", files={"image": ("test.txt", b"hello", "text/plain")})
    assert response.status_code == 415
    assert response.json()["success"] is False


def test_unconfigured_vision_has_consistent_error(monkeypatch):
    from app.services import vision_service

    monkeypatch.setattr(vision_service.get_settings(), "vision_api_key", "")
    monkeypatch.setattr(vision_service.get_settings(), "prefer_local_vision", False)
    response = client.post("/api/describe-scene", files={"image": ("view.jpg", image_bytes(), "image/jpeg")})
    assert response.status_code == 503
    assert set(response.json()) == {"success", "error", "message"}


def test_rejects_empty_question():
    response = client.post(
        "/api/ask-vision",
        files={"image": ("view.jpg", image_bytes(), "image/jpeg")},
        data={"question": ""},
    )
    assert response.status_code == 422
    assert response.json() == {
        "success": False,
        "error": "Invalid request.",
        "message": "Check the submitted fields and try again.",
    }
