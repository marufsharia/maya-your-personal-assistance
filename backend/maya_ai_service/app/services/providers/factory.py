from app.core.settings import settings
from app.services.providers.base import AiProvider
from app.services.providers.mock_provider import MockAiProvider


class ProviderFactory:
    @staticmethod
    def create() -> AiProvider:
        if settings.provider.lower() in {'mock', 'local'}:
            return MockAiProvider()

        # OpenAI/Ollama adapters can be added here without changing routes.
        return MockAiProvider()


_provider = ProviderFactory.create()


def get_ai_provider() -> AiProvider:
    return _provider
