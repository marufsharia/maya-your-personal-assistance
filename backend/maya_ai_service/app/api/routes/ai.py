from fastapi import APIRouter

from app.schemas.ai import (
    AiTextResponse,
    RewriteRequest,
    SpeechToTextRequest,
    SpeechToTextResponse,
    SummarizeRequest,
    TranslateRequest,
)
from app.services.providers.factory import get_ai_provider

router = APIRouter(tags=["ai"])
_provider = get_ai_provider()


@router.post("/rewrite", response_model=AiTextResponse)
def rewrite(payload: RewriteRequest) -> AiTextResponse:
    return AiTextResponse(result=_provider.rewrite(payload.text, payload.tone))


@router.post("/summarize", response_model=AiTextResponse)
def summarize(payload: SummarizeRequest) -> AiTextResponse:
    return AiTextResponse(result=_provider.summarize(payload.text))


@router.post("/translate", response_model=AiTextResponse)
def translate(payload: TranslateRequest) -> AiTextResponse:
    return AiTextResponse(
        result=_provider.translate(
            payload.text,
            source_language=payload.source_language,
            target_language=payload.target_language,
        )
    )


@router.post("/speech-to-text", response_model=SpeechToTextResponse)
def speech_to_text(payload: SpeechToTextRequest) -> SpeechToTextResponse:
    return SpeechToTextResponse(
        text=_provider.speech_to_text(payload.language),
        language=payload.language,
    )
