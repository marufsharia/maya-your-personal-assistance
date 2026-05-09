# Smart Keyboard Service - Configuration

This directory contains the Python FastAPI backend for the Smart Keyboard voice service.

## Services

### Speech-to-Text (`speech_to_text.py`)
- Uses OpenAI's Whisper model for accurate speech recognition
- Supports 120+ languages
- Provides confidence scores
- Lazy-loads model on first use

### Language Detection (`language_detection.py`)
- Automatic language detection from transcribed text
- Multi-language confidence scoring
- Support for 15+ languages

### Voice Commands (`voice_commands.py`)
- Recognize special voice commands:
  - "delete last word"
  - "new line"
  - "send message"
  - Punctuation commands
- Distinguish between commands and dictation
- Extensible pattern system

## API Endpoints

### Health
- `GET /health` - Service health check
- `GET /ready` - Service readiness check

### Voice Processing
- `POST /api/v1/voice/transcribe` - Convert audio to text
- `POST /api/v1/voice/detect-language` - Detect language from audio
- `POST /api/v1/voice/command` - Process voice command
- `GET /api/v1/voice/languages` - Get supported languages
- `GET /api/v1/status` - Get service status

## Installation

```bash
# Create virtual environment
python -m venv venv
source venv/Scripts/activate  # On Windows

# Install dependencies
pip install -r requirements.txt

# (First run only) Download Whisper model
python -c "import whisper; whisper.load_model('base')"
```

## Running

```bash
# Development
python -m uvicorn app.main:app --reload --host 127.0.0.1 --port 8000

# Production
python -m uvicorn app.main:app --host 0.0.0.0 --port 8000
```

## Environment Variables

```bash
SERVICE_HOST=127.0.0.1
SERVICE_PORT=8000
ENVIRONMENT=development
```

## Performance Notes

- First request may take longer as Whisper model loads
- Recommend 2GB+ RAM for comfortable operation
- GPU support optional but recommended for better performance
- Audio files up to 25MB supported (Whisper limit)
