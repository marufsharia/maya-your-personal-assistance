from __future__ import annotations

from abc import ABC, abstractmethod


class AiProvider(ABC):
    @abstractmethod
    def rewrite(self, text: str, tone: str) -> str:
        raise NotImplementedError

    @abstractmethod
    def summarize(self, text: str) -> str:
        raise NotImplementedError

    @abstractmethod
    def translate(self, text: str, source_language: str, target_language: str) -> str:
        raise NotImplementedError

    @abstractmethod
    def speech_to_text(self, language: str) -> str:
        raise NotImplementedError
