from fastapi import APIRouter

from app.core.settings import settings

router = APIRouter(tags=["health"])


@router.get("/health")
def health() -> dict[str, str | bool]:
    return {
        "status": "ok",
        "service": "maya_ai_service",
        "provider": settings.provider,
        "gemini_configured": bool(settings.gemini_api_key),
    }
