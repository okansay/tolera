"""AİT hasta uçları: tedavi, doz, reaksiyon, günlük, sokma, referans listeler."""
import uuid
from datetime import date, datetime, timedelta, timezone
from zoneinfo import ZoneInfo

from pathlib import Path

from fastapi import APIRouter, Depends, File, HTTPException, Query, UploadFile, status
from fastapi.responses import FileResponse
from sqlalchemy import and_, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.core import ait_scoring as sc
from app.core.labels import ALLERGEN_LABELS, LOCAL_SIZE_CLASSES, MEASUREMENT_KINDS, PAUSE_REASONS, SKIP_REASONS
from app.db.base import get_db
from app.db.models.ait import (
    AitCourse, AitDose, AitReaction, ClinicalMeasurement, DiaryEntry, QuestionnaireResponse,
    ReactionPhoto, StingEvent, TreatmentPause,
)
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
    MeasurementIn,
    PauseCreate,
    PauseEnd,
    PauseOut,
    MeasurementOut,
    PhotoOut,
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
measurements = APIRouter()


def _now() -> datetime:
    return datetime.now(timezone.utc)


async def _own_course(db: AsyncSession, subject: User, course_id: uuid.UUID) -> AitCourse:
    c = await db.scalar(
        select(AitCourse).where(AitCourse.id == course_id, AitCourse.user_id == subject.id)
    )
    if not c:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Tedavi bulunamadı")
    return c


_TZ = ZoneInfo("Europe/Istanbul")
ASTHMA_CONTROL_CODES = ("gina_control", "act", "cact", "acq5", "carat", "caratkids")
SITES = {"left_arm": "right_arm", "right_arm": "left_arm"}


async def _asthma_control(db: AsyncSession, user_id: uuid.UUID) -> dict | None:
    q = await db.scalar(
        select(QuestionnaireResponse).where(
            QuestionnaireResponse.user_id == user_id,
            QuestionnaireResponse.instrument.in_(ASTHMA_CONTROL_CODES),
        ).order_by(QuestionnaireResponse.administered_at.desc()).limit(1)
    )
    if not q:
        return None
    return {"instrument": q.instrument, "at": q.administered_at.isoformat(),
            "total": q.scores.get("total"), "interpretation": q.scores.get("interpretation")}


async def _course_view(db: AsyncSession, c: AitCourse, asthma: dict | None = None) -> CourseOut:
    out = CourseOut.model_validate(c)
    today = date.today()
    out.days_on_treatment = (today - c.start_date).days if c.start_date else None
    out.asthma_control = asthma
    doses = (await db.execute(
        select(AitDose).where(AitDose.course_id == c.id,
                              AitDose.status.in_(("taken", "missed", "postponed")))
        .order_by(AitDose.taken_at.desc().nullslast())
    )).scalars().all()
    taken = [d for d in doses if d.status == "taken" and d.taken_at]
    pauses = (await db.execute(
        select(TreatmentPause).where(TreatmentPause.course_id == c.id).order_by(TreatmentPause.start_date.desc())
    )).scalars().all()
    paused: set[date] = set()
    for p_ in pauses:
        d0, d1 = p_.start_date, min(p_.end_date or today, today)
        paused |= {d0 + timedelta(days=i) for i in range(max((d1 - d0).days + 1, 0))}
    act = next((p_ for p_ in pauses if p_.end_date is None or p_.end_date >= today), None)
    if act and act.start_date <= today:
        out.active_pause = {"id": str(act.id), "start_date": act.start_date.isoformat(), "reason": act.reason,
                            "planned_end_date": act.planned_end_date.isoformat() if act.planned_end_date else None}
    out.pauses = [{"id": str(p_.id), "start_date": p_.start_date.isoformat(),
                   "end_date": p_.end_date.isoformat() if p_.end_date else None, "reason": p_.reason,
                   "decided_by": p_.decided_by, "note": p_.note, "resume_note": p_.resume_note,
                   "days": ((p_.end_date or today) - p_.start_date).days + 1} for p_ in pauses]
    out.paused_days_90d = sum(1 for d in paused if d >= today - timedelta(days=89))
    if taken:
        out.last_dose_at, out.last_dose_amount = taken[0].taken_at, (
            " ".join(x for x in (taken[0].dose_amount, taken[0].dose_unit) if x) or None)
        arms = [d.site for d in taken if d.site in SITES]
        if arms:
            out.last_site = arms[0]
            out.suggested_site = SITES[arms[0]] if c.route == "scit" else None
    t30 = datetime.combine(today - timedelta(days=29), datetime.min.time(), timezone.utc)
    rec30 = [d for d in doses if (d.taken_at or d.created_at) and (d.taken_at or d.created_at) >= t30]
    out.doses_taken_30d = sum(1 for d in rec30 if d.status == "taken")
    out.doses_missed_30d = sum(1 for d in rec30 if d.status == "missed")
    reasons: dict[str, int] = {}
    for d in rec30:
        if d.status in ("missed", "postponed") and d.skip_reason:
            reasons[d.skip_reason] = reasons.get(d.skip_reason, 0) + 1
    out.skip_reasons_30d = reasons
    last = taken[0].taken_at if taken else None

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
        # Zamanında enjeksiyon oranı: son 12 ay, idame aralığı biliniyorsa
        if out.active_pause:
            out.next_dose_due = None
        if c.maintenance_interval_days:
            ts = sorted(d.taken_at for d in taken if d.taken_at >= _now() - timedelta(days=365))
            pairs = list(zip(ts, ts[1:]))
            # Kayıtlı bir ara verme dönemiyle çakışan aralıklar gecikme sayılmaz
            def excused(a, b) -> bool:
                da, db_ = a.astimezone(_TZ).date(), b.astimezone(_TZ).date()
                return any(da + timedelta(days=i) in paused for i in range((db_ - da).days + 1))
            gaps = [(b - a).days for a, b in pairs]
            if gaps:
                late = sum(1 for (a, b), g in zip(pairs, gaps) if g > c.maintenance_interval_days + 7 and not excused(a, b))
                out.late_injections_12m = late
                out.on_time_pct = round((len(gaps) - late) / len(gaps) * 100, 1)
    else:
        from statistics import median

        def adherence(days: int) -> float | None:
            since = max(c.first_dose_date or c.start_date, today - timedelta(days=days - 1))
            span = sum(1 for i in range((today - since).days + 1) if since + timedelta(days=i) not in paused)
            if span <= 0:
                return None
            got = {d.taken_at.astimezone(_TZ).date() for d in taken
                   if d.taken_at.astimezone(_TZ).date() >= since and d.taken_at.astimezone(_TZ).date() not in paused}
            return round(min(len(got) / span, 1) * 100, 1)

        out.adherence_30d = adherence(30)
        out.adherence_90d = adherence(90)
        since = max(c.first_dose_date or c.start_date, today - timedelta(days=29))
        recorded = {(d.taken_at or d.created_at).astimezone(_TZ).date() for d in rec30}
        out.days_unrecorded_30d = sum(
            1 for i in range((today - since).days + 1)
            if since + timedelta(days=i) not in recorded and since + timedelta(days=i) not in paused)
        sr = (await db.execute(
            select(QuestionnaireResponse).where(
                QuestionnaireResponse.user_id == c.user_id,
                QuestionnaireResponse.instrument == "slit_adherence",
                QuestionnaireResponse.administered_at >= _now() - timedelta(days=35),
            ).order_by(QuestionnaireResponse.administered_at.desc()).limit(4)
        )).scalars().all()
        if sr:
            out.self_reported_adherence_4w = round(sum(r.scores.get("total", 0) for r in sr) / len(sr), 1)
            rs: dict[str, int] = {}
            for r in sr:
                for k in r.scores.get("reasons", []):
                    rs[k] = rs.get(k, 0) + 1
            out.self_reported_reasons = rs
        mins = [d.taken_at.astimezone(_TZ).hour * 60 + d.taken_at.astimezone(_TZ).minute
                for d in taken if d.taken_at >= t30]
        if mins:
            m = int(median(mins))
            out.usual_time = f"{m // 60:02d}:{m % 60:02d}"

    rx = (await db.execute(
        select(AitReaction).where(AitReaction.course_id == c.id).order_by(AitReaction.occurred_at.desc())
    )).scalars().all()
    counts = {"oral_local": 0, "gi_local": 0, "injection_local": 0, "large_local": 0, "systemic": 0}
    for r in rx:
        syms = set(r.symptoms)
        if r.category == "systemic":
            counts["systemic"] += 1
        elif r.category == "large_local":
            counts["large_local"] += 1
        elif r.category == "local_scit":
            counts["injection_local"] += 1
        if syms & sc.ORAL_LOCAL:
            counts["oral_local"] += 1
        if syms & sc.GI_LOCAL:
            counts["gi_local"] += 1
    out.reaction_counts = counts
    if rx:
        r = rx[0]
        out.last_reaction = {"at": r.occurred_at.isoformat(), "category": r.category,
                             "wao_systemic_grade": r.wao_systemic_grade, "wao_slit_grade": r.wao_slit_grade,
                             "local_size_mm": r.local_size_mm}
    return out


# ─── Ara verme ────────────────────────────────────────────────────────

@courses.get("/{course_id}/pauses", response_model=list[PauseOut])
async def list_pauses(course_id: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db)):
    await _own_course(db, subject, course_id)
    rows = await db.execute(select(TreatmentPause).where(TreatmentPause.course_id == course_id)
                            .order_by(TreatmentPause.start_date.desc()))
    return list(rows.scalars().all())


@courses.post("/{course_id}/pauses", response_model=PauseOut, status_code=status.HTTP_201_CREATED)
async def create_pause(
    course_id: uuid.UUID, payload: PauseCreate,
    subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> TreatmentPause:
    c = await _own_course(db, subject, course_id)
    if payload.start_date < c.start_date:
        raise HTTPException(422, "Ara verme tedavi başlangıcından önce olamaz")
    open_ = await db.scalar(select(TreatmentPause).where(
        TreatmentPause.course_id == course_id, TreatmentPause.end_date.is_(None)))
    if open_:
        raise HTTPException(409, "Bu tedavide süren bir ara verme var; önce devam ettiğini kaydet")
    p = TreatmentPause(user_id=subject.id, course_id=course_id, **payload.model_dump())
    db.add(p)
    await db.flush()
    await db.refresh(p)
    return p


@courses.patch("/pauses/{pause_id}/end", response_model=PauseOut)
async def end_pause(
    pause_id: uuid.UUID, payload: PauseEnd,
    subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> TreatmentPause:
    p = await db.scalar(select(TreatmentPause).where(
        TreatmentPause.id == pause_id, TreatmentPause.user_id == subject.id))
    if not p:
        raise HTTPException(404, "Kayıt bulunamadı")
    if payload.end_date < p.start_date:
        raise HTTPException(422, "Bitiş, başlangıçtan önce olamaz")
    p.end_date, p.resume_note = payload.end_date, payload.resume_note
    await db.flush()
    await db.refresh(p)
    return p


@courses.delete("/pauses/{pause_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_pause(
    pause_id: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> None:
    p = await db.scalar(select(TreatmentPause).where(
        TreatmentPause.id == pause_id, TreatmentPause.user_id == subject.id))
    if not p:
        raise HTTPException(404, "Kayıt bulunamadı")
    await db.delete(p)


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
    asthma = await _asthma_control(db, subject.id)
    return [await _course_view(db, c, asthma) for c in rows]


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
    return await _course_view(db, c, await _asthma_control(db, subject.id))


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
    return await _course_view(db, c, await _asthma_control(db, subject.id))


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
    category = sc.classify_reaction(route, payload.symptoms, payload.local_size_mm, payload.local_size_class)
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


PHOTO_TYPES = {"image/jpeg": "jpg", "image/png": "png", "image/webp": "webp", "image/heic": "heic"}
MAX_PHOTO_BYTES = 8 * 1024 * 1024


@reactions.post("/{reaction_id}/photos", response_model=PhotoOut, status_code=status.HTTP_201_CREATED)
async def upload_photo(
    reaction_id: uuid.UUID,
    file: UploadFile = File(...),
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> ReactionPhoto:
    r = await db.scalar(
        select(AitReaction).where(AitReaction.id == reaction_id, AitReaction.user_id == subject.id))
    if not r:
        raise HTTPException(404, "Kayıt bulunamadı")
    ext = PHOTO_TYPES.get((file.content_type or "").lower())
    if not ext:
        raise HTTPException(415, "Yalnızca JPEG, PNG, WEBP ya da HEIC fotoğraf yüklenebilir")
    n = await db.scalar(select(func.count()).select_from(ReactionPhoto).where(ReactionPhoto.reaction_id == r.id))
    if (n or 0) >= 6:
        raise HTTPException(409, "Bir kayda en fazla 6 fotoğraf eklenebilir")
    data = await file.read(MAX_PHOTO_BYTES + 1)
    if len(data) > MAX_PHOTO_BYTES:
        raise HTTPException(413, "Fotoğraf 8 MB'tan büyük olamaz")
    pid = uuid.uuid4()
    rel = f"reactions/{subject.id}/{pid}.{ext}"
    full = Path(settings.upload_dir) / rel
    full.parent.mkdir(parents=True, exist_ok=True)
    full.write_bytes(data)
    ph = ReactionPhoto(id=pid, user_id=subject.id, reaction_id=r.id, path=rel,
                       content_type=file.content_type, size_bytes=len(data))
    db.add(ph)
    await db.flush()
    await db.refresh(ph)
    return ph


@reactions.get("/{reaction_id}/photos", response_model=list[PhotoOut])
async def list_photos(
    reaction_id: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> list[ReactionPhoto]:
    rows = await db.execute(select(ReactionPhoto).where(
        ReactionPhoto.reaction_id == reaction_id, ReactionPhoto.user_id == subject.id
    ).order_by(ReactionPhoto.created_at))
    return list(rows.scalars().all())


@reactions.get("/photos/{photo_id}")
async def get_photo(
    photo_id: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> FileResponse:
    ph = await db.scalar(select(ReactionPhoto).where(
        ReactionPhoto.id == photo_id, ReactionPhoto.user_id == subject.id))
    if not ph:
        raise HTTPException(404, "Fotoğraf bulunamadı")
    return FileResponse(Path(settings.upload_dir) / ph.path, media_type=ph.content_type,
                        headers={"Cache-Control": "private, max-age=3600"})


@reactions.delete("/photos/{photo_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_photo(
    photo_id: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> None:
    ph = await db.scalar(select(ReactionPhoto).where(
        ReactionPhoto.id == photo_id, ReactionPhoto.user_id == subject.id))
    if not ph:
        raise HTTPException(404, "Fotoğraf bulunamadı")
    (Path(settings.upload_dir) / ph.path).unlink(missing_ok=True)
    await db.delete(ph)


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
        mean_tnss=avg([sc.tnss(r) for r in rows]),
        mean_toss=avg([sc.toss(r) for r in rows]),
        well_days=sum(1 for r in rows if sc.is_well_day(r)),
        vas_uncontrolled_days=sum(1 for r in rows if (r.vas_global or 0) >= sc.VAS_UNCONTROLLED),
        vas_days=sum(1 for r in rows if r.vas_global is not None),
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


@measurements.get("/", response_model=list[MeasurementOut])
async def list_measurements(
    kind: str | None = None, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> list[ClinicalMeasurement]:
    q = select(ClinicalMeasurement).where(ClinicalMeasurement.user_id == subject.id)
    if kind:
        q = q.where(ClinicalMeasurement.kind == kind)
    return list((await db.execute(q.order_by(ClinicalMeasurement.measured_on.desc()))).scalars().all())


@measurements.post("/", response_model=MeasurementOut, status_code=status.HTTP_201_CREATED)
async def add_measurement(
    payload: MeasurementIn, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> ClinicalMeasurement:
    m = ClinicalMeasurement(user_id=subject.id, source="patient", **payload.model_dump())
    db.add(m)
    await db.flush()
    await db.refresh(m)
    return m


@measurements.delete("/{mid}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_measurement(
    mid: uuid.UUID, subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> None:
    m = await db.scalar(select(ClinicalMeasurement).where(
        ClinicalMeasurement.id == mid, ClinicalMeasurement.user_id == subject.id))
    if not m:
        raise HTTPException(404, "Kayıt bulunamadı")
    await db.delete(m)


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
        "skip_reasons": [{"code": c, "label": lab} for c, lab in SKIP_REASONS.items()],
        "pause_reasons": [{"code": c, "label": lab} for c, lab in PAUSE_REASONS.items()],
        "local_size_classes": [{"code": c, "label": lab} for c, lab in LOCAL_SIZE_CLASSES.items()],
        "measurement_kinds": [{"code": c, "label": lab, "unit": u} for c, (lab, u) in MEASUREMENT_KINDS.items()],
    }
