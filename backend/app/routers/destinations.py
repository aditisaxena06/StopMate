from __future__ import annotations

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import select
from sqlalchemy.orm import Session

from ..database import get_db
from ..dependencies import get_current_user
from ..models import SavedDestination, User
from ..schemas import (
    SavedDestinationCreate,
    SavedDestinationResponse,
    SavedDestinationUpdate,
)

router = APIRouter(prefix="/destinations", tags=["saved-destinations"])


@router.get("", response_model=list[SavedDestinationResponse])
def list_destinations(
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> list[SavedDestinationResponse]:
    rows = db.scalars(
        select(SavedDestination)
        .where(SavedDestination.user_id == current_user.id)
        .order_by(SavedDestination.created_at.desc())
    ).all()
    return [SavedDestinationResponse.model_validate(r) for r in rows]


@router.post("", response_model=SavedDestinationResponse, status_code=status.HTTP_201_CREATED)
def create_destination(
    payload: SavedDestinationCreate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SavedDestinationResponse:
    row = SavedDestination(
        user_id=current_user.id,
        label=payload.label,
        place_name=payload.place_name,
        address=payload.address,
        latitude=payload.latitude,
        longitude=payload.longitude,
    )
    db.add(row)
    db.commit()
    db.refresh(row)
    return SavedDestinationResponse.model_validate(row)


@router.patch("/{destination_id}", response_model=SavedDestinationResponse)
def rename_destination(
    destination_id: int,
    payload: SavedDestinationUpdate,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> SavedDestinationResponse:
    row = db.scalar(
        select(SavedDestination).where(
            SavedDestination.id == destination_id,
            SavedDestination.user_id == current_user.id,
        )
    )
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Saved destination not found.",
        )

    row.label = payload.label
    db.commit()
    db.refresh(row)
    return SavedDestinationResponse.model_validate(row)


@router.delete("/{destination_id}")
def delete_destination(
    destination_id: int,
    current_user: User = Depends(get_current_user),
    db: Session = Depends(get_db),
) -> dict[str, str]:
    row = db.scalar(
        select(SavedDestination).where(
            SavedDestination.id == destination_id,
            SavedDestination.user_id == current_user.id,
        )
    )
    if row is None:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Saved destination not found.",
        )

    db.delete(row)
    db.commit()
    return {"message": "Saved destination removed."}
