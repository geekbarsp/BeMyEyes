# VisionAid backend

From this directory, create a virtual environment, install `requirements.txt`, copy
`.env.example` to `.env`, and set the server-only `VISION_API_KEY`.

```powershell
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
uvicorn app.main:app --reload --host 0.0.0.0 --port 8000
```

Interactive API documentation is at `http://localhost:8000/api/docs`. Uploaded files
are validated in memory and are never persisted. Production deployments should use
HTTPS through a reverse proxy and set a restricted `ALLOWED_ORIGINS` value.

Tesseract must be installed on the host for the optional server OCR endpoint. Object
detection uses the bundled YOLOv4-tiny configuration and weights through OpenCV DNN.
The mobile app performs OCR and fallback object classification locally by default.
