from pydantic import BaseModel, Field


class RewriteRequest(BaseModel):
    text: str = Field(min_length=1)
    tone: str = Field(default="improve", description="formal|casual|improve")


class SummarizeRequest(BaseModel):
    text: str = Field(min_length=1)


class TranslateRequest(BaseModel):
    text: str = Field(min_length=1)
    source_language: str = Field(default="auto")
    target_language: str = Field(default="en")


class SpeechToTextRequest(BaseModel):
    audio_base64: str | None = None
    language: str = Field(default="en")


class AiTextResponse(BaseModel):
    result: str


class SpeechToTextResponse(BaseModel):
    text: str
    language: str


class RuntimeAiSettingsRequest(BaseModel):
    provider: str | None = None
    model: str | None = None
    gemini_api_key: str | None = None


class RuntimeAiSettingsResponse(BaseModel):
    provider: str
    model: str
    has_runtime_gemini_key: bool
    has_default_gemini_key: bool
