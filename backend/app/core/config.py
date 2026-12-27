from functools import lru_cache

from pydantic import SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    database_url: str = "postgresql+asyncpg://live_connect:local-only@localhost:5432/live_connect"
    jwt_secret_key: SecretStr
    jwt_access_token_expire_minutes: int = 60
    livekit_url: str = "http://localhost:7880"
    livekit_api_key: str = "devkey"
    livekit_api_secret: SecretStr = SecretStr(
        "live-connect-local-dev-secret-change-before-deploy"
    )
    livekit_token_expire_minutes: int = 60

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")


@lru_cache
def get_settings() -> Settings:
    return Settings()
