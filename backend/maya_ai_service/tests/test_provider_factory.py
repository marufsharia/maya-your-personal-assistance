from types import SimpleNamespace

from app.services.providers import factory
from app.services.providers.gemini_provider import GeminiProvider
from app.services.providers.mock_provider import MockAiProvider


def test_provider_factory_uses_gemini_when_key_present(monkeypatch):
    monkeypatch.setattr(
        factory,
        'settings',
        SimpleNamespace(
            provider='gemini',
            gemini_api_key='abc123',
            gemini_model='gemini-1.5-flash',
            gemini_timeout_seconds=10,
            google_translate_key=None,
        ),
    )

    provider = factory.ProviderFactory.create()

    assert isinstance(provider, GeminiProvider)


def test_provider_factory_falls_back_to_mock_without_key(monkeypatch):
    monkeypatch.setattr(
        factory,
        'settings',
        SimpleNamespace(
            provider='gemini',
            gemini_api_key=None,
            gemini_model='gemini-1.5-flash',
            gemini_timeout_seconds=10,
            google_translate_key=None,
        ),
    )

    provider = factory.ProviderFactory.create()

    assert isinstance(provider, MockAiProvider)


def test_runtime_configuration_rebuilds_provider(monkeypatch):
    monkeypatch.setattr(
        factory,
        'settings',
        SimpleNamespace(
            provider='mock',
            gemini_api_key=None,
            gemini_model='gemini-1.5-flash',
            gemini_timeout_seconds=10,
            google_translate_key=None,
        ),
    )

    provider = factory.configure_ai_runtime(
        provider='gemini',
        model='gemini-1.5-flash',
        gemini_api_key='runtime-key',
    )

    assert isinstance(provider, GeminiProvider)
    runtime = factory.get_ai_runtime_settings()
    assert runtime['provider'] == 'gemini'
    assert runtime['model'] == 'gemini-1.5-flash'
    assert runtime['has_runtime_gemini_key'] is True
