"""Typed application settings. Everything environment-specific comes from backend/.env."""
import logging
import secrets
from functools import lru_cache
from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

log = logging.getLogger("oems")
ENV_FILE = Path(__file__).resolve().parents[2] / ".env"     # backend/.env, whatever the working directory


class Settings(BaseSettings):
    app_env: str = "dev"                 # dev | prod  (prod hides demo accounts and API docs)
    db_server: str                       # required, e.g. localhost\SQLEXPRESS
    db_name: str = "OEMS_DB"
    db_driver: str = "ODBC Driver 18 for SQL Server"
    db_user: str = ""                    # empty = Windows authentication
    db_password: str = ""
    jwt_secret: str = ""
    jwt_expire_minutes: int = 120
    finalize_interval_seconds: int = 30
    login_max_failures: int = 5
    login_window_seconds: int = 300
    register_max_per_hour: int = 20
    demo_password: str = ""              # shown on the sign-in page in dev only

    model_config = SettingsConfigDict(env_file=ENV_FILE, extra="ignore")

    @property
    def is_dev(self) -> bool:
        return self.app_env.lower() == "dev"


@lru_cache
def get_settings() -> Settings:
    s = Settings()
    if len(s.jwt_secret) < 32:
        s.jwt_secret = secrets.token_urlsafe(48)
        log.warning("JWT_SECRET missing or too short: using a random one (sessions end on restart).")
    return s


