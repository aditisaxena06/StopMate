"""Local CLI tool for generating a single-use password reset token in dev mode."""
from __future__ import annotations

import sys
from datetime import datetime, timedelta, timezone
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from sqlalchemy import select

from app.config import settings
from app.database import SessionLocal, init_db
from app.models import PasswordResetToken, User
from app.security import generate_reset_token


def main() -> int:
    if len(sys.argv) != 2:
        print("Usage: python scripts/issue_reset_token.py <user-email>")
        return 1

    email = sys.argv[1].strip().lower()
    init_db()
    with SessionLocal() as db:
        user = db.scalar(select(User).where(User.email == email))
        if user is None:
            print(f"No user found for email: {email}")
            return 1

        raw_token, digest = generate_reset_token()
        expires_at = datetime.now(timezone.utc) + timedelta(
            minutes=settings.reset_token_expire_minutes
        )
        db.add(
            PasswordResetToken(
                user_id=user.id,
                token_hash=digest,
                expires_at=expires_at,
            )
        )
        db.commit()
        print(f"Single-use reset token (valid {settings.reset_token_expire_minutes} min):")
        print(raw_token)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
