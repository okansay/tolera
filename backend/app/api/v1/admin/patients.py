"""Hekim/araştırma paneli: hasta listesi, hasta ayrıntısı, reaksiyon onayı,
PDF rapor, Excel dışa aktarım ve ölçek metni yönetimi (AİT)."""
from __future__ import annotations

import uuid
from datetime import date, datetime, time, timedelta, timezone
from statistics import mean
from typing import Any
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Query, Request, status
from fastapi.responses import Response
from pydantic import BaseModel, Field
from sqlalchemy import func, or_, select
from sqlalchemy.ext.asyncio import AsyncSession
from sqlalchemy.orm import aliased

from app.core import instruments as ins
from app.core.ait_scoring import LOCAL_CODES, SYMPTOM_CODES
from app.db.base import get_db
from app.db.models.admin import AdminUser
from app.db.models.ait import (
    AitCourse,
    AitDose,
    AitReaction,
    DiaryEntry,
    InstrumentText,
    QuestionnaireResponse,
    StingEvent,
)
from app.db.models.profile import Profile
from app.db.models.research import Study, StudyCode
from app.db.models.user import User
from app.services.admin_export import workbook_response
from app.services.pdf_report import build_pdf_for_user

from .deps import audit, current_admin, current_admin_or_query, require_super

from app.api.v1.ait import _asthma_control, _course_view
from app.api.v1.clinical import DIAGNOSIS_LABELS
from app.core.labels import MEASUREMENT_KINDS
from app.db.models.ait import ClinicalMeasurement, ReactionPhoto
from app.schemas.ait import MeasurementIn
from app.services.timeline import build_timeline
from app.services.questionnaire_schedule import schedule_for
router = APIRouter()
TZ = ZoneInfo("Europe/Istanbul")

GENDER = {"female": "Kız/Kadın", "male": "Erkek", "other": "Diğer"}
ROLE = {"patient": "Hasta", "parent": "Ebeveyn", "child_proxy": "Çocuk profili"}
ROUTE = {"scit": "SCIT", "slit_drops": "SLIT damla", "slit_tablet": "SLIT tablet"}
PHASE = {"initiation": "Başlangıç", "buildup": "Yükseltme (doz artırma)", "maintenance": "İdame", "completed": "Tamamlandı", "stopped": "Bırakıldı"}


def _dates(d_from: date | None, d_to: date | None) -> tuple[date, date]:
    today = datetime.now(TZ).date()
    d_to = d_to or today
    d_from = d_from or (d_to - timedelta(days=29))
    if d_from > d_to:
        raise HTTPException(422, "Başlangıç tarihi bitişten sonra olamaz")
    return d_from, d_to


def _bounds(d_from: date, d_to: date) -> tuple[datetime, datetime]:
    return (datetime.combine(d_from, time.min, TZ).astimezone(timezone.utc),
            datetime.combine(d_to, time.max, TZ).astimezone(timezone.utc))


def _age(b: date | None) -> int | None:
    if not b:
        return None
    t = datetime.now(TZ).date()
    return t.year - b.year - ((t.month, t.day) < (b.month, b.day))


def _avg(xs) -> float | None:
    xs = [x for x in xs if x is not None]
    return round(mean(xs), 2) if xs else None


async def _population(db: AsyncSession, study_id: uuid.UUID | None, q: str | None, scope: str):
    Parent = aliased(User)
    stmt = (
        select(User, Profile, StudyCode, Study, Parent.email)
        .join(Profile, Profile.user_id == User.id)
        .outerjoin(StudyCode, StudyCode.user_id == User.id)
        .outerjoin(Study, Study.id == StudyCode.study_id)
        .outerjoin(Parent, Parent.id == User.parent_id)
        .where(User.is_active.is_(True))
    )
    if study_id:
        stmt = stmt.where(StudyCode.study_id == study_id)
    elif scope == "study":
        stmt = stmt.where(StudyCode.id.is_not(None))
    elif scope == "none":
        stmt = stmt.where(StudyCode.id.is_(None))
    if q:
        like = f"%{q.strip()}%"
        stmt = stmt.where(or_(Profile.first_name.ilike(like), Profile.last_name.ilike(like),
                              User.email.ilike(like), StudyCode.code.ilike(like), Parent.email.ilike(like)))
    rows = (await db.execute(stmt.order_by(Profile.last_name, Profile.first_name))).all()
    return [{"user": u, "profile": p, "code": sc, "study": st,
             "email": pe if u.role == "child_proxy" else u.email} for u, p, sc, st, pe in rows]


async def _metrics(db: AsyncSession, ids: list[uuid.UUID], d_from: date, d_to: date) -> dict:
    out: dict[uuid.UUID, dict[str, Any]] = {i: {"courses": [], "diary": [], "doses": [], "reactions": [],
                                                 "stings": 0, "last": None} for i in ids}
    if not ids:
        return out
    start, end = _bounds(d_from, d_to)
    for c in (await db.execute(select(AitCourse).where(AitCourse.user_id.in_(ids)))).scalars():
        out[c.user_id]["courses"].append(c)
    for e in (await db.execute(select(DiaryEntry).where(
            DiaryEntry.user_id.in_(ids), DiaryEntry.entry_date.between(d_from, d_to)))).scalars():
        out[e.user_id]["diary"].append(e)
    for d in (await db.execute(select(AitDose).where(
            AitDose.user_id.in_(ids), AitDose.taken_at.between(start, end)))).scalars():
        out[d.user_id]["doses"].append(d)
    for r in (await db.execute(select(AitReaction).where(
            AitReaction.user_id.in_(ids), AitReaction.occurred_at.between(start, end)))).scalars():
        out[r.user_id]["reactions"].append(r)
    for uid, n in (await db.execute(select(StingEvent.user_id, func.count()).where(
            StingEvent.user_id.in_(ids), StingEvent.occurred_at.between(start, end))
            .group_by(StingEvent.user_id))).all():
        out[uid]["stings"] = n
    for uid, t in (await db.execute(select(DiaryEntry.user_id, func.max(DiaryEntry.updated_at))
                                    .where(DiaryEntry.user_id.in_(ids)).group_by(DiaryEntry.user_id))).all():
        out[uid]["last"] = t
    for uid, t in (await db.execute(select(AitDose.user_id, func.max(AitDose.created_at))
                                    .where(AitDose.user_id.in_(ids)).group_by(AitDose.user_id))).all():
        cur = out[uid]["last"]
        out[uid]["last"] = max(x for x in (cur, t) if x is not None) if (cur or t) else None
    return out


def _slit_adherence(c: AitCourse, doses: list[AitDose], d_from: date, d_to: date) -> float | None:
    if c.route == "scit":
        return None
    start = max(c.start_date, d_from)
    end = min(c.end_date or d_to, d_to, datetime.now(TZ).date())
    span = (end - start).days + 1
    if span <= 0:
        return None
    days = {d.taken_at.astimezone(TZ).date() for d in doses
            if d.course_id == c.id and d.status == "taken" and d.taken_at}
    return round(len([x for x in days if start <= x <= end]) / span * 100, 1)


def _row(r: dict, m: dict, d_from: date, d_to: date) -> dict[str, Any]:
    u, p, sc, st = r["user"], r["profile"], r["code"], r["study"]
    active = [c for c in m["courses"] if c.is_active]
    adh = [a for a in (_slit_adherence(c, m["doses"], d_from, d_to) for c in active) if a is not None]
    rx = m["reactions"]
    return {
        "user_id": str(u.id), "hid": str(u.id)[:8].upper(),
        "first_name": p.first_name, "last_name": p.last_name, "email": r["email"],
        "birth_date": p.birth_date, "age": _age(p.birth_date),
        "gender": GENDER.get(p.gender or "", p.gender), "city": p.city,
        "role": ROLE.get(u.role, u.role),
        "study_code": sc.code if sc else None, "study_name": st.name if st else None,
        "study_status": (None if not sc else "Ayrıldı" if sc.withdrawn_at else "Katılımcı"),
        "registered_at": getattr(u, "created_at", None),
        "courses": "; ".join(f"{'Venom' if c.allergen_group == 'venom' else 'Aero'} {ROUTE.get(c.route, c.route)}"
                             f" ({PHASE.get(c.phase, c.phase)})" for c in active) or None,
        "venom": any(c.allergen_group == "venom" for c in active),
        "slit_adherence": _avg(adh),
        "scit_doses": sum(1 for d in m["doses"] if d.status == "taken" and any(
            c.id == d.course_id and c.route == "scit" for c in active)),
        "diary_days": len(m["diary"]),
        "mean_csms": _avg([e.csms for e in m["diary"]]),
        "mean_vas": _avg([e.vas_global for e in m["diary"]]),
        "reactions": len(rx),
        "systemic_reactions": sum(1 for x in rx if x.category == "systemic"),
        "max_wao": max((x.wao_systemic_grade or 0 for x in rx), default=0) or None,
        "unconfirmed_systemic": sum(1 for x in rx if x.category == "systemic" and not x.grade_confirmed_by_doctor),
        "stings": m["stings"],
        "last_activity": m["last"],
    }


@router.get("/patients")
async def list_patients(
    study_id: uuid.UUID | None = None,
    q: str | None = Query(default=None, max_length=100),
    scope: str = Query(default="all", pattern="^(all|study|none)$"),
    d_from: date | None = Query(default=None, alias="from"),
    d_to: date | None = Query(default=None, alias="to"),
    _: AdminUser = Depends(current_admin),
    db: AsyncSession = Depends(get_db),
) -> dict:
    d_from, d_to = _dates(d_from, d_to)
    pop = await _population(db, study_id, q, scope)
    mets = await _metrics(db, [r["user"].id for r in pop], d_from, d_to)
    return {"from": d_from, "to": d_to,
            "patients": [_row(r, mets[r["user"].id], d_from, d_to) for r in pop]}


@router.get("/reports/summary")
async def summary(
    study_id: uuid.UUID | None = None,
    scope: str = Query(default="all", pattern="^(all|study|none)$"),
    d_from: date | None = Query(default=None, alias="from"),
    d_to: date | None = Query(default=None, alias="to"),
    _: AdminUser = Depends(current_admin),
    db: AsyncSession = Depends(get_db),
) -> dict:
    d_from, d_to = _dates(d_from, d_to)
    pop = await _population(db, study_id, None, scope)
    mets = await _metrics(db, [r["user"].id for r in pop], d_from, d_to)
    rows = [_row(r, mets[r["user"].id], d_from, d_to) for r in pop]
    return {
        "from": d_from, "to": d_to,
        "patients": len(rows),
        "with_active_course": sum(1 for r in rows if r["courses"]),
        "venom": sum(1 for r in rows if r["venom"]),
        "mean_slit_adherence": _avg([r["slit_adherence"] for r in rows]),
        "mean_csms": _avg([r["mean_csms"] for r in rows]),
        "diary_users": sum(1 for r in rows if r["diary_days"]),
        "reactions": sum(r["reactions"] for r in rows),
        "systemic_reactions": sum(r["systemic_reactions"] for r in rows),
        "unconfirmed_systemic": sum(r["unconfirmed_systemic"] for r in rows),
        "stings": sum(r["stings"] for r in rows),
    }


async def _one(db: AsyncSession, user_id: uuid.UUID) -> dict:
    Parent = aliased(User)
    row = (await db.execute(
        select(User, Profile, StudyCode, Study, Parent.email)
        .join(Profile, Profile.user_id == User.id)
        .outerjoin(StudyCode, StudyCode.user_id == User.id)
        .outerjoin(Study, Study.id == StudyCode.study_id)
        .outerjoin(Parent, Parent.id == User.parent_id)
        .where(User.id == user_id)
    )).first()
    if row is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Hasta bulunamadı")
    u, p, sc, st, pe = row
    return {"user": u, "profile": p, "code": sc, "study": st, "email": pe if u.role == "child_proxy" else u.email}


def _label(code: str) -> str:
    return SYMPTOM_CODES[code][2] if code in SYMPTOM_CODES else LOCAL_CODES.get(code, code)


@router.get("/patients/{user_id}")
async def patient_detail(
    user_id: uuid.UUID, request: Request,
    d_from: date | None = Query(default=None, alias="from"),
    d_to: date | None = Query(default=None, alias="to"),
    admin: AdminUser = Depends(current_admin),
    db: AsyncSession = Depends(get_db),
) -> dict:
    d_from, d_to = _dates(d_from, d_to)
    r = await _one(db, user_id)
    m = (await _metrics(db, [user_id], d_from, d_to))[user_id]
    p = r["profile"]
    qs = (await db.execute(select(QuestionnaireResponse).where(QuestionnaireResponse.user_id == user_id)
                           .order_by(QuestionnaireResponse.administered_at))).scalars().all()
    stings = (await db.execute(select(StingEvent).where(StingEvent.user_id == user_id)
                               .order_by(StingEvent.occurred_at.desc()))).scalars().all()
    all_rx = (await db.execute(select(AitReaction).where(AitReaction.user_id == user_id)
                               .order_by(AitReaction.occurred_at.desc()))).scalars().all()
    audit(db, admin, "patient_view", request, "user", user_id)
    q_schedule = await schedule_for(db, user_id)
    photos: dict = {}
    for ph in (await db.execute(select(ReactionPhoto).where(ReactionPhoto.user_id == user_id)
                                .order_by(ReactionPhoto.created_at))).scalars():
        photos.setdefault(ph.reaction_id, []).append(str(ph.id))
    measurements = (await db.execute(select(ClinicalMeasurement).where(ClinicalMeasurement.user_id == user_id)
                                     .order_by(ClinicalMeasurement.measured_on.desc()))).scalars().all()
    asthma = await _asthma_control(db, user_id)
    summ = {c.id: (await _course_view(db, c, asthma)).model_dump(mode="json") for c in m["courses"]}
    SUMMARY_KEYS = ("adherence_30d", "adherence_90d", "last_dose_at", "last_dose_amount", "last_site",
                    "suggested_site", "doses_taken_30d", "doses_missed_30d", "days_unrecorded_30d",
                    "skip_reasons_30d", "usual_time", "on_time_pct", "late_injections_12m",
                    "reaction_counts", "last_reaction", "next_dose_due", "first_dose_date", "days_on_treatment",
                    "active_pause", "pauses", "paused_days_90d")
    by_day = {e.entry_date: e for e in m["diary"]}
    days = [d_from + timedelta(days=i) for i in range((d_to - d_from).days + 1)]
    return {
        "row": _row(r, m, d_from, d_to),
        "profile": {
            "first_name": p.first_name, "last_name": p.last_name, "birth_date": p.birth_date,
            "gender": GENDER.get(p.gender or "", p.gender), "city": p.city, "district": p.district,
            "doctor_name": p.doctor_name, "doctor_email": p.doctor_email, "doctor_clinic": p.doctor_clinic,
            "kvkk_accepted_at": p.kvkk_accepted_at, "consent_version": p.consent_version,
            "diagnoses": [DIAGNOSIS_LABELS.get(x, x) for x in (p.diagnoses or [])],
            "weight_kg": p.weight_kg, "height_cm": p.height_cm, "anthropometry_date": p.anthropometry_date,
            "bmi": round(p.weight_kg / (p.height_cm / 100) ** 2, 1) if p.weight_kg and p.height_cm else None,
        },
        "courses": [{
            "id": str(c.id), "group": c.allergen_group, "allergens": c.allergens,
            "route": ROUTE.get(c.route, c.route), "product": c.product_name, "protocol": c.protocol,
            "phase": PHASE.get(c.phase, c.phase), "start": c.start_date, "planned_end": c.planned_end_date,
            "end": c.end_date, "is_active": c.is_active, "maintenance_dose": c.maintenance_dose,
            "interval_days": c.maintenance_interval_days, "tryptase": c.baseline_tryptase,
            "autoinjector": c.has_autoinjector, "autoinjector_expiry": c.autoinjector_expiry,
            "index_grade": c.index_reaction_grade, "prescriber": c.prescriber_name,
            "has_asthma": c.has_asthma,
            "route_code": c.route,
            "summary": {k: summ[c.id].get(k) for k in SUMMARY_KEYS},
            "adherence": _slit_adherence(c, m["doses"], d_from, d_to),
        } for c in m["courses"]],
        "questionnaire_schedule": q_schedule,
        "asthma_control": asthma,
        "measurements": [{"id": str(m.id), "date": m.measured_on, "kind": m.kind,
                          "label": MEASUREMENT_KINDS.get(m.kind, (m.kind, ""))[0],
                          "unit": MEASUREMENT_KINDS.get(m.kind, ("", ""))[1], "value": m.value,
                          "source": m.source, "note": m.note} for m in measurements],
        "daily": [{
            "date": d,
            "dss": by_day[d].dss if d in by_day else None,
            "dms": by_day[d].dms if d in by_day else None,
            "csms": by_day[d].csms if d in by_day else None,
            "vas": by_day[d].vas_global if d in by_day else None,
            "dose": any(x.taken_at and x.taken_at.astimezone(TZ).date() == d and x.status == "taken"
                        for x in m["doses"]),
        } for d in days],
        "doses": [{"course_id": str(d.course_id), "taken_at": d.taken_at, "status": d.status,
                   "amount": d.dose_amount, "unit": d.dose_unit, "vial": d.vial, "site": d.site,
                   "observation": d.observation_minutes, "precheck": d.precheck}
                  for d in sorted(m["doses"], key=lambda x: x.taken_at or datetime.min.replace(tzinfo=timezone.utc),
                                  reverse=True)],
        "reactions": [{
            "id": str(x.id), "occurred_at": x.occurred_at, "category": x.category,
            "symptoms": [_label(s) for s in x.symptoms], "onset_minutes": x.onset_minutes,
            "local_size_mm": x.local_size_mm, "duration_hours": x.duration_hours,
            "treatments": x.treatments, "wao_systemic_grade": x.wao_systemic_grade,
            "wao_slit_grade": x.wao_slit_grade, "confirmed": x.grade_confirmed_by_doctor,
            "discontinued": x.led_to_discontinuation, "notes": x.notes,
            "local_size_class": x.local_size_class, "photos": photos.get(x.id, []),
        } for x in all_rx],
        "questionnaires": [{
            "instrument": q.instrument,
            "name": ins.CATALOG[q.instrument].short_name if q.instrument in ins.CATALOG else q.instrument,
            "at": q.administered_at, "scores": q.scores, "respondent": q.respondent,
            "higher_is_better": ins.CATALOG[q.instrument].higher_is_better if q.instrument in ins.CATALOG else None,
        } for q in qs],
        "stings": [{"occurred_at": s.occurred_at, "insect": s.insect, "reaction": s.reaction,
                    "grade": s.wao_systemic_grade, "autoinjector": s.autoinjector_used,
                    "er": s.emergency_visit} for s in stings],
    }


class ReactionReview(BaseModel):
    wao_systemic_grade: int | None = Field(default=None, ge=1, le=5)
    wao_slit_grade: int | None = Field(default=None, ge=1, le=3)
    category: str | None = Field(default=None, pattern="^(local_slit|local_scit|large_local|systemic)$")
    confirmed: bool = True


@router.patch("/reactions/{reaction_id}")
async def review_reaction(
    reaction_id: uuid.UUID, payload: ReactionReview, request: Request,
    admin: AdminUser = Depends(current_admin),
    db: AsyncSession = Depends(get_db),
) -> dict:
    r = await db.get(AitReaction, reaction_id)
    if not r:
        raise HTTPException(404, "Kayıt bulunamadı")
    before = {"cat": r.category, "sys": r.wao_systemic_grade, "slit": r.wao_slit_grade}
    for k in ("category", "wao_systemic_grade", "wao_slit_grade"):
        v = getattr(payload, k)
        if v is not None or k in payload.model_fields_set:
            setattr(r, k, v)
    r.grade_confirmed_by_doctor = payload.confirmed
    audit(db, admin, "reaction_review", request, "reaction", reaction_id, before=before,
          after={"cat": r.category, "sys": r.wao_systemic_grade, "slit": r.wao_slit_grade})
    return {"ok": True}


@router.get("/patients/{user_id}/report.pdf")
async def patient_pdf(
    user_id: uuid.UUID, request: Request,
    d_from: date | None = Query(default=None, alias="from"),
    d_to: date | None = Query(default=None, alias="to"),
    admin: AdminUser = Depends(current_admin_or_query),
    db: AsyncSession = Depends(get_db),
) -> Response:
    d_from, d_to = _dates(d_from, d_to)
    await _one(db, user_id)
    from app.schemas.reports import SECTIONS
    pdf = await build_pdf_for_user(db, user_id, d_from, d_to, list(SECTIONS))
    audit(db, admin, "patient_pdf", request, "user", user_id)
    return Response(pdf, media_type="application/pdf",
                    headers={"Content-Disposition": f'inline; filename="tolera_{str(user_id)[:8]}.pdf"'})


@router.get("/export.xlsx")
async def export_xlsx(
    request: Request,
    study_id: uuid.UUID | None = None,
    scope: str = Query(default="all", pattern="^(all|study|none)$"),
    d_from: date | None = Query(default=None, alias="from"),
    d_to: date | None = Query(default=None, alias="to"),
    deidentify: bool = False,
    admin: AdminUser = Depends(current_admin_or_query),
    db: AsyncSession = Depends(get_db),
):
    d_from, d_to = _dates(d_from, d_to)
    start, end = _bounds(d_from, d_to)
    pop = await _population(db, study_id, None, scope)
    ids = [r["user"].id for r in pop]
    mets = await _metrics(db, ids, d_from, d_to)
    rows = [_row(r, mets[r["user"].id], d_from, d_to) for r in pop]
    key = {r["user_id"]: (r["study_code"] or r["hid"]) for r in rows}

    def who(uid) -> list:
        r = next(x for x in rows if x["user_id"] == str(uid))
        return [key[str(uid)]] if deidentify else [key[str(uid)], r["first_name"], r["last_name"]]

    idh = ["Kimlik"] if deidentify else ["Kimlik", "Ad", "Soyad"]
    pat_cols = ["age", "gender", "role", "study_code", "courses", "slit_adherence", "scit_doses",
                "diary_days", "mean_csms", "mean_vas", "reactions", "systemic_reactions", "max_wao", "stings"]
    sheets = {
        "Hastalar": (idh + pat_cols, [who(r["user_id"]) + [r[c] for c in pat_cols] for r in rows]),
    }
    courses = (await db.execute(select(AitCourse).where(AitCourse.user_id.in_(ids)))).scalars().all()
    sheets["Tedaviler"] = (idh + ["Grup", "Alerjenler", "Yol", "Ürün", "Protokol", "Faz", "Başlangıç",
                                  "Plan. bitiş", "Bitiş", "Triptaz", "Index WAO", "Otoenjektör"],
                           [who(c.user_id) + [c.allergen_group, c.allergens, ROUTE.get(c.route), c.product_name,
                                              c.protocol, PHASE.get(c.phase), c.start_date, c.planned_end_date,
                                              c.end_date, c.baseline_tryptase, c.index_reaction_grade,
                                              c.has_autoinjector] for c in courses])
    doses = (await db.execute(select(AitDose).where(AitDose.user_id.in_(ids), AitDose.taken_at.between(start, end))
                              .order_by(AitDose.user_id, AitDose.taken_at))).scalars().all()
    sheets["Dozlar"] = (idh + ["Zaman", "Durum", "Miktar", "Birim", "Flakon", "Yer", "Gözlem dk"],
                        [who(d.user_id) + [d.taken_at, d.status, d.dose_amount, d.dose_unit, d.vial, d.site,
                                           d.observation_minutes] for d in doses])
    diary = (await db.execute(select(DiaryEntry).where(DiaryEntry.user_id.in_(ids),
                                                       DiaryEntry.entry_date.between(d_from, d_to))
                              .order_by(DiaryEntry.user_id, DiaryEntry.entry_date))).scalars().all()
    dcols = ["nasal_obstruction", "rhinorrhea", "sneezing", "nasal_itching", "ocular_itching",
             "ocular_watering", "asthma_symptoms", "dss", "dms", "csms", "vas_global", "vas_nose",
             "vas_eyes", "vas_asthma", "vas_work"]
    sheets["Günlük"] = (idh + ["Tarih"] + dcols + ["İlaçlar"],
                        [who(e.user_id) + [e.entry_date] + [getattr(e, c) for c in dcols] + [e.meds_used]
                         for e in diary])
    rx = (await db.execute(select(AitReaction).where(AitReaction.user_id.in_(ids),
                                                     AitReaction.occurred_at.between(start, end))
                           .order_by(AitReaction.user_id, AitReaction.occurred_at))).scalars().all()
    sheets["Reaksiyonlar"] = (idh + ["Zaman", "Tür", "WAO sistemik", "WAO SLIT", "Onaylı", "Başlangıç dk",
                                     "Çap mm", "Süre sa", "Belirtiler", "Tedavi", "Bırakma"],
                              [who(x.user_id) + [x.occurred_at, x.category, x.wao_systemic_grade, x.wao_slit_grade,
                                                 x.grade_confirmed_by_doctor, x.onset_minutes, x.local_size_mm,
                                                 x.duration_hours, x.symptoms, x.treatments,
                                                 x.led_to_discontinuation] for x in rx])
    qs = (await db.execute(select(QuestionnaireResponse).where(QuestionnaireResponse.user_id.in_(ids))
                           .order_by(QuestionnaireResponse.user_id, QuestionnaireResponse.administered_at))).scalars().all()
    sheets["Ölçekler"] = (idh + ["Ölçek", "Sürüm", "Zaman", "Yanıtlayan", "Zaman noktası", "Toplam", "Skorlar", "Yanıtlar"],
                          [who(q.user_id) + [q.instrument, q.instrument_version, q.administered_at, q.respondent,
                                             q.timepoint, q.scores.get("total"), q.scores, q.answers] for q in qs])
    st = (await db.execute(select(StingEvent).where(StingEvent.user_id.in_(ids))
                           .order_by(StingEvent.user_id, StingEvent.occurred_at))).scalars().all()
    sheets["Sokmalar"] = (idh + ["Zaman", "Böcek", "Reaksiyon", "WAO", "Otoenjektör", "Acil", "Yatış"],
                          [who(s.user_id) + [s.occurred_at, s.insect, s.reaction, s.wao_systemic_grade,
                                             s.autoinjector_used, s.emergency_visit, s.hospitalized] for s in st])
    audit(db, admin, "export_xlsx", request, None, None, n=len(ids), deidentify=deidentify)
    return workbook_response(sheets, f"tolera_{d_from:%Y%m%d}_{d_to:%Y%m%d}.xlsx")


# ─── Ölçek metinleri (süper admin) ────────────────────────────────────

class InstrumentTextIn(BaseModel):
    title: str = Field(max_length=200)
    instructions: str | None = None
    items: list[dict]
    options: list[dict] | None = None
    source_note: str | None = Field(default=None, max_length=300)
    license_confirmed: bool = False
    is_enabled: bool = False


@router.get("/instruments")
async def list_instruments(_: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db)) -> list:
    texts = {t.instrument: t for t in (await db.execute(select(InstrumentText))).scalars()}
    out = []
    for i in ins.CATALOG.values():
        t = texts.get(i.code)
        out.append({
            "code": i.code, "short_name": i.short_name, "name": i.name, "n_items": i.n_items,
            "domain": i.domain, "frequency": i.frequency, "eaaci_source": i.eaaci_source,
            "required_ids": list(i.required_ids), "condition": i.condition,
            "scale": f"{i.scale_min}–{i.scale_max}", "license": i.license, "license_holder": i.license_holder,
            "turkish_validation": i.turkish_validation, "builtin": i.builtin_text,
            "loaded_items": len(t.items) if t else 0, "license_confirmed": t.license_confirmed if t else False,
            "is_enabled": t.is_enabled if t else False, "source_note": t.source_note if t else None,
        })
    return out


@router.put("/instruments/{code}")
async def upsert_instrument_text(
    code: str, payload: InstrumentTextIn, request: Request,
    admin: AdminUser = Depends(require_super),
    db: AsyncSession = Depends(get_db),
) -> dict:
    inst = ins.CATALOG.get(code)
    if not inst or inst.builtin_text:
        raise HTTPException(404, "Ölçek bulunamadı")
    ids = [it.get("id") for it in payload.items]
    if any(not isinstance(x, str) or not x for x in ids) or len(set(ids)) != len(ids):
        raise HTTPException(422, "Her maddenin benzersiz bir 'id' alanı olmalı")
    if any(not it.get("text") for it in payload.items):
        raise HTTPException(422, "Her maddenin 'text' alanı olmalı")
    if len(ids) != inst.n_items:
        raise HTTPException(422, f"{inst.short_name} {inst.n_items} madde içermeli (gelen: {len(ids)})")
    if inst.required_ids and not set(inst.required_ids) <= set(ids):
        raise HTTPException(422, f"{inst.short_name} madde kimlikleri şunları içermeli: {', '.join(inst.required_ids)}")
    if inst.scoring == "hads":
        doms = [it.get("domain") for it in payload.items]
        if doms.count("A") != 7 or doms.count("D") != 7:
            raise HTTPException(422, "HADS: 7 maddede domain='A', 7 maddede domain='D' olmalı")
    if payload.is_enabled and not payload.license_confirmed:
        raise HTTPException(422, "Lisans/izin onaylanmadan ölçek etkinleştirilemez")
    t = await db.get(InstrumentText, (code, "tr"))
    if not t:
        t = InstrumentText(instrument=code, language="tr", title=payload.title, items=payload.items)
        db.add(t)
    for k, v in payload.model_dump().items():
        setattr(t, k, v)
    audit(db, admin, "instrument_text", request, "instrument", code,
          enabled=payload.is_enabled, n=len(ids))
    return {"ok": True}


@router.get("/patients/{user_id}/timeline")
async def patient_timeline(
    user_id: uuid.UUID,
    d_from: date | None = Query(default=None, alias="from"),
    d_to: date | None = Query(default=None, alias="to"),
    _: AdminUser = Depends(current_admin),
    db: AsyncSession = Depends(get_db),
) -> dict:
    d_to = d_to or date.today()
    if d_from is None:
        idx = d_to.year * 12 + d_to.month - 1 - 11
        d_from = date(idx // 12, idx % 12 + 1, 1)
    await _one(db, user_id)
    return await build_timeline(db, user_id, d_from, d_to)


@router.post("/patients/{user_id}/measurements", status_code=201)
async def add_patient_measurement(
    user_id: uuid.UUID, payload: MeasurementIn, request: Request,
    admin: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db),
) -> dict:
    await _one(db, user_id)
    m = ClinicalMeasurement(user_id=user_id, source="clinic", **payload.model_dump())
    db.add(m)
    await db.flush()
    audit(db, admin, "measurement_add", request, "user", user_id, kind=payload.kind)
    return {"id": str(m.id)}


@router.delete("/measurements/{mid}", status_code=204, response_model=None)
async def delete_patient_measurement(
    mid: uuid.UUID, request: Request,
    admin: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db),
) -> Response:
    m = await db.get(ClinicalMeasurement, mid)
    if not m:
        raise HTTPException(404, "Kayıt bulunamadı")
    audit(db, admin, "measurement_delete", request, "user", m.user_id, kind=m.kind)
    await db.delete(m)
    return Response(status_code=204)


@router.get("/reaction-photos/{pid}")
async def reaction_photo(
    pid: uuid.UUID, request: Request,
    admin: AdminUser = Depends(current_admin_or_query), db: AsyncSession = Depends(get_db),
) -> Response:
    from pathlib import Path

    from fastapi.responses import FileResponse

    from app.config import settings

    ph = await db.get(ReactionPhoto, pid)
    if not ph:
        raise HTTPException(404, "Fotoğraf bulunamadı")
    audit(db, admin, "photo_view", request, "user", ph.user_id)
    return FileResponse(Path(settings.upload_dir) / ph.path, media_type=ph.content_type,
                        headers={"Cache-Control": "private, no-store"})


class VideoIn(BaseModel):
    url: str = Field(min_length=8, max_length=500, pattern=r"^https://")
    title: str | None = Field(default=None, max_length=200)
    source: str | None = Field(default=None, max_length=200)


@router.get("/education")
async def list_education(_: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db)) -> dict:
    from app.api.v1.education import TOPICS
    from app.db.models.ait import EducationVideo
    rows = {r.topic: r for r in (await db.execute(select(EducationVideo))).scalars()}
    return {"topics": [{"topic": t, "url": rows[t].url if t in rows else None,
                        "title": rows[t].title if t in rows else None,
                        "source": rows[t].source if t in rows else None} for t in TOPICS]}


@router.put("/education/{topic}")
async def put_education(
    topic: str, payload: VideoIn, request: Request,
    admin: AdminUser = Depends(require_super), db: AsyncSession = Depends(get_db),
) -> dict:
    from app.api.v1.education import TOPICS
    from app.db.models.ait import EducationVideo
    if topic not in TOPICS:
        raise HTTPException(404, "Konu bulunamadı")
    v = await db.get(EducationVideo, topic)
    if not v:
        v = EducationVideo(topic=topic, url=payload.url)
        db.add(v)
    v.url, v.title, v.source = payload.url, payload.title, payload.source
    audit(db, admin, "education_video", request, "topic", topic)
    return {"ok": True}


@router.delete("/education/{topic}", status_code=204, response_model=None)
async def delete_education(
    topic: str, request: Request,
    admin: AdminUser = Depends(require_super), db: AsyncSession = Depends(get_db),
) -> Response:
    from app.db.models.ait import EducationVideo
    v = await db.get(EducationVideo, topic)
    if v:
        await db.delete(v)
        audit(db, admin, "education_video_delete", request, "topic", topic)
    return Response(status_code=204)
