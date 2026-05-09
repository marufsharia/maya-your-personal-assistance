# Maya Voice Service - Python FastAPI Backend
#
# Provides voice-to-text conversion and language detection using Whisper AI
# Supports command recognition and multi-language support

import os
from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware
import logging

from app.api import health, voice_api

# Configure logging
logging.basicConfig(
    level=logging.INFO,
    format='%(asctime)s - %(name)s - %(levelname)s - %(message)s'
)
logger = logging.getLogger(__name__)

# Create FastAPI app
app = FastAPI(
    title="Maya Voice Service",
    description="AI-powered voice-to-text service with language detection",
    version="1.0.0",
)

# CORS middleware configuration
origins = [
    "http://localhost",
    "http://localhost:8000",
    "http://localhost:5900",  # Default Flutter dev port
    "http://127.0.0.1",
    "http://127.0.0.1:8000",
    "http://127.0.0.1:5900",
]

app.add_middleware(
    CORSMiddleware,
    allow_origins=origins,
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# Include routers
app.include_router(health.router, tags=["Health"])
app.include_router(voice_api.router, prefix="/api/v1", tags=["Voice"])

@app.on_event("startup")
async def startup_event():
    """Initialize services on startup"""
    logger.info("Starting Maya Voice Service...")
    logger.info("Loading Whisper model (this may take a moment on first run)...")
    # Model loading will happen lazily on first request

@app.on_event("shutdown")
async def shutdown_event():
    """Cleanup on shutdown"""
    logger.info("Shutting down Maya Voice Service...")

@app.get("/")
async def root():
    """Root endpoint"""
    return {
        "service": "Maya Voice Service",
        "version": "1.0.0",
        "status": "running",
        "docs": "/docs",
    }

if __name__ == "__main__":
    import uvicorn
    
    # Development settings
    port = int(os.getenv("SERVICE_PORT", 8000))
    host = os.getenv("SERVICE_HOST", "127.0.0.1")
    
    logger.info(f"Starting server on {host}:{port}")
    
    uvicorn.run(
        app,
        host=host,
        port=port,
        reload=os.getenv("ENVIRONMENT", "production") == "development",
    )
