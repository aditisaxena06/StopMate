from __future__ import annotations

from sqlalchemy import select

from app.database import normalize_database_url
from app.models import User
from tests.conftest import register_and_get_headers


def test_normalize_postgres_urls():
    assert (
        normalize_database_url("postgres://u:p@db.example:5432/stopmate")
        == "postgresql+psycopg://u:p@db.example:5432/stopmate"
    )
    assert (
        normalize_database_url("postgresql://u:p@db.example:5432/stopmate")
        == "postgresql+psycopg://u:p@db.example:5432/stopmate"
    )
    assert normalize_database_url("sqlite:///./stopmate.db") == "sqlite:///./stopmate.db"


def test_password_never_stored_in_plaintext(client, db_session):
    register_and_get_headers(client, email="sec@example.com", password="MySecretPass9")
    user = db_session.scalar(select(User).where(User.email == "sec@example.com"))
    assert user is not None
    assert user.password_hash != "MySecretPass9"
    assert user.password_hash.startswith("$argon2")


def test_security_headers_and_rate_limiting(client):
    health = client.get("/health")
    assert health.status_code == 200
    assert health.headers["x-content-type-options"] == "nosniff"
    assert health.headers["x-frame-options"] == "DENY"

    # Trigger rate limit on login (>20 requests/min)
    statuses = []
    for _ in range(22):
        r = client.post(
            "/auth/login",
            json={"email": "missing@example.com", "password": "Password1"},
        )
        statuses.append(r.status_code)
    assert 429 in statuses
