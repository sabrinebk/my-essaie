from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    gemini_api_key: str = ""
    groq_api_key: str = ""
    llm_provider: str = "gemini"
    # Gemini Flash: rapide et adapté à la génération de contenus pédagogiques.
    llm_model: str = "gemini-3.8-flash"
    llm_fallback_models: str = "gemini-3.1-flash-lite"
    llm_fallback_model: str = ""

    # Groq est un fournisseur alternatif compatible avec l'API Chat Completions.
    groq_model: str = "openai/gpt-oss-20b"

    # Pydantic lit .env, mais Firebase Admin ne lit pas automatiquement les valeurs
    # de BaseSettings : le chemin est donc passé explicitement à l'initialisation.
    google_application_credentials: str = ""

    azure_speech_key: str = ""
    azure_speech_region: str = "westeurope"
    whisper_model: str = "base.en"

    lesson_job_stale_seconds: int = 900
    lesson_content_version: int = 4

    disable_auth: bool = False


settings = Settings()
