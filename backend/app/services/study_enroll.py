"""Hastanın takip numarasıyla çalışmaya katılımı."""
from __future__ import annotations

import uuid
from datetime import datetime, timezone

from fastapi import HTTPException, status
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import selectinload

from app.core.study_codes import normalize
from app.db.models.research import StudyCode

CLOSED = "Bu takip numarasının ait olduğu çalışma şu an yeni katılım almıyor. Lütfen hekiminize danışın."
INVALID = "Takip numarası bulunamadı. Numarayı hekiminizden aldığınız gibi girin (örn. NFS-012-K)."


async def find_code(db: AsyncSession, raw: str) -> StudyCode:
    code = normalize(raw)
    if code is None:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, INVALID)
    sc = await db.scalar(
        select(StudyCode).options(selectinload(StudyCode.study)).where(StudyCode.code == code)
    )
    if sc is None:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, INVALID)
    if not sc.study.is_active:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, CLOSED)
    return sc


async def current_code(db: AsyncSession, user_id: uuid.UUID) -> StudyCode | None:
    return await db.scalar(
        select(StudyCode).options(selectinload(StudyCode.study)).where(StudyCode.user_id == user_id)
    )


async def enroll(db: AsyncSession, user_id: uuid.UUID, raw: str) -> StudyCode:
    sc = await find_code(db, raw)
    if sc.user_id is not None and sc.user_id != user_id:
        raise HTTPException(
            status.HTTP_409_CONFLICT,
            "Bu takip numarası başka bir hesapla eşleşmiş. Lütfen hekiminize danışın.",
        )
    existing = await current_code(db, user_id)
    if existing is not None and existing.id != sc.id and existing.withdrawn_at is None:
        raise HTTPException(
            status.HTTP_409_CONFLICT,
            f"Hesabınız zaten {existing.code} numarasıyla bir çalışmada. Önce o çalışmadan ayrılın.",
        )
    if existing is not None and existing.id != sc.id:
        existing.user_id = None  # ayrıldığı eski kodu serbest bırakmaz; kayıt için tutulur
    sc.user_id = user_id
    if sc.assigned_at is None:
        sc.assigned_at = datetime.now(timezone.utc)
    sc.withdrawn_at = None
    await db.flush()
    return sc
