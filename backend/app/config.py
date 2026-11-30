from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", env_file_encoding="utf-8", extra="ignore")

    app_name: str = "AiTakip"
    app_env: str = "development"

    database_url: str
    redis_url: str = "redis://localhost:6379/0"

    jwt_secret_key: str
    jwt_algorithm: str = "HS256"
    access_token_expire_minutes: int = 15
    refresh_token_expire_days: int = 30

    fcm_server_key: str = ""
    upload_dir: str = "uploads"   # üretimde /app/uploads (docker birimi)
    resend_api_key: str = ""
    resend_from_email: str = "noreply@turkpediatri.com"
    iqair_api_key: str = ""
    openmeteo_base_url: str = "https://api.open-meteo.com"

    allowed_origins: str = "http://localhost:3000"

    sentry_dsn: str = ""

    @property
    def cors_origins(self) -> list[str]:
        return [o.strip() for o in self.allowed_origins.split(",") if o.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()  # type: ignore[call-arg]


settings = get_settings()
