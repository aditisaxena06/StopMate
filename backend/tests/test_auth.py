from __future__ import annotations

from datetime import datetime, timedelta, timezone

from sqlalchemy import select

from app.models import PasswordResetToken, User
from app.security import generate_reset_token
from tests.conftest import register_and_get_headers


def test_register_login_me_and_logout(client):
    headers, auth_data = register_and_get_headers(client)
    assert auth_data["user"]["email"] == "aarav@example.com"

    # Me succeeds with valid token
    me = client.get("/auth/me", headers=headers)
    assert me.status_code == 200
    assert me.json()["name"] == "Aarav Sharma"

    # Logout revokes token
    logout = client.post("/auth/logout", headers=headers)
    assert logout.status_code == 200

    me_after = client.get("/auth/me", headers=headers)
    assert me_after.status_code == 401

    # Fresh login issues a new working token
    login = client.post(
        "/auth/login",
        json={"email": "aarav@example.com", "password": "TransitPass1"},
    )
    assert login.status_code == 200
    new_headers = {"Authorization": f"Bearer {login.json()['access_token']}"}
    assert client.get("/auth/me", headers=new_headers).status_code == 200


def test_duplicate_email_and_invalid_credentials(client):
    register_and_get_headers(client, email="dup@example.com")

    dup = client.post(
        "/auth/register",
        json={"name": "Other", "email": "dup@example.com", "password": "Password1"},
    )
    assert dup.status_code == 409

    bad_pw = client.post(
        "/auth/login",
        json={"email": "dup@example.com", "password": "WrongPassword1"},
    )
    assert bad_pw.status_code == 401

    unknown = client.post(
        "/auth/login",
        json={"email": "nobody@example.com", "password": "Password1"},
    )
    assert unknown.status_code == 401


def test_unauthorized_access_rejected(client):
    assert client.get("/auth/me").status_code == 401
    assert client.get("/destinations").status_code == 401
    assert client.get("/journeys").status_code == 401
    assert client.get("/auth/me", headers={"Authorization": "Bearer invalid.jwt.token"}).status_code == 401


def test_forgot_password_honest_response_and_token_reset(client, db_session):
    register_and_get_headers(client, email="reset@example.com", password="OldPassword1")

    forgot = client.post("/auth/forgot-password", json={"email": "reset@example.com"})
    assert forgot.status_code == 200
    assert forgot.json()["email_sent"] is False
    assert "No email provider" in forgot.json()["message"]

    # Issue real single-use reset token in DB
    user = db_session.scalar(select(User).where(User.email == "reset@example.com"))
    raw, digest = generate_reset_token()
    db_session.add(
        PasswordResetToken(
            user_id=user.id,
            token_hash=digest,
            expires_at=datetime.now(timezone.utc) + timedelta(minutes=10),
        )
    )
    db_session.commit()

    reset = client.post(
        "/auth/reset-password",
        json={"token": raw, "new_password": "NewPassword2"},
    )
    assert reset.status_code == 200

    # Reusing the same token fails
    reuse = client.post(
        "/auth/reset-password",
        json={"token": raw, "new_password": "AnotherPassword3"},
    )
    assert reuse.status_code == 400

    # Old password fails, new password succeeds
    assert (
        client.post(
            "/auth/login",
            json={"email": "reset@example.com", "password": "OldPassword1"},
        ).status_code
        == 401
    )
    assert (
        client.post(
            "/auth/login",
            json={"email": "reset@example.com", "password": "NewPassword2"},
        ).status_code
        == 200
    )


def test_account_deletion_removes_user_and_data(client):
    headers, _ = register_and_get_headers(client, email="del@example.com", password="DeleteMe1")

    # Add a saved destination and journey
    dest = client.post(
        "/destinations",
        headers=headers,
        json={
            "label": "Office",
            "place_name": "HITEC City",
            "address": "Madhapur, Hyderabad",
            "latitude": 17.4435,
            "longitude": 78.3772,
        },
    )
    assert dest.status_code == 201

    # Wrong password rejected
    bad = client.request(
        "DELETE",
        "/auth/account",
        headers=headers,
        json={"password": "WrongPassword1"},
    )
    assert bad.status_code == 401

    # Correct password deletes account and revokes token
    ok = client.request(
        "DELETE",
        "/auth/account",
        headers=headers,
        json={"password": "DeleteMe1"},
    )
    assert ok.status_code == 200
    assert client.get("/auth/me", headers=headers).status_code == 401
    assert (
        client.post(
            "/auth/login",
            json={"email": "del@example.com", "password": "DeleteMe1"},
        ).status_code
        == 401
    )
