from functools import lru_cache
from pathlib import Path

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


BACKEND_ROOT = Path(__file__).resolve().parent.parent


class Settings(BaseSettings):
    ai_base_url: str = Field(min_length=1, validation_alias="AI_BASE_URL")
    ai_api_key: str = Field(min_length=1, validation_alias="AI_API_KEY")
    ai_model: str = Field(min_length=1, validation_alias="AI_MODEL")

    model_config = SettingsConfigDict(
        env_file=BACKEND_ROOT / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
        frozen=True,
    )


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    return Settings()
