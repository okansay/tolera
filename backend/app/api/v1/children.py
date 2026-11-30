"""Parent proxy — manage child profiles."""
import secrets
import uuid

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import and_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import hash_password
from app.db.base import get_db
from app.db.models.profile import Profile
from app.db.models.user import User
from app.deps import get_current_user
from app.schemas.parent import ChildCreate, ChildOut

router = APIRouter()


def _ensure_parent(user: User) -> None:
    if user.role != "parent":
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Sadece ebeveyn hesapları çocuk profili yönetebilir")


@router.get("/", response_model=list[ChildOut])
async def list_children(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[Profile]:
    """Lists this parent's child profiles. For non-parent accounts, returns
    an empty list (instead of 403) so the dashboard's profile picker can
    silently no-op rather than spamming the console."""
    if current_user.role != "parent":
        return []
    result = await db.execute(
        select(Profile)
        .join(User, User.id == Profile.user_id)
        .where(User.parent_id == current_user.id)
    )
    return list(result.scalars().all())


@router.post("/", response_model=ChildOut, status_code=status.HTTP_201_CREATED)
async def create_child(
    payload: ChildCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> Profile:
    _ensure_parent(current_user)
    # Synthetic user record for the child — never logs in directly.
    fake_email = f"child+{uuid.uuid4().hex[:12]}@tolera.local"
    child = User(
        email=fake_email,
        password_hash=hash_password(secrets.token_urlsafe(24)),
        role="child_proxy",
        parent_id=current_user.id,
    )
    db.add(child)
    await db.flush()

    profile = Profile(
        user_id=child.id,
        first_name=payload.first_name,
        last_name=payload.last_name,
        birth_date=payload.birth_date,
        gender=payload.gender,
        diagnosis_year=payload.diagnosis_year,
    )
    db.add(profile)
    await db.flush()
    return profile


@router.delete("/{child_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_child(
    child_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    _ensure_parent(current_user)
    result = await db.execute(
        select(User).where(and_(User.id == child_id, User.parent_id == current_user.id))
    )
    child = result.scalar_one_or_none()
    if not child:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Çocuk profili bulunamadı")
    from app.services.uploads import purge_user_uploads
    purge_user_uploads(child.id)
    await db.delete(child)
