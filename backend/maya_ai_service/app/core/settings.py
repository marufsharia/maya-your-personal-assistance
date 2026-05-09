import os
from dataclasses import dataclass


@dataclass(frozen=True)
class AiSettings:
    provider: str = os.getenv('MAYA_AI_PROVIDER', 'gemini')
    gemini_api_key: str | None = os.getenv('GEMINI_API_KEY')
    gemini_model: str = os.getenv('GEMINI_MODEL', 'gemini-1.5-flash')
    gemini_timeout_seconds: int = int(os.getenv('GEMINI_TIMEOUT_SECONDS', '30'))
    openai_api_key: str | None = os.getenv('OPENAI_API_KEY')
    openai_model: str = os.getenv('OPENAI_MODEL', 'gpt-4o-mini')
    ollama_base_url: str = os.getenv('OLLAMA_BASE_URL', 'http://127.0.0.1:11434')
    ollama_model: str = os.getenv('OLLAMA_MODEL', 'llama3.1')
    google_translate_key: str | None = os.getenv('GOOGLE_TRANSLATE_API_KEY')


settings = AiSettings()
