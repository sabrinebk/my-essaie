from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict


BACKEND_DIR = Path(__file__).resolve().parents[1]


class Settings(BaseSettings):
    # Resolve .env from backend/, regardless of the terminal's current directory.
    model_config = SettingsConfigDict(
        env_file=BACKEND_DIR / ".env",
        extra="ignore",
    )

    gemini_api_key: str = ""
    groq_api_key: str = ""
    llm_provider: str = "gemini"
    # Fast Gemini Flash model; can be switched to Groq in backend/.env.
    llm_model: str = "gemini-3.8-flash"
    llm_fallback_models: str = "gemini-3.5-flash-lite"
    llm_fallback_model: str = ""

    # Groq is an optional OpenAI-compatible provider.
    groq_model: str = "openai/gpt-oss-20b"

    # Firebase Admin service-account path; relative paths resolve from backend/.
    google_application_credentials: str = ""

    azure_speech_key: str = ""
    azure_speech_region: str = "westeurope"
    whisper_model: str = "base.en"

    lesson_job_stale_seconds: int = 900
    lesson_content_version: int = 4

    disable_auth: bool = False


settings = Settings()
