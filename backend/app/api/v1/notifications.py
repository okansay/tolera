from fastapi import APIRouter, Depends, status
from sqlalchemy import and_, select
from sqlalchemy.dialects.postgresql import insert
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.base import get_db
from app.db.models.push_token import PushToken
from app.db.models.user import User
from app.deps import get_current_user
from app.schemas.notifications import PushTokenDelete, PushTokenRegister

router = APIRouter()


@router.post("/token", status_code=status.HTTP_204_NO_CONTENT)
async def register_token(
    payload: PushTokenRegister,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    stmt = (
        insert(PushToken)
        .values(user_id=current_user.id, token=payload.token, platform=payload.platform)
        .on_conflict_do_nothing(constraint="uq_push_user_token")
    )
    await db.execute(stmt)


@router.delete("/token", status_code=status.HTTP_204_NO_CONTENT)
async def delete_token(
    payload: PushTokenDelete,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    result = await db.execute(
        select(PushToken).where(
            and_(PushToken.user_id == current_user.id, PushToken.token == payload.token)
        )
    )
    token = result.scalar_one_or_none()
    if token:
        await db.delete(token)
