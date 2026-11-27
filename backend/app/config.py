from __future__ import annotations

import os
import secrets
from dataclasses import dataclass, field
from pathlib import Path

from dotenv import load_dotenv

# Load backend/.env or repo root .env if present (never required in tests).
_backend_dir = Path(__file__).resolve().parent.parent
for env_candidate in (_backend_dir / ".env", _backend_dir.parent / ".env"):
    if env_candidate.exists():
        load_dotenv(env_candidate)
        break


def _default_dev_secret() -> str:
    # Ephemeral per-process secret for zero-config local dev; production requires explicit env var.
    return secrets.token_hex(32)


@dataclass(frozen=True)
class Settings:
    env: str = field(default_factory=lambda: os.getenv("STOPMATE_ENV", "development"))
    secret_key: str = field(
        default_factory=lambda: os.getenv("STOPMATE_SECRET_KEY") or _default_dev_secret()
    )
    database_url: str = field(
        default_factory=lambda: os.getenv(
            "STOPMATE_DATABASE_URL", f"sqlite:///{_backend_dir / 'stopmate.db'}"
        )
    )
    access_token_expire_minutes: int = field(
        default_factory=lambda: int(os.getenv("STOPMATE_ACCESS_TOKEN_EXPIRE_MINUTES", "10080"))
    )
    reset_token_expire_minutes: int = field(
        default_factory=lambda: int(os.getenv("STOPMATE_RESET_TOKEN_EXPIRE_MINUTES", "15"))
    )
    rate_limit_per_minute: int = field(
        default_factory=lambda: int(os.getenv("STOPMATE_RATE_LIMIT_PER_MINUTE", "60"))
    )
    cors_origins: list[str] = field(
        default_factory=lambda: [
            origin.strip()
            for origin in os.getenv(
                "STOPMATE_CORS_ORIGINS",
                "http://localhost:8000,http://127.0.0.1:8000,http://10.0.2.2:8000",
            ).split(",")
            if origin.strip()
        ]
    )

    def validate(self) -> None:
        if self.env == "production" and (
            not os.getenv("STOPMATE_SECRET_KEY") or len(self.secret_key) < 32
        ):
            raise RuntimeError(
                "STOPMATE_SECRET_KEY must be set to at least 32 characters in production."
            )


settings = Settings()
settings.validate()
