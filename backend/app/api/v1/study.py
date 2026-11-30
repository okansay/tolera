"""Hasta tarafı: araştırma takip numarası (katıl / durum / ayrıl)."""
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.base import get_db
from app.db.models.user import User
from app.deps import get_current_user
from app.services.study_enroll import current_code, enroll

router = APIRouter()


class JoinRequest(BaseModel):
    code: str = Field(min_length=3, max_length=40)


class StudyStatus(BaseModel):
    enrolled: bool
    code: str | None = None
    study_name: str | None = None
    joined_at: datetime | None = None
    withdrawn_at: datetime | None = None


def _status(sc) -> StudyStatus:
    if sc is None:
        return StudyStatus(enrolled=False)
    return StudyStatus(
        enrolled=sc.withdrawn_at is None,
        code=sc.code,
        study_name=sc.study.name,
        joined_at=sc.assigned_at,
        withdrawn_at=sc.withdrawn_at,
    )


@router.get("/me", response_model=StudyStatus)
async def my_study(user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    return _status(await current_code(db, user.id))


@router.post("/join", response_model=StudyStatus)
async def join(payload: JoinRequest, user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    return _status(await enroll(db, user.id, payload.code))


@router.post("/leave", response_model=StudyStatus)
async def leave(user: User = Depends(get_current_user), db: AsyncSession = Depends(get_db)):
    sc = await current_code(db, user.id)
    if sc is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Kayıtlı bir çalışma yok")
    if sc.withdrawn_at is None:
        sc.withdrawn_at = datetime.now(timezone.utc)
        await db.flush()
    return _status(sc)
