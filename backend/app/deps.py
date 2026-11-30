import uuid

from fastapi import Depends, Header, HTTPException, status
from fastapi.security import OAuth2PasswordBearer
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import decode_token
from app.db.base import get_db
from app.db.models.user import User

oauth2_scheme = OAuth2PasswordBearer(tokenUrl="/api/v1/auth/login")


async def get_current_user(
    token: str = Depends(oauth2_scheme),
    db: AsyncSession = Depends(get_db),
) -> User:
    credentials_exc = HTTPException(
        status_code=status.HTTP_401_UNAUTHORIZED,
        detail="Geçersiz veya süresi dolmuş kimlik bilgisi",
        headers={"WWW-Authenticate": "Bearer"},
    )
    try:
        payload = decode_token(token)
        if payload.get("type") != "access":
            raise credentials_exc
        sub = payload.get("sub")
        if not sub:
            raise credentials_exc
        user_id = uuid.UUID(sub)
    except (ValueError, KeyError) as e:
        raise credentials_exc from e

    result = await db.execute(select(User).where(User.id == user_id))
    user = result.scalar_one_or_none()
    if not user or not user.is_active:
        raise credentials_exc
    return user


async def get_subject(
    x_subject_id: str | None = Header(default=None, alias="X-Subject-Id"),
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> User:
    """Verinin ait olduğu kişi.

    Başlık yoksa oturum sahibi. Ebeveyn hesabı bir çocuk profili adına işlem yapıyorsa
    `X-Subject-Id: <çocuğun user_id'si>` gönderir; ilişki doğrulanmazsa 404.
    """
    if not x_subject_id or x_subject_id == str(current_user.id):
        return current_user
    try:
        sid = uuid.UUID(x_subject_id)
    except ValueError as e:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Geçersiz profil kimliği") from e
    child = await db.scalar(
        select(User).where(User.id == sid, User.parent_id == current_user.id)
    )
    if not child or not child.is_active:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Profil bulunamadı")
    return child
