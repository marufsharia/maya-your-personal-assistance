from app.core.settings import settings
from app.services.providers.base import AiProvider
from app.services.providers.gemini_provider import GeminiProvider
from app.services.providers.google_translate_provider import GoogleTranslateProvider
from app.services.providers.mymemory_provider import MyMemoryProvider
from app.services.providers.mock_provider import MockAiProvider


_runtime_provider: str | None = None
_runtime_model: str | None = None
_runtime_gemini_api_key: str | None = None


class ProviderFactory:
    @staticmethod
    def create(
        provider_override: str | None = None,
        model_override: str | None = None,
        gemini_api_key_override: str | None = None,
    ) -> AiProvider:
        provider = (provider_override or settings.provider).lower()
        gemini_model = model_override or settings.gemini_model
        gemini_api_key = gemini_api_key_override or settings.gemini_api_key

        if provider in {'gemini', 'google-gemini'}:
            if gemini_api_key:
                return GeminiProvider(
                    api_key=gemini_api_key,
                    model=gemini_model,
                    timeout_seconds=settings.gemini_timeout_seconds,
                )
            return MockAiProvider()

        if provider in {'google', 'googletranslate'}:
            api_key = getattr(settings, 'google_translate_key', None)
            return GoogleTranslateProvider(api_key)

        if provider in {'mymemory', 'free'}:
            return MyMemoryProvider()

        if provider in {'mock', 'local'}:
            return MockAiProvider()

        if gemini_api_key:
            return GeminiProvider(
                api_key=gemini_api_key,
                model=gemini_model,
                timeout_seconds=settings.gemini_timeout_seconds,
            )
        return MockAiProvider()


_provider = ProviderFactory.create()


def get_ai_provider() -> AiProvider:
    return _provider


def configure_ai_runtime(
    provider: str | None = None,
    model: str | None = None,
    gemini_api_key: str | None = None,
) -> AiProvider:
    global _provider, _runtime_provider, _runtime_model, _runtime_gemini_api_key

    if provider is not None:
        _runtime_provider = provider.strip() or None
    if model is not None:
        _runtime_model = model.strip() or None
    if gemini_api_key is not None:
        _runtime_gemini_api_key = gemini_api_key.strip() or None

    _provider = ProviderFactory.create(
        provider_override=_runtime_provider,
        model_override=_runtime_model,
        gemini_api_key_override=_runtime_gemini_api_key,
    )
    return _provider


def get_ai_runtime_settings() -> dict[str, str | bool]:
    effective_provider = _runtime_provider or settings.provider
    effective_model = _runtime_model or settings.gemini_model
    has_runtime_key = bool(_runtime_gemini_api_key)
    has_default_key = bool(settings.gemini_api_key)
    return {
        'provider': effective_provider,
        'model': effective_model,
        'has_runtime_gemini_key': has_runtime_key,
        'has_default_gemini_key': has_default_key,
    }
