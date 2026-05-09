from __future__ import annotations

import json
import urllib.request
import urllib.parse
import urllib.error
from app.services.providers.base import AiProvider


class GoogleTranslateProvider(AiProvider):
    """Google Translate API provider.
    
    Free tier: 500,000 characters/month (API key required).
    Get API key: https://cloud.google.com/translate/docs/setup
    """
    
    BASE_URL = "https://translation.googleapis.com/language/translate/v2"
    
    def __init__(self, api_key: str | None = None):
        self._api_key = api_key or ""
    
    def rewrite(self, text: str, tone: str) -> str:
        return self._mock_rewrite(text, tone)
    
    def summarize(self, text: str) -> str:
        return self._mock_summarize(text)
    
    def translate(self, text: str, source_language: str, target_language: str) -> str:
        if source_language == target_language:
            return text
        
        if not self._api_key:
            return self._fallback_translate(text, source_language, target_language)
        
        params = {
            "key": self._api_key,
            "q": text,
            "source": source_language,
            "target": target_language,
            "format": "text",
        }
        
        url = f"{self.BASE_URL}?{urllib.parse.urlencode(params)}"
        
        try:
            with urllib.request.urlopen(url, timeout=30) as response:
                data = json.loads(response.read().decode())
                if 'data' in data and 'translations' in data['data']:
                    translations = data['data']['translations']
                    if translations:
                        return translations[0].get('translatedText', text)
                return text
        except (urllib.error.URLError, urllib.error.HTTPError, json.JSONDecodeError):
            return self._fallback_translate(text, source_language, target_language)
    
    def speech_to_text(self, language: str) -> str:
        return "Use Google Cloud Speech-to-Text API for production."
    
    def _fallback_translate(self, text: str, source_language: str, target_language: str) -> str:
        return MyMemoryProvider().translate(text, source_language, target_language)
    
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


class MyMemoryProvider(AiProvider):
    """Free translation provider using MyMemory API.
    
    Free tier: 1000 words/day without API key.
    Rate limit: 10 requests/minute.
    """
    
    BASE_URL = "https://api.mymemory.ged/get"
    
    def __init__(self, api_key: str | None = None):
        self._api_key = api_key
    
    def rewrite(self, text: str, tone: str) -> str:
        return GoogleTranslateProvider().rewrite(text, tone)
    
    def summarize(self, text: str) -> str:
        return GoogleTranslateProvider().summarize(text)
    
    def translate(self, text: str, source_language: str, target_language: str) -> str:
        if source_language == target_language:
            return text
        
        lang_pair = f"{source_language}|{target_language}"
        encoded_text = urllib.parse.quote(text)
        
        url = f"{self.BASE_URL}?q={encoded_text}&langpair={lang_pair}"
        
        if self._api_key:
            url += f"&key={self._api_key}"
        
        try:
            with urllib.request.urlopen(url, timeout=10) as response:
                data = json.loads(response.read().decode())
                if data.get('responseStatus') == 200:
                    return data['responseData']['translatedText']
                return text
        except (urllib.error.URLError, urllib.error.HTTPError, json.JSONDecodeError):
            return f"[{target_language}] {text}"
    
    def speech_to_text(self, language: str) -> str:
        return "Speech-to-text requires local STT service."
    
    def _mock_rewrite(self, text: str, tone: str) -> str:
        normalized = ' '.join(text.split())
        if tone == 'formal':
            return f'Please note: {normalized[:1].upper() + normalized[1:]}'
        if tone == 'casual':
            return f'Hey, {normalized}'
        return normalized
    
    def _mock_summarize(self, text: str) -> str:
        sentences = text.split('. ')
        if len(sentences) <= 2:
            return text
        return '. '.join(sentences[:2]) + '.'