# Speech-to-text processing using Whisper

import logging
from typing import Optional
import whisper
from pathlib import Path

logger = logging.getLogger(__name__)

class WhisperProcessor:
    """Wrapper for OpenAI Whisper speech-to-text"""
    
    _instance = None
    _model = None
    
    def __new__(cls):
        if cls._instance is None:
            cls._instance = super(WhisperProcessor, cls).__new__(cls)
        return cls._instance
    
    def __init__(self):
        """Initialize Whisper processor"""
        if WhisperProcessor._model is None:
            logger.info("Loading Whisper model...")
            # Use 'base' model for balance between speed and accuracy
            # Options: tiny, base, small, medium, large
            try:
                WhisperProcessor._model = whisper.load_model("base")
                logger.info("Whisper model loaded successfully")
            except Exception as e:
                logger.error(f"Failed to load Whisper model: {e}")
                raise
    
    def transcribe(
        self,
        audio_path: str,
        language: Optional[str] = None,
    ) -> dict:
        """
        Transcribe audio file to text
        
        Args:
            audio_path: Path to audio file
            language: Optional language code (e.g., 'en', 'bn', 'hi')
        
        Returns:
            dict: Transcribed text and metadata
        
        Raises:
            FileNotFoundError: If audio file doesn't exist
            Exception: If transcription fails
        """
        if not Path(audio_path).exists():
            raise FileNotFoundError(f"Audio file not found: {audio_path}")
        
        try:
            logger.info(f"Transcribing audio: {audio_path}")
            
            # Transcribe with optional language hint
            options = {}
            if language:
                options['language'] = language
            
            result = WhisperProcessor._model.transcribe(
                audio_path,
                **options
            )
            
            logger.info(f"Transcription complete. Text: {result['text'][:100]}...")
            
            return {
                'text': result['text'],
                'language': result.get('language', 'unknown'),
                'segments': result.get('segments', []),
                'confidence': self._calculate_confidence(result),
            }
        
        except Exception as e:
            logger.error(f"Transcription failed: {e}")
            raise
    
    def detect_language(self, audio_path: str) -> str:
        """
        Detect language from audio without full transcription
        
        Args:
            audio_path: Path to audio file
        
        Returns:
            str: Detected language code (e.g., 'en', 'bn')
        
        Raises:
            FileNotFoundError: If audio file doesn't exist
        """
        if not Path(audio_path).exists():
            raise FileNotFoundError(f"Audio file not found: {audio_path}")
        
        try:
            logger.info(f"Detecting language for: {audio_path}")
            
            # Load audio and detect language
            audio = whisper.load_audio(audio_path)
            audio = whisper.pad_or_trim(audio)
            mel = whisper.log_mel_spectrogram(audio).to(WhisperProcessor._model.device)
            
            # Detect language
            _, probs = WhisperProcessor._model.detect_language(mel)
            detected_lang = max(probs, key=probs.get)
            
            logger.info(f"Detected language: {detected_lang}")
            return detected_lang
        
        except Exception as e:
            logger.error(f"Language detection failed: {e}")
            raise
    
    @staticmethod
    def _calculate_confidence(result: dict) -> float:
        """
        Calculate overall confidence score from Whisper result
        
        Args:
            result: Whisper transcription result
        
        Returns:
            float: Confidence score between 0.0 and 1.0
        """
        try:
            segments = result.get('segments', [])
            if not segments:
                return 0.5  # Default confidence
            
            # Average confidence from segments
            confidences = [seg.get('confidence', 0.5) for seg in segments if 'confidence' in seg]
            
            if confidences:
                return sum(confidences) / len(confidences)
            
            # If no confidence in segments, return based on text length
            # Longer, more coherent text = higher confidence
            text = result.get('text', '')
            return min(0.9, len(text) / 100.0)
        
        except Exception:
            return 0.5

# Singleton instance
whisper_processor = WhisperProcessor()
