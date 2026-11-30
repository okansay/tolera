"""Klinik özet bilgileri (yaş, kilo/boy, tanılar) — ebeveyn çocuğu adına da düzenler."""
from datetime import date
from typing import Literal

from fastapi import APIRouter, Depends, HTTPException
from pydantic import BaseModel, Field
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.base import get_db
from app.db.models.profile import Profile
from app.db.models.user import User
from app.deps import get_subject
from app.services.questionnaire_schedule import age_years

router = APIRouter()

Diagnosis = Literal["allergic_rhinitis", "asthma", "allergic_conjunctivitis", "atopic_dermatitis"]
DIAGNOSIS_LABELS = {
    "allergic_rhinitis": "Alerjik rinit",
    "asthma": "Astım",
    "allergic_conjunctivitis": "Alerjik konjonktivit",
    "atopic_dermatitis": "Atopik dermatit",
}


class ClinicalIn(BaseModel):
    diagnoses: list[Diagnosis] | None = None
    weight_kg: float | None = Field(default=None, gt=0, le=300)
    height_cm: float | None = Field(default=None, ge=30, le=250)
    anthropometry_date: date | None = None


class ClinicalOut(BaseModel):
    birth_date: date | None
    age_years: int | None
    diagnoses: list[str]
    diagnosis_labels: list[str]
    weight_kg: float | None
    height_cm: float | None
    bmi: float | None
    anthropometry_date: date | None


def _out(p: Profile) -> ClinicalOut:
    bmi = None
    if p.weight_kg and p.height_cm:
        bmi = round(p.weight_kg / (p.height_cm / 100) ** 2, 1)
    dx = list(p.diagnoses or [])
    return ClinicalOut(
        birth_date=p.birth_date, age_years=age_years(p.birth_date), diagnoses=dx,
        diagnosis_labels=[DIAGNOSIS_LABELS.get(d, d) for d in dx],
        weight_kg=p.weight_kg, height_cm=p.height_cm, bmi=bmi, anthropometry_date=p.anthropometry_date,
    )


async def _profile(db: AsyncSession, subject: User) -> Profile:
    p = await db.scalar(select(Profile).where(Profile.user_id == subject.id))
    if not p:
        raise HTTPException(404, "Profil bulunamadı")
    return p


@router.get("/", response_model=ClinicalOut)
async def get_clinical(subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)) -> ClinicalOut:
    return _out(await _profile(db, subject))


@router.put("/", response_model=ClinicalOut)
async def put_clinical(
    payload: ClinicalIn, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> ClinicalOut:
    p = await _profile(db, subject)
    data = payload.model_dump(exclude_unset=True)
    if ("weight_kg" in data or "height_cm" in data) and "anthropometry_date" not in data:
        data["anthropometry_date"] = date.today()
    for k, v in data.items():
        setattr(p, k, sorted(set(v)) if k == "diagnoses" and v is not None else v)
    await db.flush()
    return _out(p)
