"""Ölçek kataloğu ve yanıt uçları."""
import uuid
from datetime import date, datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import instruments as ins
from app.db.base import get_db
from app.db.models.ait import AitCourse, InstrumentText, QuestionnaireResponse
from app.db.models.profile import Profile
from app.db.models.user import User
from app.deps import get_subject
from app.schemas.ait import InstrumentOut, ResponseCreate, ResponseOut, ScheduleItemOut
from app.core.schedule import CourseInfo, applicable_courses
from app.services.questionnaire_schedule import schedule_for

router = APIRouter()


def _age(birth: date | None) -> int | None:
    if not birth:
        return None
    t = date.today()
    return t.year - birth.year - ((t.month, t.day) < (birth.month, birth.day))


async def _texts(db: AsyncSession) -> dict[str, InstrumentText]:
    rows = (await db.execute(select(InstrumentText).where(InstrumentText.language == "tr"))).scalars()
    return {r.instrument: r for r in rows}


def _view(inst: ins.Instrument, txt: InstrumentText | None, with_items: bool) -> InstrumentOut:
    available, reason = True, None
    title = instructions = None
    items = options = None
    if inst.builtin_text:
        items = ins.BUILTIN_ITEMS.get(inst.code)
        title = inst.name
    elif txt and txt.is_enabled and txt.license_confirmed:
        title, instructions, items, options = txt.title, txt.instructions, txt.items, txt.options
    else:
        available = False
        reason = (
            "Lisans/izin ve geçerli Türkçe form bekleniyor"
            if inst.license != "free"
            else "Geçerli Türkçe form henüz yüklenmedi"
        )
    return InstrumentOut(
        code=inst.code, name=inst.name, short_name=inst.short_name, version=inst.version,
        allergen_groups=list(inst.allergen_groups), age_min=inst.age_min, age_max=inst.age_max,
        respondent=inst.respondent, n_items=inst.n_items, scale_min=inst.scale_min,
        scale_max=inst.scale_max, recall=inst.recall, higher_is_better=inst.higher_is_better,
        frequency=inst.frequency, interval_days=inst.interval_days, domain=inst.domain,
        condition=inst.condition, eaaci_source=inst.eaaci_source,
        license=inst.license, license_holder=inst.license_holder,
        reference=inst.reference, reference_url=inst.reference_url,
        turkish_validation=inst.turkish_validation, turkish_validation_url=inst.turkish_validation_url,
        available=available, unavailable_reason=reason, title=title,
        instructions=instructions if with_items else None,
        items=items if (with_items and available) else None,
        options=options if (with_items and available) else None,
    )


@router.get("/catalog", response_model=list[InstrumentOut])
async def catalog(
    all_ages: bool = False,
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> list[InstrumentOut]:
    """Kişinin yaşına ve aktif tedavilerine uygun ölçekler."""
    prof = await db.scalar(select(Profile).where(Profile.user_id == subject.id))
    active = (await db.execute(
        select(AitCourse).where(AitCourse.user_id == subject.id, AitCourse.is_active.is_(True))
    )).scalars().all()
    groups = {c.allergen_group for c in active}
    age = None if all_ages else _age(prof.birth_date if prof else None)
    dx = set((prof.diagnoses or []) if prof else [])
    infos = [CourseInfo(c.allergen_group, c.start_date, bool(c.has_asthma), bool(c.has_autoinjector), c.route)
             for c in active]
    texts = await _texts(db)
    last = dict(
        (await db.execute(
            select(QuestionnaireResponse.instrument, func.max(QuestionnaireResponse.administered_at))
            .where(QuestionnaireResponse.user_id == subject.id)
            .group_by(QuestionnaireResponse.instrument)
        )).all()
    )
    out = []
    for inst in ins.catalog_for(age, groups):
        if inst.condition and not applicable_courses(inst, infos, None, dx):
            continue
        v = _view(inst, texts.get(inst.code), with_items=False)
        v.last_completed_at = last.get(inst.code)
        out.append(v)
    return out


@router.get("/schedule", response_model=list[ScheduleItemOut])
async def schedule(
    subject: User = Depends(get_subject), db: AsyncSession = Depends(get_db),
) -> list[dict]:
    """Aktif tedavilere, yaşa ve astım durumuna göre ölçek takvimi."""
    return await schedule_for(db, subject.id)


@router.get("/catalog/{code}", response_model=InstrumentOut)
async def instrument_detail(code: str, db: AsyncSession = Depends(get_db)) -> InstrumentOut:
    inst = ins.CATALOG.get(code)
    if not inst:
        raise HTTPException(404, "Ölçek bulunamadı")
    txt = await db.get(InstrumentText, (code, "tr"))
    return _view(inst, txt, with_items=True)


@router.post("/responses", response_model=ResponseOut, status_code=status.HTTP_201_CREATED)
async def submit(
    payload: ResponseCreate,
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> QuestionnaireResponse:
    inst = ins.CATALOG.get(payload.instrument)
    if not inst:
        raise HTTPException(404, "Ölçek bulunamadı")
    if inst.builtin_text:
        items = ins.BUILTIN_ITEMS.get(inst.code, [])
    else:
        txt = await db.get(InstrumentText, (inst.code, "tr"))
        if not (txt and txt.is_enabled and txt.license_confirmed):
            raise HTTPException(409, "Bu ölçek henüz etkin değil")
        items = txt.items
    ids = {it["id"] for it in items}
    if set(payload.answers) - ids:
        raise HTTPException(422, "Ölçekte olmayan madde yanıtı gönderildi")
    try:
        scores = ins.score(inst.code, payload.answers, items)
    except ins.ScoringError as e:
        raise HTTPException(422, str(e)) from e
    if payload.course_id:
        c = await db.scalar(
            select(AitCourse).where(AitCourse.id == payload.course_id,
                                    AitCourse.user_id == subject.id)
        )
        if not c:
            raise HTTPException(404, "Tedavi bulunamadı")
    r = QuestionnaireResponse(
        user_id=subject.id,
        course_id=payload.course_id,
        instrument=inst.code,
        instrument_version=inst.version,
        administered_at=payload.administered_at or datetime.now(timezone.utc),
        respondent=payload.respondent,
        answers=payload.answers,
        scores=scores,
        timepoint=payload.timepoint,
    )
    db.add(r)
    await db.flush()
    await db.refresh(r)
    return r


@router.get("/responses", response_model=list[ResponseOut])
async def history(
    instrument: str | None = None,
    limit: int = Query(100, ge=1, le=500),
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> list[QuestionnaireResponse]:
    q = select(QuestionnaireResponse).where(QuestionnaireResponse.user_id == subject.id)
    if instrument:
        q = q.where(QuestionnaireResponse.instrument == instrument)
    q = q.order_by(QuestionnaireResponse.administered_at.desc()).limit(limit)
    return list((await db.execute(q)).scalars().all())


@router.delete("/responses/{response_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_response(
    response_id: uuid.UUID,
    subject: User = Depends(get_subject),
    db: AsyncSession = Depends(get_db),
) -> None:
    r = await db.scalar(
        select(QuestionnaireResponse).where(
            QuestionnaireResponse.id == response_id, QuestionnaireResponse.user_id == subject.id
        )
    )
    if not r:
        raise HTTPException(404, "Kayıt bulunamadı")
    await db.delete(r)
