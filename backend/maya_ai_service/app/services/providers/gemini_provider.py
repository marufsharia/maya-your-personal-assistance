from __future__ import annotations

import json
import urllib.error
import urllib.parse
import urllib.request

from app.services.providers.base import AiProvider


class GeminiProvider(AiProvider):
    """Google Gemini provider using the public Generative Language API."""

    API_BASE = "https://generativelanguage.googleapis.com/v1beta"

    def __init__(self, api_key: str, model: str = "gemini-1.5-flash", timeout_seconds: int = 30):
        key = api_key.strip()
        if not key:
            raise ValueError("Gemini API key is required.")
        self._api_key = key
        self._model = model
        self._timeout_seconds = timeout_seconds

    def rewrite(self, text: str, tone: str) -> str:
        prompt = (
            "You are an expert writing assistant. "
            f"Rewrite the following text with a {tone} tone. "
            "Preserve the original meaning and output only the rewritten text.\n\n"
            f"Text:\n{text}"
        )
        return self._generate(prompt)

    def summarize(self, text: str) -> str:
        prompt = (
            "Summarize the following text into concise bullet points. "
            "Keep key facts and action items.\n\n"
            f"Text:\n{text}"
        )
        return self._generate(prompt)

    def translate(self, text: str, source_language: str, target_language: str) -> str:
        if source_language == target_language:
            return text

        prompt = (
            "Translate the following text. "
            f"Source language: {source_language}. "
            f"Target language: {target_language}. "
            "Preserve formatting and output only the translation.\n\n"
            f"Text:\n{text}"
        )
        return self._generate(prompt)

    def speech_to_text(self, language: str) -> str:
        return (
            f"Speech-to-text is not configured for language={language}. "
            "Use an STT engine and send transcript text to AI endpoints."
        )

    def _generate(self, prompt: str) -> str:
        url = (
            f"{self.API_BASE}/models/{urllib.parse.quote(self._model)}:generateContent"
            f"?key={urllib.parse.quote(self._api_key)}"
        )

        payload = {
            "contents": [
                {
                    "parts": [
                        {"text": prompt},
                    ]
                }
            ],
            "generationConfig": {
                "temperature": 0.4,
                "maxOutputTokens": 1024,
            },
        }

        request = urllib.request.Request(
            url,
            method="POST",
            headers={"Content-Type": "application/json"},
            data=json.dumps(payload).encode("utf-8"),
        )

        try:
            with urllib.request.urlopen(request, timeout=self._timeout_seconds) as response:
                raw = response.read().decode("utf-8")
        except urllib.error.HTTPError as error:
            details = error.read().decode("utf-8", errors="ignore")
            raise RuntimeError(f"Gemini API HTTP error: {error.code} {details}") from error
        except urllib.error.URLError as error:
            raise RuntimeError(f"Gemini API network error: {error}") from error

        try:
            data = json.loads(raw)
            candidates = data.get("candidates") or []
            if not candidates:
                raise RuntimeError("Gemini API returned no candidates.")
            content = candidates[0].get("content", {})
            parts = content.get("parts") or []
            result = "".join((part.get("text") or "") for part in parts).strip()
            if not result:
                raise RuntimeError("Gemini API returned an empty response.")
            return result
        except (TypeError, ValueError, KeyError) as error:
            raise RuntimeError("Invalid Gemini API response payload.") from error
