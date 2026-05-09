# Maya AI Service (FastAPI)

Endpoints:

- POST /speech-to-text
- POST /rewrite
- POST /summarize
- POST /translate
- GET /health
- WS /ws

The service is isolated so the Flutter client can call it over REST and subscribe to streaming updates over WebSocket.

## Gemini Provider Configuration

Set these environment variables before starting the service:

```
MAYA_AI_PROVIDER=gemini
GEMINI_API_KEY=<your_gemini_api_key>
GEMINI_MODEL=gemini-1.5-flash
```

Optional:

```
GEMINI_TIMEOUT_SECONDS=30
```

The `GET /health` endpoint reports provider and Gemini configuration status.

## Run On Windows

1. Open terminal in `backend/maya_ai_service`.
2. Install dependencies:

```
pip install -r requirements.txt
```

3. Start dev server:

```
scripts\\run_dev_windows.bat
```

The API is available at `http://127.0.0.1:8000`.
