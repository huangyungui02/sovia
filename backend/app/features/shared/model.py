from functools import lru_cache

from langchain_google_genai import ChatGoogleGenerativeAI

from ...settings import get_settings


@lru_cache(maxsize=1)
def get_model() -> ChatGoogleGenerativeAI:
    settings = get_settings()
    return ChatGoogleGenerativeAI(
        base_url=settings.ai_base_url,
        api_key=settings.ai_api_key,
        model=settings.ai_model,
        thinking_level="low",
    )
