# Language detection utilities

import logging
from typing import Dict, List
from langdetect import detect, detect_langs
import langdetect

logger = logging.getLogger(__name__)

class LanguageDetector:
    """Language detection utility"""
    
    # Supported languages with codes
    SUPPORTED_LANGUAGES = {
        'en': 'English',
        'bn': 'Bangla',
        'hi': 'Hindi',
        'es': 'Spanish',
        'fr': 'French',
        'de': 'German',
        'zh-cn': 'Chinese (Simplified)',
        'zh-tw': 'Chinese (Traditional)',
        'ja': 'Japanese',
        'ar': 'Arabic',
        'ru': 'Russian',
        'pt': 'Portuguese',
        'it': 'Italian',
        'ko': 'Korean',
        'tr': 'Turkish',
    }
    
    # Language code mappings
    LANGUAGE_MAP = {
        'en': 'en',
        'bn': 'bn',
        'hi': 'hi',
        'es': 'es',
        'fr': 'fr',
        'de': 'de',
        'zh': 'zh-cn',
        'zh-cn': 'zh-cn',
        'zh-tw': 'zh-tw',
        'ja': 'ja',
        'ar': 'ar',
        'ru': 'ru',
        'pt': 'pt',
        'it': 'it',
        'ko': 'ko',
        'tr': 'tr',
    }
    
    @staticmethod
    def detect_language(text: str) -> str:
        """
        Detect language from text
        
        Args:
            text: Text to analyze
        
        Returns:
            str: Language code (e.g., 'en', 'bn')
        """
        if not text or len(text.strip()) < 3:
            return 'en'  # Default to English for very short text
        
        try:
            lang = detect(text)
            # Normalize language code
            return LanguageDetector.LANGUAGE_MAP.get(lang, lang)
        except langdetect.LangDetectException:
            logger.warning(f"Could not detect language for text: {text[:50]}")
            return 'en'  # Default to English
        except Exception as e:
            logger.error(f"Language detection error: {e}")
            return 'en'
    
    @staticmethod
    def detect_language_with_confidence(text: str) -> Dict[str, float]:
        """
        Detect language with confidence scores
        
        Args:
            text: Text to analyze
        
        Returns:
            dict: Language codes with confidence scores
        """
        if not text or len(text.strip()) < 3:
            return {'en': 1.0}
        
        try:
            probs = detect_langs(text)
            result = {}
            
            for prob in probs:
                lang_code = LanguageDetector.LANGUAGE_MAP.get(prob.lang, prob.lang)
                result[lang_code] = prob.prob
            
            return result
        
        except langdetect.LangDetectException:
            logger.warning(f"Could not detect language for text: {text[:50]}")
            return {'en': 1.0}
        except Exception as e:
            logger.error(f"Language detection error: {e}")
            return {'en': 1.0}
    
    @staticmethod
    def get_supported_languages() -> Dict[str, str]:
        """Get list of supported languages"""
        return LanguageDetector.SUPPORTED_LANGUAGES.copy()
    
    @staticmethod
    def is_language_supported(lang_code: str) -> bool:
        """Check if language is supported"""
        normalized = LanguageDetector.LANGUAGE_MAP.get(lang_code, lang_code)
        return normalized in LanguageDetector.SUPPORTED_LANGUAGES
    
    @staticmethod
    def normalize_language_code(lang_code: str) -> str:
        """
        Normalize language code
        
        Args:
            lang_code: Language code to normalize
        
        Returns:
            str: Normalized language code
        """
        return LanguageDetector.LANGUAGE_MAP.get(lang_code, lang_code)

# Singleton instance
language_detector = LanguageDetector()
