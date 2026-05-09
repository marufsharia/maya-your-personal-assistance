import json

import pytest

from app.services.providers.gemini_provider import GeminiProvider


class _FakeResponse:
    def __init__(self, payload):
        self._payload = payload

    def read(self):
        return self._payload.encode('utf-8')

    def __enter__(self):
        return self

    def __exit__(self, exc_type, exc_val, exc_tb):
        return False


def test_generate_parses_gemini_text(monkeypatch):
    payload = json.dumps(
        {
            'candidates': [
                {
                    'content': {
                        'parts': [
                            {'text': 'Hello'},
                            {'text': ' world'},
                        ]
                    }
                }
            ]
        }
    )

    def _fake_urlopen(_request, timeout):
        return _FakeResponse(payload)

    monkeypatch.setattr('urllib.request.urlopen', _fake_urlopen)

    provider = GeminiProvider(api_key='key', model='gemini-1.5-flash')
    result = provider._generate('say hello')

    assert result == 'Hello world'


def test_generate_raises_on_missing_candidates(monkeypatch):
    payload = json.dumps({'candidates': []})

    def _fake_urlopen(_request, timeout):
        return _FakeResponse(payload)

    monkeypatch.setattr('urllib.request.urlopen', _fake_urlopen)

    provider = GeminiProvider(api_key='key', model='gemini-1.5-flash')

    with pytest.raises(RuntimeError):
        provider._generate('bad response')
