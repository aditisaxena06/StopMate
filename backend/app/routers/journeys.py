from __future__ import annotations

from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import delete, select
from sqlalchemy.orm import Session

from ..database import get_db
from ..dependencies import get_current_user
from ..models import Journey, User
from ..schemas import ActiveJourneyWrapper, JourneyCreate, JourneyResponse, JourneyUpdate

router = APIRouter(prefix="/journeys", tags=["journeys"])


@router.get("/active", response_model=ActiveJourneyWrapper)
def get_active_journey(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> ActiveJourneyWrapper:
    row = db.scalar(
        select(Journey)
        .where(
            Journey.user_id == current_user.id,
            Journey.status.in_(["active", "paused"]),
        )
        .order_by(Journey.started_at.desc())
    )
    return ActiveJourneyWrapper(
        journey=JourneyResponse.model_validate(row) if row is not None else None
    )


@router.get("", response_model=list[JourneyResponse])
def list_journeys(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[JourneyResponse]:
    rows = db.scalars(
        select(Journey)
        .where(Journey.user_id == current_user.id)
        .order_by(Journey.started_at.desc())
        .limit(100)
    ).all()
    return [JourneyResponse.model_validate(r) for r in rows]


@router.post("", response_model=JourneyResponse, status_code=status.HTTP_201_CREATED)
def start_journey(
    payload: JourneyCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> JourneyResponse:
    existing_ongoing = db.scalar(
        select(Journey).where(
            Journey.user_id == current_user.id,
            Journey.status.in_(["active", "paused"]),
        )
    )
    if existing_ongoing is not None:
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="An active journey already exists. End it before starting a new one.",
        )

    row = Journey(
        user_id=current_user.id,
        origin_name=payload.origin_name.strip(),
        origin_lat=payload.origin_lat,
        origin_lon=payload.origin_lon,
        destination_name=payload.destination_name.strip(),
        destination_address=payload.destination_address.strip(),
        destination_lat=payload.destination_lat,
        destination_lon=payload.destination_lon,
        status="active",
        initial_distance_meters=payload.initial_distance_meters,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return JourneyResponse.model_validate(row)


@router.patch("/{journey_id}", response_model=JourneyResponse)
def update_journey(
    journey_id: int,
    payload: JourneyUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> JourneyResponse:
    row = db.scalar(
        select(Journey).where(
            Journey.id == journey_id,
            Journey.user_id == current_user.id,
        )
    )
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Journey not found.",
        )

    if payload.status is not None:
        row.status = payload.status
        if payload.status in ("completed", "cancelled") and row.ended_at is None:
            row.ended_at = datetime.now(timezone.utc)
    if payload.alert_10_sent is not None:
        row.alert_10_sent = row.alert_10_sent or payload.alert_10_sent
    if payload.alert_5_sent is not None:
        row.alert_5_sent = row.alert_5_sent or payload.alert_5_sent
    if payload.alert_2_sent is not None:
        row.alert_2_sent = row.alert_2_sent or payload.alert_2_sent
    if payload.arrival_sent is not None:
        row.arrival_sent = row.arrival_sent or payload.arrival_sent

    db.commit()
    db.refresh(row)
    return JourneyResponse.model_validate(row)


@router.delete("/{journey_id}")
def delete_journey(
    journey_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict[str, str]:
    row = db.scalar(
        select(Journey).where(
            Journey.id == journey_id,
            Journey.user_id == current_user.id,
        )
    )
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Journey not found.",
        )
    if row.status in ("active", "paused"):
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="End an active journey before deleting it.",
        )

    db.delete(row)
    db.commit()
    return {"message": "Journey removed."}


@router.delete("")
def clear_journey_history(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict[str, str]:
    db.execute(
        delete(Journey).where(
            Journey.user_id == current_user.id,
            Journey.status.in_(["completed", "cancelled"]),
        )
    )
    db.commit()
    return {"message": "Journey history cleared."}
