"""AİT hasta uçları: tedavi, doz, reaksiyon, günlük, sokma, referans listeler."""
import uuid
from datetime import date, datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import and_, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import ait_scoring as sc
from app.db.base import get_db
from app.db.models.ait import AitCourse, AitDose, AitReaction, DiaryEntry, StingEvent
from app.db.models.user import User
from app.deps import get_subject
from app.schemas.ait import (
    AERO_ALLERGENS,
    VENOM_ALLERGENS,
    CourseCreate,
    CourseOut,
    CourseUpdate,
    DiaryOut,
    DiarySummary,
    DiaryUpsert,
    DoseCreate,
    DoseOut,
    ReactionCreate,
    ReactionOut,
    StingCreate,
    StingOut,
)

courses = APIRouter()
doses = APIRouter()
reactions = APIRouter()
diary = APIRouter()
stings = APIRouter()
reference = APIRouter()


def _now() -> datetime:
    return datetime.now(timezone.utc)


async def _own_course(db: AsyncSession, subject: User, course_id: uuid.UUID) -> AitCourse:
    c = await db.scalar(
        select(AitCourse).where(AitCourse.id == course_id, AitCourse.user_id == subject.id)
    )
    if not c:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Tedavi bulunamadı")
    return c


async def _course_view(db: AsyncSession, c: AitCourse) -> CourseOut:
    out = CourseOut.model_validate(c)
    out.days_on_treatment = (date.today() - c.start_date).days if c.start_date else None
    last = await db.scalar(
        select(func.max(AitDose.taken_at)).where(
            AitDose.course_id == c.id, AitDose.status == "taken"
        )
    )
    if c.route == "scit":
        if last and c.maintenance_interval_days and c.phase == "maintenance":
            out.next_dose_due = last + timedelta(days=c.maintenance_interval_days)
        planned = await db.scalar(
            select(func.min(AitDose.scheduled_at)).where(
                AitDose.course_id == c.id, AitDose.status == "planned",
                AitDose.scheduled_at >= _now() - timedelta(days=1),
            )
        )
        if planned and (out.next_dose_due is None or planned < out.next_dose_due):
            out.next_dose_due = planned
    else:
        # SLIT: son 30 gündeki doz günleri / takvim günleri
        since = max(c.start_date, date.today() - timedelta(days=29))
        span = (date.today() - since).days + 1
        taken_days = await db.scalar(
            select(func.count(func.distinct(func.date(AitDose.taken_at)))).where(
                AitDose.course_id == c.id, AitDose.status == "taken",
                AitDose.taken_at >= datetime.combine(since, datetime.min.time(), timezone.utc),
            )
        )
        out.adherence_30d = round((taken_days or 0) / span * 100, 1) if span > 0 else None
    return out


# ─── Tedavi ───────────────────────────────────────────────────────────

@courses.get("/", response_model=list[CourseOut])
async def list_courses(
    include_inactive: bool = False,
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> list[CourseOut]:
    q = select(AitCourse).where(AitCourse.user_id == subject.id)
    if not include_inactive:
        q = q.where(AitCourse.is_active.is_(True))
    rows = (await db.execute(q.order_by(AitCourse.start_date.desc()))).scalars().all()
    return [await _course_view(db, c) for c in rows]


@courses.post("/", response_model=CourseOut, status_code=status.HTTP_201_CREATED)
async def create_course(
    payload: CourseCreate, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)
) -> CourseOut:
    allowed = VENOM_ALLERGENS if payload.allergen_group == "venom" else AERO_ALLERGENS
    if any(a not in allowed for a in payload.allergens):
        raise HTTPException(422, "Alerjen kodları seçilen gruba uymuyor")
    if payload.allergen_group == "venom" and payload.route != "scit":
        raise HTTPException(422, "Venom immünoterapisi yalnızca enjeksiyonla uygulanır")
    data = payload.model_dump()
    if data.get("planned_end_date") is None:
        years = 5 if payload.allergen_group == "venom" else 3
        s = payload.start_date
        data["planned_end_date"] = s.replace(year=s.year + years) if not (
            s.month == 2 and s.day == 29) else s.replace(year=s.year + years, day=28)
    c = AitCourse(user_id=subject.id, **data)
    db.add(c)
    await db.flush()
    await db.refresh(c)
    return await _course_view(db, c)


@courses.patch("/{course_id}", response_model=CourseOut)
async def update_course(
    course_id: uuid.UUID,
    payload: CourseUpdate,
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> CourseOut:
    c = await _own_course(db, subject, course_id)
    for k, v in payload.model_dump(exclude_unset=True).items():
        setattr(c, k, v)
    if payload.phase in ("completed", "stopped"):
        c.is_active = False
        c.end_date = c.end_date or date.today()
    await db.flush()
    await db.refresh(c)
    return await _course_view(db, c)


@courses.delete("/{course_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_course(
    course_id: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)
) -> None:
    c = await _own_course(db, subject, course_id)
    await db.delete(c)


# ─── Doz ──────────────────────────────────────────────────────────────

@doses.get("/", response_model=list[DoseOut])
async def list_doses(
    course_id: uuid.UUID | None = None,
    days: int = Query(90, ge=1, le=2000),
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> list[AitDose]:
    since = _now() - timedelta(days=days)
    q = select(AitDose).where(
        AitDose.user_id == subject.id,
        func.coalesce(AitDose.taken_at, AitDose.scheduled_at) >= since,
    )
    if course_id:
        q = q.where(AitDose.course_id == course_id)
    q = q.order_by(func.coalesce(AitDose.taken_at, AitDose.scheduled_at).desc())
    return list((await db.execute(q)).scalars().all())


@doses.post("/", response_model=DoseOut, status_code=status.HTTP_201_CREATED)
async def create_dose(
    payload: DoseCreate, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)
) -> AitDose:
    c = await _own_course(db, subject, payload.course_id)
    data = payload.model_dump()
    if data["status"] == "taken" and not data.get("taken_at"):
        data["taken_at"] = _now()
    if data["status"] == "planned" and not data.get("scheduled_at"):
        raise HTTPException(422, "Planlanan doz için tarih gerekli")
    if c.route != "scit" and not data.get("site"):
        data["site"] = "sublingual"
    d = AitDose(user_id=subject.id, **data)
    db.add(d)
    await db.flush()
    await db.refresh(d)
    return d


@doses.patch("/{dose_id}", response_model=DoseOut)
async def update_dose(
    dose_id: uuid.UUID,
    payload: DoseCreate,
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> AitDose:
    d = await db.scalar(select(AitDose).where(AitDose.id == dose_id, AitDose.user_id == subject.id))
    if not d:
        raise HTTPException(404, "Doz bulunamadı")
    await _own_course(db, subject, payload.course_id)
    for k, v in payload.model_dump(exclude_unset=True).items():
        setattr(d, k, v)
    if d.status == "taken" and not d.taken_at:
        d.taken_at = _now()
    await db.flush()
    await db.refresh(d)
    return d


@doses.delete("/{dose_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_dose(
    dose_id: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)
) -> None:
    d = await db.scalar(select(AitDose).where(AitDose.id == dose_id, AitDose.user_id == subject.id))
    if not d:
        raise HTTPException(404, "Doz bulunamadı")
    await db.delete(d)


# ─── Reaksiyon ────────────────────────────────────────────────────────

def _reaction_view(r: AitReaction, duration_min: float | None = None) -> ReactionOut:
    out = ReactionOut.model_validate(r)
    grade, sub = sc.wao_systemic_grade(r.symptoms, duration_min)
    out.grade1_subtype = sub
    out.urgency = sc.urgency(grade if r.category == "systemic" else None)
    return out


@reactions.get("/", response_model=list[ReactionOut])
async def list_reactions(
    days: int = Query(365, ge=1, le=3650),
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> list[ReactionOut]:
    rows = (
        await db.execute(
            select(AitReaction)
            .where(AitReaction.user_id == subject.id,
                   AitReaction.occurred_at >= _now() - timedelta(days=days))
            .order_by(AitReaction.occurred_at.desc())
        )
    ).scalars().all()
    return [_reaction_view(r) for r in rows]


@reactions.post("/", response_model=ReactionOut, status_code=status.HTTP_201_CREATED)
async def create_reaction(
    payload: ReactionCreate,
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> ReactionOut:
    route = None
    if payload.course_id:
        route = (await _own_course(db, subject, payload.course_id)).route
    if payload.dose_id:
        d = await db.scalar(
            select(AitDose).where(AitDose.id == payload.dose_id, AitDose.user_id == subject.id)
        )
        if not d:
            raise HTTPException(404, "Doz bulunamadı")
    category = sc.classify_reaction(route, payload.symptoms, payload.local_size_mm)
    duration_min = payload.duration_hours * 60 if payload.duration_hours is not None else None
    grade, _ = sc.wao_systemic_grade(payload.symptoms, duration_min)
    slit_grade = None
    if category == "local_slit":
        slit_grade = sc.wao_slit_local_grade(
            troublesome=payload.troublesome,
            treated=any(t not in ("none", "ice_local") for t in payload.treatments),
            discontinued=payload.led_to_discontinuation,
        )
    data = payload.model_dump(exclude={"troublesome"})
    r = AitReaction(
        user_id=subject.id, category=category,
        wao_systemic_grade=grade if category == "systemic" else None,
        wao_slit_grade=slit_grade, **data,
    )
    db.add(r)
    await db.flush()
    await db.refresh(r)
    return _reaction_view(r, duration_min)


@reactions.delete("/{reaction_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_reaction(
    reaction_id: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)
) -> None:
    r = await db.scalar(
        select(AitReaction).where(AitReaction.id == reaction_id, AitReaction.user_id == subject.id)
    )
    if not r:
        raise HTTPException(404, "Kayıt bulunamadı")
    await db.delete(r)


# ─── Günlük ───────────────────────────────────────────────────────────

@diary.put("/", response_model=DiaryOut)
async def upsert_diary(
    payload: DiaryUpsert, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)
) -> DiaryEntry:
    if payload.entry_date > date.today() + timedelta(days=1):
        raise HTTPException(422, "Gelecek tarihli kayıt girilemez")
    e = await db.scalar(
        select(DiaryEntry).where(
            DiaryEntry.user_id == subject.id, DiaryEntry.entry_date == payload.entry_date
        )
    )
    if not e:
        e = DiaryEntry(user_id=subject.id, entry_date=payload.entry_date)
        db.add(e)
    for k, v in payload.model_dump().items():
        setattr(e, k, v)
    vals = {f: getattr(e, f) for f in sc.SYMPTOM_FIELDS}
    e.dss, e.dms, e.csms = sc.csms(vals, e.meds_used or [])
    await db.flush()
    await db.refresh(e)
    return e


@diary.get("/", response_model=list[DiaryOut])
async def list_diary(
    date_from: date | None = None,
    date_to: date | None = None,
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> list[DiaryEntry]:
    d_to = date_to or date.today()
    d_from = date_from or d_to - timedelta(days=30)
    rows = await db.execute(
        select(DiaryEntry)
        .where(DiaryEntry.user_id == subject.id, DiaryEntry.entry_date.between(d_from, d_to))
        .order_by(DiaryEntry.entry_date)
    )
    return list(rows.scalars().all())


@diary.get("/summary", response_model=DiarySummary)
async def diary_summary(
    days: int = Query(30, ge=1, le=730),
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> DiarySummary:
    d_from = date.today() - timedelta(days=days - 1)
    rows = (
        await db.execute(
            select(DiaryEntry).where(
                DiaryEntry.user_id == subject.id, DiaryEntry.entry_date >= d_from
            )
        )
    ).scalars().all()

    def avg(xs):
        xs = [x for x in xs if x is not None]
        return round(sum(xs) / len(xs), 2) if xs else None

    return DiarySummary(
        days=days,
        entries=len(rows),
        mean_dss=avg([r.dss for r in rows]),
        mean_dms=avg([r.dms for r in rows]),
        mean_csms=avg([r.csms for r in rows]),
        mean_vas_global=avg([r.vas_global for r in rows]),
        symptom_free_days=sum(1 for r in rows if r.dss == 0),
        rescue_free_days=sum(1 for r in rows if (r.dms or 0) == 0),
    )


# ─── Sokma (venom) ────────────────────────────────────────────────────

@stings.get("/", response_model=list[StingOut])
async def list_stings(subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)):
    rows = await db.execute(
        select(StingEvent).where(StingEvent.user_id == subject.id)
        .order_by(StingEvent.occurred_at.desc())
    )
    return list(rows.scalars().all())


@stings.post("/", response_model=StingOut, status_code=status.HTTP_201_CREATED)
async def create_sting(
    payload: StingCreate, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)
) -> StingEvent:
    if payload.course_id:
        await _own_course(db, subject, payload.course_id)
    grade, _ = sc.wao_systemic_grade(payload.symptoms)
    reaction = payload.reaction
    if grade is not None:
        reaction = "systemic"
    s = StingEvent(
        user_id=subject.id, wao_systemic_grade=grade,
        **{**payload.model_dump(), "reaction": reaction},
    )
    db.add(s)
    await db.flush()
    await db.refresh(s)
    return s


@stings.delete("/{sting_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_sting(
    sting_id: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)
) -> None:
    s = await db.scalar(
        select(StingEvent).where(and_(StingEvent.id == sting_id, StingEvent.user_id == subject.id))
    )
    if not s:
        raise HTTPException(404, "Kayıt bulunamadı")
    await db.delete(s)


# ─── Referans listeler (uygulama arayüzü için) ───────────────────────

ALLERGEN_LABELS = {
    "d_pteronyssinus": "Ev tozu akarı (D. pteronyssinus)",
    "d_farinae": "Ev tozu akarı (D. farinae)",
    "grass_pollen": "Çayır polenleri",
    "tree_pollen": "Ağaç polenleri (karışık)",
    "olive": "Zeytin poleni",
    "birch": "Huş poleni",
    "cypress": "Servi poleni",
    "weed_pollen": "Yabani ot polenleri",
    "parietaria": "Parietaria",
    "ragweed": "Ambrosia",
    "mugwort": "Pelin otu",
    "alternaria": "Alternaria (küf)",
    "cat": "Kedi",
    "dog": "Köpek",
    "cockroach": "Hamamböceği",
    "apis_mellifera": "Bal arısı (Apis mellifera)",
    "vespula": "Yaban arısı (Vespula)",
    "polistes": "Kağıt eşek arısı (Polistes)",
    "vespa": "Eşek arısı (Vespa)",
    "other": "Diğer",
}

MED_LABELS = {
    "oral_ah": "Ağızdan antihistaminik",
    "nasal_ah": "Burun spreyi antihistaminik",
    "eye_ah": "Antihistaminik göz damlası",
    "eye_cromone": "Kromon göz damlası",
    "incs": "Burun spreyi kortizon",
    "incs_ah_combo": "Kortizon + antihistaminik burun spreyi",
    "ocs": "Ağızdan kortizon",
    "saba": "Kurtarıcı astım ilacı (salbutamol vb.)",
    "ics": "İnhale kortizon",
    "ics_laba": "Kombine astım inhaleri",
    "ltra": "Montelukast",
    "decongestant": "Burun açıcı",
    "other": "Diğer",
}


@reference.get("/")
async def reference_lists() -> dict:
    return {
        "allergens": {
            "aero": [{"code": c, "label": ALLERGEN_LABELS[c]} for c in sorted(AERO_ALLERGENS)],
            "venom": [{"code": c, "label": ALLERGEN_LABELS[c]} for c in sorted(VENOM_ALLERGENS)],
        },
        "medications": [
            {"code": c, "label": MED_LABELS[c], "dms_level": sc.MED_LEVEL.get(c, 0)}
            for c in MED_LABELS
        ],
        "systemic_symptoms": [
            {"code": c, "grade": g, "organ": o, "label": lab}
            for c, (g, o, lab) in sc.SYMPTOM_CODES.items()
        ],
        "local_symptoms": [{"code": c, "label": lab} for c, lab in sc.LOCAL_CODES.items()],
        "diary_symptoms": [
            {"code": "nasal_obstruction", "label": "Burun tıkanıklığı"},
            {"code": "rhinorrhea", "label": "Burun akıntısı"},
            {"code": "sneezing", "label": "Hapşırma"},
            {"code": "nasal_itching", "label": "Burun kaşıntısı"},
            {"code": "ocular_itching", "label": "Gözde kaşıntı / kızarıklık"},
            {"code": "ocular_watering", "label": "Gözde sulanma"},
        ],
        "symptom_scale": [
            {"value": 0, "label": "Yok"},
            {"value": 1, "label": "Hafif (fark ediyorum ama rahatsız etmiyor)"},
            {"value": 2, "label": "Orta (rahatsız ediyor ama günlük işimi engellemiyor)"},
            {"value": 3, "label": "Şiddetli (günlük işimi ya da uykumu engelliyor)"},
        ],
        "large_local_threshold_mm": sc.LARGE_LOCAL_THRESHOLD_MM,
    }
