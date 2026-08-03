from functools import lru_cache
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    app_name: str = "VisionAid API"
    environment: str = "development"
    vision_api_url: str = "https://api.openai.com/v1/chat/completions"
    vision_api_key: str = ""
    vision_model: str = "gpt-4o-mini"
    google_vision_api_key: str = ""
    ollama_url: str = "http://127.0.0.1:11434"
    ollama_vision_model: str = "gemma3:4b"
    prefer_local_vision: bool = True
    allowed_origins: str = "*"
    max_upload_mb: int = 10
    rate_limit_per_minute: int = 30
    enable_server_ocr: bool = True
    enable_server_detection: bool = True
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @property
    def origins(self) -> list[str]:
        return [value.strip() for value in self.allowed_origins.split(",")]


@lru_cache
def get_settings() -> Settings:
    return Settings()
