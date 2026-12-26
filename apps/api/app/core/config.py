from functools import lru_cache
from typing import Literal

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(
        env_file=".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    app_name: str = "Roamly API"
    app_env: Literal["dev", "staging", "prod"] = "dev"
    app_debug: bool = True
    api_v1_prefix: str = "/v1"
    cors_origins: list[str] = ["*"]

    # Database & Cache
    database_url: str = "postgresql+asyncpg://roamly:roamly_dev_password@localhost:5432/roamly"
    redis_url: str = "redis://localhost:6379/0"

    # Security
    jwt_secret_key: str = "change-me-in-production-min-32-chars-secret"
    jwt_algorithm: str = "HS256"
    jwt_access_token_expire_minutes: int = 15
    jwt_refresh_token_expire_days: int = 30

    # AI Providers
    gemini_api_key: str = ""
    gemini_primary_model: str = "gemini-2.5-flash"
    gemini_pro_model: str = "gemini-2.5-pro"
    openai_api_key: str = ""
    openai_fallback_model: str = "gpt-4o-mini"

    # Geo & Offline Maps (R2)
    foursquare_api_key: str = ""
    pmtiles_cdn_base_url: str = "http://localhost:9000/roamly-maps"

    # RevenueCat
    revenuecat_api_key: str = ""
    revenuecat_webhook_secret: str = "change-me-revenuecat-webhook-secret"

    # Email OTP (Resend / SMTP)
    resend_api_key: str = ""
    email_from_address: str = "Roamly <noreply@roamly.app>"

    # Observability
    sentry_dsn: str = ""


@lru_cache
def get_settings() -> Settings:
    return Settings()
