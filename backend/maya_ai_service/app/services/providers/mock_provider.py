from __future__ import annotations

from app.services.providers.base import AiProvider


class MockAiProvider(AiProvider):
    def rewrite(self, text: str, tone: str) -> str:
        normalized = ' '.join(text.split())
        if tone == 'formal':
            return f'Please note: {normalized[:1].upper() + normalized[1:]}'
        if tone == 'casual':
            return f'Hey, {normalized}'
        return self._improve_grammar(normalized)

    def summarize(self, text: str) -> str:
        cleaned = ' '.join(text.split())
        if len(cleaned) <= 180:
            return cleaned
        return f'{cleaned[:177]}...'

    def translate(self, text: str, source_language: str, target_language: str) -> str:
        if source_language != target_language:
            return f'[{source_language}->{target_language}] {text}'
        return text

    def speech_to_text(self, language: str) -> str:
        return f'Speech-to-text pipeline ready (language={language}).'

    @staticmethod
    def _improve_grammar(text: str) -> str:
        if not text:
            return text
        sentence = text[0].upper() + text[1:]
        if not sentence.endswith(('.', '!', '?')):
            sentence = f'{sentence}.'
        return sentence
