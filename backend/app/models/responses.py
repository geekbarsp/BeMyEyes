from pydantic import BaseModel, Field


class SceneResponse(BaseModel):
    success: bool = True
    description: str
    warnings: list[str] = Field(default_factory=list)
    processing_time_ms: int


class AskResponse(BaseModel):
    success: bool = True
    answer: str
    confidence_note: str | None = None
    processing_time_ms: int


class TextResponse(BaseModel):
    success: bool = True
    text: str
    confidence: float | None = None
    warnings: list[str] = Field(default_factory=list)
    processing_time_ms: int


class Detection(BaseModel):
    label: str
    confidence: float
    direction: str
    box: list[float] = Field(default_factory=list)
    possible_hazard: bool = False


class DetectionResponse(BaseModel):
    success: bool = True
    detections: list[Detection]
    summary: str
    processing_time_ms: int
