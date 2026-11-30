"""Bir kişinin ölçek takvimini veritabanından hesaplar (API, hekim paneli ve Celery ortak)."""
from __future__ import annotations

import uuid
from datetime import date

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import instruments as ins
from app.core.schedule import CourseInfo, build
from app.db.models.ait import AitCourse, InstrumentText, QuestionnaireResponse
from app.db.models.profile import Profile


def age_years(birth: date | None, today: date | None = None) -> int | None:
    if not birth:
        return None
    t = today or date.today()
    return t.year - birth.year - ((t.month, t.day) < (birth.month, birth.day))


async def available_codes(db: AsyncSession) -> set[str]:
    rows = (await db.execute(
        select(InstrumentText.instrument).where(
            InstrumentText.language == "tr",
            InstrumentText.is_enabled.is_(True),
            InstrumentText.license_confirmed.is_(True),
        )
    )).scalars().all()
    return set(rows) | {c for c, i in ins.CATALOG.items() if i.builtin_text}


async def schedule_for(
    db: AsyncSession, user_id: uuid.UUID, today: date | None = None,
    available: set[str] | None = None,
) -> list[dict]:
    courses = (await db.execute(
        select(AitCourse).where(AitCourse.user_id == user_id, AitCourse.is_active.is_(True))
    )).scalars().all()
    if not courses:
        return []
    prof = await db.scalar(select(Profile).where(Profile.user_id == user_id))
    last = {
        k: v.date() for k, v in (await db.execute(
            select(QuestionnaireResponse.instrument, func.max(QuestionnaireResponse.administered_at))
            .where(QuestionnaireResponse.user_id == user_id)
            .group_by(QuestionnaireResponse.instrument)
        )).all()
    }
    if available is None:
        available = await available_codes(db)
    dx = set((prof.diagnoses or []) if prof else [])
    infos = [
        CourseInfo(c.allergen_group, c.start_date, bool(c.has_asthma), bool(c.has_autoinjector), c.route)
        for c in courses
    ]
    return build(infos, age_years(prof.birth_date if prof else None, today), last, available, today, dx)
