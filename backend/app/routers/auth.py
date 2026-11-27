from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..config import settings
from ..database import get_db
from ..dependencies import TokenContext, get_current_user, get_token_context
from ..models import PasswordResetToken, RevokedToken, User
from ..rate_limit import SlidingWindowRateLimiter
from ..schemas import (
    AuthResponse,
    DeleteAccountRequest,
    ForgotPasswordRequest,
    LoginRequest,
    RegisterRequest,
    ResetPasswordRequest,
    UpdateProfileRequest,
    UserResponse,
)
from ..security import (
    create_access_token,
    dummy_verify,
    hash_password,
    hash_reset_token,
    verify_password,
)

router = APIRouter(prefix="/auth", tags=["authentication"])

auth_rate_limiter = SlidingWindowRateLimiter(
    max_requests=min(20, settings.rate_limit_per_minute),
    window_seconds=60,
    bucket="auth",
)


@router.post("/register", response_model=AuthResponse, status_code=status.HTTP_201_CREATED)
def register(
    payload: RegisterRequest,
    db: Session = Depends(get_db),
    _: None = Depends(auth_rate_limiter),
) -> AuthResponse:
    normalized_email = payload.email.lower().strip()
    existing = db.scalar(select(User).where(User.email == normalized_email))
    if existing is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An account with this email already exists.",
        )

    user = User(
        name=payload.name,
        email=normalized_email,
        password_hash=hash_password(payload.password),
    )
    db.add(user)
    db.commit()
    db.refresh(user)

    token, _, _ = create_access_token(user.id)
    return AuthResponse(access_token=token, user=UserResponse.model_validate(user))


@router.post("/login", response_model=AuthResponse)
def login(
    payload: LoginRequest,
    db: Session = Depends(get_db),
    _: None = Depends(auth_rate_limiter),
) -> AuthResponse:
    normalized_email = payload.email.lower().strip()
    user = db.scalar(select(User).where(User.email == normalized_email))
    if user is None:
        dummy_verify(payload.password)
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password.",
        )

    if not verify_password(payload.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Invalid email or password.",
        )

    token, _, _ = create_access_token(user.id)
    return AuthResponse(access_token=token, user=UserResponse.model_validate(user))


@router.post("/logout")
def logout(
    ctx: TokenContext = Depends(get_token_context),
    db: Session = Depends(get_db),
) -> dict[str, str]:
    if db.get(RevokedToken, ctx.jti) is None:
        db.add(RevokedToken(jti=ctx.jti, expires_at=ctx.expires_at))
        db.commit()
    return {"message": "Signed out successfully."}


@router.post("/forgot-password")
def forgot_password(
    payload: ForgotPasswordRequest,
    _: None = Depends(auth_rate_limiter),
) -> dict[str, str | bool]:
    # Never pretend an email was sent when no email transport is configured.
    _ = payload.email
    return {
        "email_sent": False,
        "message": (
            "No email provider is configured on this local ₹0 server, so automated "
            "password-reset emails are unavailable. If your administrator generated a "
            "local reset token via backend/scripts/issue_reset_token.py, enter it below."
        ),
    }


@router.post("/reset-password")
def reset_password(
    payload: ResetPasswordRequest,
    db: Session = Depends(get_db),
    _: None = Depends(auth_rate_limiter),
) -> dict[str, str]:
    digest = hash_reset_token(payload.token.strip())
    record = db.scalar(
        select(PasswordResetToken).where(PasswordResetToken.token_hash == digest)
    )
    now = datetime.now(timezone.utc)
    if record is None or record.used:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Invalid or already used password reset token.",
        )

    expires_at = record.expires_at
    if expires_at.tzinfo is None:
        expires_at = expires_at.replace(tzinfo=timezone.utc)
    if expires_at < now:
        raise HTTPException(
            status_code=status.HTTP_400_BAD_REQUEST,
            detail="Password reset token has expired.",
        )

    user = db.get(User, record.user_id)
    if user is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Account not found.",
        )

    user.password_hash = hash_password(payload.new_password)
    record.used = True
    db.commit()
    return {"message": "Password has been reset successfully."}


@router.get("/me", response_model=UserResponse)
def get_me(current_user: User = Depends(get_current_user)) -> UserResponse:
    return UserResponse.model_validate(current_user)


@router.patch("/me", response_model=UserResponse)
def update_me(
    payload: UpdateProfileRequest,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> UserResponse:
    current_user.name = payload.name
    db.commit()
    db.refresh(current_user)
    return UserResponse.model_validate(current_user)


@router.delete("/account")
def delete_account(
    payload: DeleteAccountRequest,
    ctx: TokenContext = Depends(get_token_context),
    db: Session = Depends(get_db),
) -> dict[str, str]:
    user = ctx.user
    if not verify_password(payload.password, user.password_hash):
        raise HTTPException(
            status_code=status.HTTP_401_UNAUTHORIZED,
            detail="Incorrect password. Account deletion cancelled.",
        )

    if db.get(RevokedToken, ctx.jti) is None:
        db.add(RevokedToken(jti=ctx.jti, expires_at=ctx.expires_at))
    db.delete(user)
    db.commit()
    return {"message": "Account and associated data deleted."}
