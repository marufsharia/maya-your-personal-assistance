from fastapi import APIRouter

from app.schemas.ai import (
    AiTextResponse,
    RewriteRequest,
    RuntimeAiSettingsRequest,
    RuntimeAiSettingsResponse,
    SpeechToTextRequest,
    SpeechToTextResponse,
    SummarizeRequest,
    TranslateRequest,
)
from app.services.providers.factory import (
    configure_ai_runtime,
    get_ai_provider,
    get_ai_runtime_settings,
)

router = APIRouter(tags=["ai"])


@router.post("/rewrite", response_model=AiTextResponse)
def rewrite(payload: RewriteRequest) -> AiTextResponse:
    provider = get_ai_provider()
    return AiTextResponse(result=provider.rewrite(payload.text, payload.tone))


@router.post("/summarize", response_model=AiTextResponse)
def summarize(payload: SummarizeRequest) -> AiTextResponse:
    provider = get_ai_provider()
    return AiTextResponse(result=provider.summarize(payload.text))


@router.post("/translate", response_model=AiTextResponse)
def translate(payload: TranslateRequest) -> AiTextResponse:
    provider = get_ai_provider()
    return AiTextResponse(
        result=provider.translate(
            payload.text,
            source_language=payload.source_language,
            target_language=payload.target_language,
        )
    )


@router.post("/speech-to-text", response_model=SpeechToTextResponse)
def speech_to_text(payload: SpeechToTextRequest) -> SpeechToTextResponse:
    provider = get_ai_provider()
    return SpeechToTextResponse(
        text=provider.speech_to_text(payload.language),
        language=payload.language,
    )


@router.get('/runtime-settings', response_model=RuntimeAiSettingsResponse)
def get_runtime_settings() -> RuntimeAiSettingsResponse:
    current = get_ai_runtime_settings()
    return RuntimeAiSettingsResponse(**current)


@router.post('/runtime-settings', response_model=RuntimeAiSettingsResponse)
def set_runtime_settings(payload: RuntimeAiSettingsRequest) -> RuntimeAiSettingsResponse:
    configure_ai_runtime(
        provider=payload.provider,
        model=payload.model,
        gemini_api_key=payload.gemini_api_key,
    )
    current = get_ai_runtime_settings()
    return RuntimeAiSettingsResponse(**current)
