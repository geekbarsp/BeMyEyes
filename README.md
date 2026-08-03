# VisionAid

VisionAid is a camera-first Flutter/Android visual assistance application backed by a
Python FastAPI multimodal vision gateway. It opens directly to the rear camera and
uses the wake word **Yuji** for hands-free scene questions, OCR, object detection, and
spoken results. Supporting services include local history/settings and a deliberately
confirmed emergency contact flow.

## Repository

- `mobile/` — Flutter UI, camera, speech, ML Kit OCR/object detection, Hive storage
- `backend/` — FastAPI validation, safety prompts, provider integration, OCR/YOLO APIs

See [`mobile/README.md`](mobile/README.md) and [`backend/README.md`](backend/README.md)
for exact setup commands. Start the backend first, then configure its reachable URL in
the app. The backend API key belongs only in `backend/.env`.

## Architecture and feature flow

The Flutter presentation layer (`screens`, `widgets`) calls application state in
`providers`, which coordinates models, Hive persistence, device services, and the API
client. Local OCR and object classification work without internet. Scene descriptions
and visual questions require the backend. The backend separates API routes, request
validation, AI prompts, models, and service adapters.

No uploaded image is written by the backend. The phone deletes captured temporary
images after processing unless image retention is explicitly enabled. History stores
text only. Emergency calls/messages are opened in the system app only after a long
press and voice confirmation; the user still controls the final action.

## Important safety boundary

VisionAid is an assistance tool, not a replacement for a cane, guide dog, trained
assistant, medical professional, or traffic/navigation judgment. Computer vision can
miss hazards and misread labels. The AI prompt never guarantees a safe path or claims
precise distance without depth data.

## Test commands

```powershell
cd backend
python -m venv .venv
.venv\Scripts\Activate.ps1
pip install -r requirements.txt
pytest

cd ..\mobile
flutter pub get
flutter test
flutter analyze
```
