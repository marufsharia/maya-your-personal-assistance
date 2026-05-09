# Health check endpoints

from fastapi import APIRouter
import logging

logger = logging.getLogger(__name__)

router = APIRouter()

@router.get("/health")
async def health_check():
    """
    Health check endpoint
    
    Returns:
        dict: Service status and model information
    """
    return {
        "status": "healthy",
        "service": "maya_voice_service",
        "version": "1.0.0",
    }

@router.get("/ready")
async def readiness_check():
    """
    Readiness check - confirms service is ready to handle requests
    
    Returns:
        dict: Readiness status
    """
    try:
        # TODO: Check if Whisper model is loaded
        return {
            "ready": True,
            "service": "maya_voice_service",
        }
    except Exception as e:
        logger.error(f"Readiness check failed: {e}")
        return {
            "ready": False,
            "error": str(e),
        }
