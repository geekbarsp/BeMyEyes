import time
from fastapi import APIRouter, File, Form, UploadFile
from app.models.responses import AskResponse, DetectionResponse, SceneResponse, TextResponse
from app.prompts.vision import question_prompt, scene_prompt
from app.services.detection_service import detect
from app.services.image_service import validated_image
from app.services.google_product_service import identify_product
from app.services.ocr_service import read_text
from app.services.vision_service import analyze

router = APIRouter(prefix="/api")


@router.get("/health")
async def health() -> dict:
    return {"success": True, "status": "healthy", "service": "VisionAid API"}


@router.post("/describe-scene", response_model=SceneResponse)
async def describe_scene(
    image: UploadFile = File(...),
    preferred_language: str = Form("English", max_length=60),
    description_length: str = Form("brief", max_length=30),
    accessibility_preferences: str | None = Form(None, max_length=1000),
) -> SceneResponse:
    started = time.perf_counter()
    data = await validated_image(image)
    description = await analyze(data, image.content_type or "image/jpeg", scene_prompt(preferred_language[:60], description_length[:30], accessibility_preferences))
    warnings = ["Do not rely on VisionAid alone for navigation or safety decisions."]
    return SceneResponse(description=description, warnings=warnings, processing_time_ms=int((time.perf_counter() - started) * 1000))


@router.post("/ask-vision", response_model=AskResponse)
async def ask_vision(
    image: UploadFile = File(...),
    question: str = Form(..., min_length=1, max_length=1000),
    conversation_context: str | None = Form(None),
    preferred_language: str = Form("English", max_length=60),
) -> AskResponse:
    started = time.perf_counter()
    data = await validated_image(image)
    answer = await analyze(
        data,
        image.content_type or "image/jpeg",
        question_prompt(question, preferred_language[:60], conversation_context),
        detail="high",
        max_tokens=180,
    )
    return AskResponse(answer=answer, confidence_note="Verify important safety details independently.", processing_time_ms=int((time.perf_counter() - started) * 1000))


@router.post("/read-text", response_model=TextResponse)
async def server_read_text(image: UploadFile = File(...)) -> TextResponse:
    started = time.perf_counter()
    data = await validated_image(image)
    text, confidence, warnings = read_text(data)
    return TextResponse(text=text, confidence=confidence, warnings=warnings, processing_time_ms=int((time.perf_counter() - started) * 1000))


@router.post("/detect-objects", response_model=DetectionResponse)
async def detect_objects(image: UploadFile = File(...)) -> DetectionResponse:
    started = time.perf_counter()
    data = await validated_image(image)
    detections = detect(data)
    summary = ", ".join(f"{item['label']} {item['direction']}" for item in detections) or "No supported objects detected."
    return DetectionResponse(detections=detections, summary=summary, processing_time_ms=int((time.perf_counter() - started) * 1000))


@router.post("/identify-product")
async def identify_branded_product(
    image: UploadFile = File(...),
    visible_text: str = Form("", max_length=4000),
) -> dict:
    started = time.perf_counter()
    data = await validated_image(image)
    result = await identify_product(data, visible_text)
    return {
        "success": True,
        **result,
        "processing_time_ms": int((time.perf_counter() - started) * 1000),
    }
