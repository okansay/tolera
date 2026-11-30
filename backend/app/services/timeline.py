"""Birleşik zaman çizelgesi: AİT dozları + rinit skoru + astım kontrolü + kurtarıcı +
FEV1/FeNO + sistemik reaksiyon + ilaç skoru. Uygulama grafiği, hekim paneli ve PDF ortak."""
from __future__ import annotations

import uuid
from datetime import date, datetime, time, timedelta, timezone
from statistics import mean
from zoneinfo import ZoneInfo

from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import ait_scoring as sc
from app.db.models.ait import (
    AitCourse, AitDose, AitReaction, ClinicalMeasurement, DiaryEntry, QuestionnaireResponse,
)

TZ = ZoneInfo("Europe/Istanbul")
ASTHMA_CODES = ("act", "cact", "acq5", "gina_control", "carat", "caratkids")
MEASURE_KINDS = ("fev1_pct", "fev1_l", "feno", "pef")


def _month(d: date) -> str:
    return f"{d.year}-{d.month:02d}"


def _months(d_from: date, d_to: date) -> list[str]:
    out, y, m = [], d_from.year, d_from.month
    while (y, m) <= (d_to.year, d_to.month):
        out.append(f"{y}-{m:02d}")
        y, m = (y + 1, 1) if m == 12 else (y, m + 1)
    return out


def _avg(xs: list) -> float | None:
    xs = [x for x in xs if x is not None]
    return round(mean(xs), 2) if xs else None


async def build_timeline(db: AsyncSession, user_id: uuid.UUID, d_from: date, d_to: date) -> dict:
    t0 = datetime.combine(d_from, time.min, TZ).astimezone(timezone.utc)
    t1 = datetime.combine(d_to + timedelta(days=1), time.min, TZ).astimezone(timezone.utc)
    courses = {c.id: c for c in (await db.execute(
        select(AitCourse).where(AitCourse.user_id == user_id))).scalars()}
    doses = (await db.execute(select(AitDose).where(
        AitDose.user_id == user_id, AitDose.status == "taken", AitDose.taken_at >= t0, AitDose.taken_at < t1,
    ).order_by(AitDose.taken_at))).scalars().all()
    diary = (await db.execute(select(DiaryEntry).where(
        DiaryEntry.user_id == user_id, DiaryEntry.entry_date.between(d_from, d_to),
    ).order_by(DiaryEntry.entry_date))).scalars().all()
    qs = (await db.execute(select(QuestionnaireResponse).where(
        QuestionnaireResponse.user_id == user_id, QuestionnaireResponse.instrument.in_(ASTHMA_CODES),
        QuestionnaireResponse.administered_at >= t0, QuestionnaireResponse.administered_at < t1,
    ).order_by(QuestionnaireResponse.administered_at))).scalars().all()
    meas = (await db.execute(select(ClinicalMeasurement).where(
        ClinicalMeasurement.user_id == user_id, ClinicalMeasurement.kind.in_(MEASURE_KINDS),
        ClinicalMeasurement.measured_on.between(d_from, d_to),
    ).order_by(ClinicalMeasurement.measured_on))).scalars().all()
    rx = (await db.execute(select(AitReaction).where(
        AitReaction.user_id == user_id, AitReaction.occurred_at >= t0, AitReaction.occurred_at < t1,
    ).order_by(AitReaction.occurred_at))).scalars().all()

    dose_pts = [{
        "date": d.taken_at.astimezone(TZ).date().isoformat(),
        "route": courses[d.course_id].route if d.course_id in courses else None,
        "group": courses[d.course_id].allergen_group if d.course_id in courses else None,
        "amount": " ".join(x for x in (d.dose_amount, d.dose_unit) if x) or None,
    } for d in doses]
    diary_pts = [{
        "date": e.entry_date.isoformat(), "csms": e.csms, "dss": e.dss, "dms": e.dms,
        "tnss": sc.tnss(e), "reliever_puffs": e.reliever_puffs, "asthma_symptoms": e.asthma_symptoms,
        "vas": e.vas_global,
    } for e in diary]
    asthma_pts = [{
        "date": q.administered_at.astimezone(TZ).date().isoformat(), "instrument": q.instrument,
        "value": q.scores.get("total"), "interpretation": q.scores.get("interpretation"),
    } for q in qs]
    meas_pts: dict[str, list] = {k: [] for k in MEASURE_KINDS}
    for m in meas:
        meas_pts[m.kind].append({"date": m.measured_on.isoformat(), "value": m.value, "source": m.source})
    rx_pts = [{
        "date": r.occurred_at.astimezone(TZ).date().isoformat(), "category": r.category,
        "grade": r.wao_systemic_grade,
    } for r in rx]

    monthly = []
    for mo in _months(d_from, d_to):
        dm = [p for p in diary_pts if p["date"][:7] == mo]
        relief = [p["reliever_puffs"] for p in dm if p["reliever_puffs"] is not None]
        aq = [p for p in asthma_pts if p["date"][:7] == mo]
        monthly.append({
            "month": mo,
            "doses": sum(1 for p in dose_pts if p["date"][:7] == mo),
            "scit_doses": sum(1 for p in dose_pts if p["date"][:7] == mo and p["route"] == "scit"),
            "slit_days": len({p["date"] for p in dose_pts if p["date"][:7] == mo and (p["route"] or "").startswith("slit")}),
            "diary_days": len(dm),
            "csms": _avg([p["csms"] for p in dm]),
            "tnss": _avg([p["tnss"] for p in dm]),
            "dms": _avg([p["dms"] for p in dm]),
            "reliever_puffs": sum(relief) if relief else None,
            "reliever_days": sum(1 for x in relief if x > 0) if relief else None,
            "asthma_control": aq[-1] if aq else None,
            "fev1_pct": next((p["value"] for p in reversed(meas_pts["fev1_pct"]) if p["date"][:7] == mo), None),
            "feno": next((p["value"] for p in reversed(meas_pts["feno"]) if p["date"][:7] == mo), None),
            "systemic": sum(1 for p in rx_pts if p["date"][:7] == mo and p["category"] == "systemic"),
            "local": sum(1 for p in rx_pts if p["date"][:7] == mo and p["category"] != "systemic"),
        })
    return {
        "from": d_from.isoformat(), "to": d_to.isoformat(), "months": _months(d_from, d_to),
        "doses": dose_pts, "diary": diary_pts, "asthma_control": asthma_pts,
        "measurements": meas_pts, "reactions": rx_pts, "monthly": monthly,
    }
