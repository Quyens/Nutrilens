from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    app_env: str = "development"
    api_port: int = 8000
    openrouter_api_key: str = ""
    openrouter_model: str = "openrouter/free"
    gemini_api_key: str = ""
    gemini_model: str = "gemini-2.0-flash"
    supabase_url: str = ""
    supabase_anon_key: str = ""
    supabase_service_role_key: str = ""
    supabase_jwt_secret: str = ""
    rate_limit_per_minute: int = 60


settings = Settings()
