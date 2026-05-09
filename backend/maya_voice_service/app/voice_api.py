# Voice API endpoints

import logging
import os
import tempfile
from fastapi import APIRouter, UploadFile, File, Form
from fastapi.responses import JSONResponse
from typing import Optional
import uuid

from app.speech_to_text import whisper_processor
from app.language_detection import language_detector
from app.voice_commands import voice_command_processor

logger = logging.getLogger(__name__)

router = APIRouter()

@router.post("/voice/transcribe")
async def transcribe_audio(
    audio: UploadFile = File(...),
    language: Optional[str] = Form(None),
):
    """
    Transcribe audio to text
    
    Args:
        audio: Audio file (supports WAV, MP3, OGG, FLAC)
        language: Optional language code for hint (e.g., 'en', 'bn')
    
    Returns:
        dict: Transcribed text and metadata
    """
    try:
        # Save uploaded file temporarily
        with tempfile.NamedTemporaryFile(delete=False, suffix='.wav') as tmp_file:
            content = await audio.read()
            tmp_file.write(content)
            tmp_path = tmp_file.name
        
        try:
            # Process audio
            detected_language = language or whisper_processor.detect_language(tmp_path)
            result = whisper_processor.transcribe(tmp_path, language=detected_language)
            
            return {
                "status": "success",
                "data": {
                    "id": str(uuid.uuid4()),
                    "text": result['text'],
                    "recognizedLanguage": result.get('language', detected_language),
                    "confidence": result['confidence'],
                    "commandType": "dictation",
                    "recordingDurationMs": 0,
                    "alternativeTexts": [],
                    "timestamp": None,
                },
            }
        
        finally:
            # Clean up temporary file
            if os.path.exists(tmp_path):
                os.remove(tmp_path)
    
    except Exception as e:
        logger.error(f"Transcription error: {e}")
        return JSONResponse(
            status_code=500,
            content={
                "status": "error",
                "error": {
                    "code": "TRANSCRIPTION_ERROR",
                    "message": str(e),
                },
            },
        )

@router.post("/voice/detect-language")
async def detect_language(audio: UploadFile = File(...)):
    """
    Detect language from audio
    
    Args:
        audio: Audio file
    
    Returns:
        dict: Detected language code
    """
    try:
        with tempfile.NamedTemporaryFile(delete=False, suffix='.wav') as tmp_file:
            content = await audio.read()
            tmp_file.write(content)
            tmp_path = tmp_file.name
        
        try:
            # Detect language
            detected_lang = whisper_processor.detect_language(tmp_path)
            
            return {
                "status": "success",
                "language": detected_lang,
            }
        
        finally:
            if os.path.exists(tmp_path):
                os.remove(tmp_path)
    
    except Exception as e:
        logger.error(f"Language detection error: {e}")
        return JSONResponse(
            status_code=500,
            content={
                "status": "error",
                "error": {
                    "code": "LANGUAGE_DETECTION_ERROR",
                    "message": str(e),
                },
            },
        )

@router.post("/voice/command")
async def process_voice_command(
    audio: UploadFile = File(...),
    context: Optional[str] = Form(None),
):
    """
    Process voice command
    
    Args:
        audio: Audio file
        context: Optional context for command recognition
    
    Returns:
        dict: Recognized command
    """
    try:
        with tempfile.NamedTemporaryFile(delete=False, suffix='.wav') as tmp_file:
            content = await audio.read()
            tmp_file.write(content)
            tmp_path = tmp_file.name
        
        try:
            # Transcribe first
            detected_language = whisper_processor.detect_language(tmp_path)
            result = whisper_processor.transcribe(tmp_path, language=detected_language)
            text = result['text']
            
            # Process as command
            command_result = voice_command_processor.process_command(text)
            
            return {
                "status": "success",
                "data": {
                    "id": str(uuid.uuid4()),
                    "text": command_result.get('text', text),
                    "recognizedLanguage": result.get('language', detected_language),
                    "confidence": command_result.get('confidence', result['confidence']),
                    "commandType": command_result.get('type', 'dictation'),
                    "recordingDurationMs": 0,
                    "alternativeTexts": [],
                    "timestamp": None,
                },
            }
        
        finally:
            if os.path.exists(tmp_path):
                os.remove(tmp_path)
    
    except Exception as e:
        logger.error(f"Command processing error: {e}")
        return JSONResponse(
            status_code=500,
            content={
                "status": "error",
                "error": {
                    "code": "COMMAND_PROCESSING_ERROR",
                    "message": str(e),
                },
            },
        )

@router.get("/voice/languages")
async def get_languages():
    """
    Get list of supported languages
    
    Returns:
        dict: Supported languages
    """
    try:
        languages = language_detector.get_supported_languages()
        lang_list = [
            {"code": code, "name": name}
            for code, name in languages.items()
        ]
        
        return {
            "status": "success",
            "languages": lang_list,
        }
    
    except Exception as e:
        logger.error(f"Language list error: {e}")
        return JSONResponse(
            status_code=500,
            content={
                "status": "error",
                "error": {
                    "code": "LANGUAGE_LIST_ERROR",
                    "message": str(e),
                },
            },
        )

@router.get("/status")
async def get_status():
    """
    Get service status and configuration
    
    Returns:
        dict: Service status
    """
    return {
        "status": "operational",
        "service": "maya_voice_service",
        "version": "1.0.0",
        "capabilities": {
            "transcription": True,
            "languageDetection": True,
            "commandRecognition": True,
            "supportedLanguages": list(language_detector.get_supported_languages().keys()),
        },
    }
