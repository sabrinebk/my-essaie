from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    anthropic_api_key: str = ""
    llm_model: str = "claude-sonnet-5-5"
    azure_speech_key: str = ""
    azure_speech_region: str = "westeurope"
    whisper_model: str = "base.en"
    disable_auth: bool = False


settings = Settings()
