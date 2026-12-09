from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    gemini_api_key: str = ""
    llm_provider: str = "gemini"
    # Modèle Flash stable, rapide et adapté à la génération de JSON pédagogique.
    llm_model: str = "gemini-3.8-flash"
    # Accepte la variable plurielle du .env et conserve la compatibilité historique.
    llm_fallback_models: str = "gemini-3.5-flash-lite"
    llm_fallback_model: str = ""

    azure_speech_key: str = ""
    azure_speech_region: str = "westeurope"
    whisper_model: str = "base.en"

    # Durée maximale pendant laquelle un job est considéré actif avant d'être relancé.
    lesson_job_stale_seconds: int = 900
    lesson_content_version: int = 3

    disable_auth: bool = False


settings = Settings()
