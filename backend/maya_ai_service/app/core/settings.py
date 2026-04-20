import os
from dataclasses import dataclass


@dataclass(frozen=True)
class AiSettings:
    provider: str = os.getenv('MAYA_AI_PROVIDER', 'mock')
    openai_api_key: str | None = os.getenv('OPENAI_API_KEY')
    openai_model: str = os.getenv('OPENAI_MODEL', 'gpt-4o-mini')
    ollama_base_url: str = os.getenv('OLLAMA_BASE_URL', 'http://127.0.0.1:11434')
    ollama_model: str = os.getenv('OLLAMA_MODEL', 'llama3.1')


settings = AiSettings()
