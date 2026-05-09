from __future__ import annotations

import json
import urllib.request
import urllib.parse
import urllib.error
from app.services.providers.base import AiProvider


class MyMemoryProvider(AiProvider):
    """Free translation provider using MyMemory API.
    
    Free tier: 1000 words/day without API key.
    Rate limit: 10 requests/minute.
    """
    
    BASE_URL = "https://api.mymemory.translated.net/get"
    MAX_LENGTH = 500
    
    def __init__(self, api_key: str | None = None):
        self._api_key = api_key
    
    def rewrite(self, text: str, tone: str) -> str:
        return self._mock_rewrite(text, tone)
    
    def summarize(self, text: str) -> str:
        return self._mock_summarize(text)
    
    def translate(self, text: str, source_language: str, target_language: str) -> str:
        if source_language == target_language:
            return text
        
        lang_pair = f"{source_language}|{target_language}"
        encoded_text = urllib.parse.quote(text)
        
        url = f"{self.BASE_URL}?q={encoded_text}&langpair={lang_pair}"
        
        if self._api_key:
            url += f"&key={urllib.parse.quote(self._api_key)}"
        
        try:
            with urllib.request.urlopen(url, timeout=10) as response:
                data = json.loads(response.read().decode())
                if data.get('responseStatus') == 200:
                    return data['responseData']['translatedText']
                return text
        except (urllib.error.URLError, urllib.error.HTTPError, json.JSONDecodeError):
            return text
    
    def speech_to_text(self, language: str) -> str:
        return "Speech-to-text requires local STT service (Whisper/C Whisper)."
    
    def _mock_rewrite(self, text: str, tone: str) -> str:
        normalized = ' '.join(text.split())
        if tone == 'formal':
            return f'Please note: {normalized[:1].upper() + normalized[1:]}'
        if tone == 'casual':
            return f'Hey, {normalized}'
        if tone == 'professional':
            return f'Regarding your inquiry: {normalized}'
        if tone == 'friendly':
            return f'Great question! {normalized}'
        return normalized
    
    def _mock_summarize(self, text: str) -> str:
        sentences = text.split('. ')
        if len(sentences) <= 2:
            return text
        
        summary = '. '.join(sentences[:2])
        if not summary.endswith(('.', '!', '?')):
            summary += '.'
        return summary


class LibreTranslateProvider(AiProvider):
    """Self-hosted LibreTranslate provider.
    
    Requires running LibreTranslate server.
    Free and open source.
    """
    
    def __init__(self, base_url: str = "http://localhost:5000"):
        self._base_url = base_url.rstrip('/')
    
    def rewrite(self, text: str, tone: str) -> str:
        return MyMemoryProvider().rewrite(text, tone)
    
    def summarize(self, text: str) -> str:
        return MyMemoryProvider().summarize(text)
    
    def translate(self, text: str, source_language: str, target_language: str) -> str:
        if source_language == target_language:
            return text
        
        url = f"{self._base_url}/translate"
        data = {
            "q": text,
            "source": source_language,
            "target": target_language,
            "format": "text",
        }
        
        try:
            req = urllib.request.Request(
                url,
                data=json.dumps(data).encode('utf-8'),
                headers={'Content-Type': 'application/json'},
            )
            with urllib.request.urlopen(req, timeout=30) as response:
                result = json.loads(response.read().decode())
                return result.get('translatedText', text)
        except (urllib.error.URLError, urllib.error.HTTPError, json.JSONDecodeError):
            return MyMemoryProvider().translate(text, source_language, target_language)
    
    def speech_to_text(self, language: str) -> str:
        return "Install Whisper locally for offline STT."


class GoogleTranslateProvider(AiProvider):
    """Google Translate scraping (uses rapidapi for production).
    
    NOTE: For development only. Use LibreTranslate for production.
    """
    
    def rewrite(self, text: str, tone: str) -> str:
        return MyMemoryProvider().rewrite(text, tone)
    
    def summarize(self, text: str) -> str:
        return MyMemoryProvider().summarize(text)
    
    def translate(self, text: str, source_language: str, target_language: str) -> str:
        return MyMemoryProvider().translate(text, source_language, target_language)
    
    def speech_to_text(self, language: str) -> str:
        return "Use Google Cloud Speech-to-Text API for production."