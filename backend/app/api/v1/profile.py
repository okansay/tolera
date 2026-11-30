from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.base import get_db
from app.db.models.profile import Profile
from app.db.models.user import User
from app.deps import get_current_user
from app.schemas.profile import ProfileOut, ProfileUpdate

router = APIRouter()


@router.get("/", response_model=ProfileOut)
async def get_profile(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Profile:
    result = await db.execute(select(Profile).where(Profile.user_id == current_user.id))
    profile = result.scalar_one_or_none()
    if not profile:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Profil bulunamadı")
    return profile


@router.put("/", response_model=ProfileOut)
async def update_profile(
    payload: ProfileUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Profile:
    result = await db.execute(select(Profile).where(Profile.user_id == current_user.id))
    profile = result.scalar_one_or_none()
    if not profile:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Profil bulunamadı")

    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(profile, field, value)

    await db.flush()
    return profile


@router.post("/disclaimer", response_model=ProfileOut)
async def accept_disclaimer(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Profile:
    """Kayıttan önce oluşturulmuş hesaplar için tıbbi bilgilendirme onayı (bir kez)."""
    profile = (
        await db.execute(select(Profile).where(Profile.user_id == current_user.id))
    ).scalar_one_or_none()
    if not profile:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Profil bulunamadı")
    if profile.disclaimer_accepted_at is None:
        profile.disclaimer_accepted_at = datetime.now(timezone.utc)
        await db.flush()
    return profile


class ConsentRequest(BaseModel):
    """Uygulamada iki metin de sonuna kadar okunup onaylandığında gönderilir."""

    kvkk: bool
    disclaimer: bool
    version: str = Field(min_length=1, max_length=20)


@router.post("/consent", response_model=ProfileOut)
async def accept_consent(
    payload: ConsentRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Profile:
    """KVKK açık rızası + tıbbi bilgilendirme onayı (eski hesaplar ve metin
    güncellendiğinde). Onay zamanı ve metin sürümü saklanır."""
    if not (payload.kvkk and payload.disclaimer):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Her iki metin de onaylanmalı")
    profile = (
        await db.execute(select(Profile).where(Profile.user_id == current_user.id))
    ).scalar_one_or_none()
    if not profile:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Profil bulunamadı")
    now = datetime.now(timezone.utc)
    profile.kvkk_accepted_at = now
    profile.disclaimer_accepted_at = now
    profile.consent_version = payload.version
    await db.flush()
    return profile
