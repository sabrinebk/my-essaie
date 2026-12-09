from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    gemini_api_key: str = ""
    llm_provider: str = "gemini"
    llm_model: str = "gemini-3.5-flash"
    llm_fallback_model: str = "gemini-3.5-flash-lite"

    azure_speech_key: str = ""
    azure_speech_region: str = "westeurope"
    whisper_model: str = "base.en"

    disable_auth: bool = False


settings = Settings()