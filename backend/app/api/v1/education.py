"""Hasta eğitimi: konu başına video bağlantıları (metinler uygulamada)."""
from fastapi import APIRouter, Depends
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.base import get_db
from app.db.models.ait import EducationVideo

router = APIRouter()

TOPICS = (
    "ait", "scit", "slit", "first_dose", "warning_signs", "anaphylaxis", "autoinjector",
    "asthma_attack", "nasal_spray", "inhaler", "pollen", "venom_prevention",
    "plan_anaphylaxis", "plan_asthma",
)


@router.get("/videos")
async def videos(db: AsyncSession = Depends(get_db)) -> dict[str, dict]:
    rows = (await db.execute(select(EducationVideo))).scalars().all()
    return {r.topic: {"url": r.url, "title": r.title, "source": r.source} for r in rows}
