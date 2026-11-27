from __future__ import annotations

import re
from datetime import datetime
from typing import Literal

from pydantic import BaseModel, ConfigDict, EmailStr, Field, field_validator

_LETTER_RE = re.compile(r"[A-Za-z]")
_DIGIT_RE = re.compile(r"[0-9]")


def _validate_password_strength(value: str) -> str:
    if len(value) < 8:
        raise ValueError("Password must be at least 8 characters long.")
    if len(value) > 128:
        raise ValueError("Password must be 128 characters or fewer.")
    if not _LETTER_RE.search(value) or not _DIGIT_RE.search(value):
        raise ValueError("Password must include at least one letter and one number.")
    return value


class RegisterRequest(BaseModel):
    name: str = Field(min_length=2, max_length=80)
    email: EmailStr
    password: str

    @field_validator("name")
    @classmethod
    def clean_name(cls, v: str) -> str:
        cleaned = v.strip()
        if len(cleaned) < 2:
            raise ValueError("Name must be at least 2 characters.")
        return cleaned

    @field_validator("password")
    @classmethod
    def check_password(cls, v: str) -> str:
        return _validate_password_strength(v)


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(min_length=1, max_length=128)


class ForgotPasswordRequest(BaseModel):
    email: EmailStr


class ResetPasswordRequest(BaseModel):
    token: str = Field(min_length=16, max_length=256)
    new_password: str

    @field_validator("new_password")
    @classmethod
    def check_password(cls, v: str) -> str:
        return _validate_password_strength(v)


class UpdateProfileRequest(BaseModel):
    name: str = Field(min_length=2, max_length=80)

    @field_validator("name")
    @classmethod
    def clean_name(cls, v: str) -> str:
        cleaned = v.strip()
        if len(cleaned) < 2:
            raise ValueError("Name must be at least 2 characters.")
        return cleaned


class DeleteAccountRequest(BaseModel):
    password: str = Field(min_length=1, max_length=128)


class UserResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    name: str
    email: EmailStr
    created_at: datetime


class AuthResponse(BaseModel):
    access_token: str
    token_type: str = "bearer"
    user: UserResponse


class SavedDestinationCreate(BaseModel):
    label: str = Field(min_length=1, max_length=80)
    place_name: str = Field(min_length=1, max_length=160)
    address: str = Field(default="", max_length=300)
    latitude: float = Field(ge=-90.0, le=90.0)
    longitude: float = Field(ge=-180.0, le=180.0)

    @field_validator("label", "place_name", "address")
    @classmethod
    def strip_text(cls, v: str) -> str:
        return v.strip()


class SavedDestinationUpdate(BaseModel):
    label: str = Field(min_length=1, max_length=80)

    @field_validator("label")
    @classmethod
    def strip_label(cls, v: str) -> str:
        cleaned = v.strip()
        if not cleaned:
            raise ValueError("Label cannot be empty.")
        return cleaned


class SavedDestinationResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    label: str
    place_name: str
    address: str
    latitude: float
    longitude: float
    created_at: datetime


class JourneyCreate(BaseModel):
    origin_name: str = Field(min_length=1, max_length=160)
    origin_lat: float = Field(ge=-90.0, le=90.0)
    origin_lon: float = Field(ge=-180.0, le=180.0)
    destination_name: str = Field(min_length=1, max_length=160)
    destination_address: str = Field(default="", max_length=300)
    destination_lat: float = Field(ge=-90.0, le=90.0)
    destination_lon: float = Field(ge=-180.0, le=180.0)
    initial_distance_meters: float | None = Field(default=None, ge=0.0)


class JourneyUpdate(BaseModel):
    status: Literal["active", "paused", "completed", "cancelled"] | None = None
    alert_10_sent: bool | None = None
    alert_5_sent: bool | None = None
    alert_2_sent: bool | None = None
    arrival_sent: bool | None = None


class JourneyResponse(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    origin_name: str
    origin_lat: float
    origin_lon: float
    destination_name: str
    destination_address: str
    destination_lat: float
    destination_lon: float
    status: str
    started_at: datetime
    ended_at: datetime | None
    initial_distance_meters: float | None
    alert_10_sent: bool
    alert_5_sent: bool
    alert_2_sent: bool
    arrival_sent: bool


class ActiveJourneyWrapper(BaseModel):
    journey: JourneyResponse | None
