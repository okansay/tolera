import uuid
from datetime import datetime, timedelta, timezone

from fastapi import APIRouter, Depends, HTTPException, status
from sqlalchemy import and_, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.base import get_db
from app.db.models.medication import Medication, MedicationLog
from app.db.models.user import User
from app.deps import get_current_user
from app.schemas.medication import (
    AdherenceResponse,
    MarkRequest,
    MedicationCreate,
    MedicationLogOut,
    MedicationOut,
    MedicationUpdate,
    RefillRequest,
    RelieverUseRequest,
    TakeRequest,
)
from app.services.medication_stock import adjust_stock, reliever_use_per_day, stock_view

router = APIRouter()


async def _own_med(db: AsyncSession, user: User, med_id: uuid.UUID) -> Medication:
    """Kullanıcının kendi ilacı değilse 404 — başkasının ilacına log yazılamaz."""
    med = await db.scalar(
        select(Medication).where(and_(Medication.id == med_id, Medication.user_id == user.id))
    )
    if not med:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "İlaç bulunamadı")
    return med


async def _view(db: AsyncSession, user: User, med: Medication) -> MedicationOut:
    use = await reliever_use_per_day(db, user.id, [med.id])
    return stock_view(med, use.get(med.id, 0.0))


def _normalize(med: Medication) -> None:
    """Tutarlılık: kullanım şeklinden grup; yeni takipte kalan = kutu."""
    if med.usage == "as_needed":
        med.type = "reliever"
    elif med.usage in ("regular", "both") and med.type == "reliever":
        med.type = "controller"
    if med.pack_size is None:
        med.doses_remaining = None
    elif med.doses_remaining is None:
        med.doses_remaining = med.pack_size


@router.get("/", response_model=list[MedicationOut])
async def list_medications(
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[MedicationOut]:
    result = await db.execute(
        select(Medication)
        .where(and_(Medication.user_id == current_user.id, Medication.is_active.is_(True)))
        .order_by(Medication.created_at.desc())
    )
    meds = list(result.scalars().all())
    use = await reliever_use_per_day(db, current_user.id)
    return [stock_view(m, use.get(m.id, 0.0)) for m in meds]


@router.post("/", response_model=MedicationOut, status_code=status.HTTP_201_CREATED)
async def create_medication(
    payload: MedicationCreate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationOut:
    med = Medication(user_id=current_user.id, **payload.model_dump())
    _normalize(med)
    db.add(med)
    await db.flush()
    await db.refresh(med)
    return stock_view(med)


@router.get("/{med_id}", response_model=MedicationOut)
async def get_medication(
    med_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationOut:
    med = await _own_med(db, current_user, med_id)
    return await _view(db, current_user, med)


@router.put("/{med_id}", response_model=MedicationOut)
async def update_medication(
    med_id: uuid.UUID,
    payload: MedicationUpdate,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationOut:
    med = await _own_med(db, current_user, med_id)
    for field, value in payload.model_dump(exclude_unset=True).items():
        setattr(med, field, value)
    _normalize(med)
    await db.flush()
    await db.refresh(med)
    return await _view(db, current_user, med)


@router.delete("/{med_id}", status_code=status.HTTP_204_NO_CONTENT)
async def delete_medication(
    med_id: uuid.UUID,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> None:
    med = await _own_med(db, current_user, med_id)
    med.is_active = False  # soft delete
    await db.flush()


async def _slot_log(db: AsyncSession, user: User, med_id: uuid.UUID, when: datetime):
    return await db.scalar(
        select(MedicationLog).where(
            and_(
                MedicationLog.user_id == user.id,
                MedicationLog.medication_id == med_id,
                MedicationLog.scheduled_time == when,
                MedicationLog.status.in_(("taken", "skipped", "pending")),
            )
        )
    )


@router.post("/{med_id}/take", response_model=MedicationLogOut, status_code=status.HTTP_201_CREATED)
async def take_medication(
    med_id: uuid.UUID,
    payload: TakeRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationLog:
    med = await _own_med(db, current_user, med_id)
    log = MedicationLog(
        user_id=current_user.id,
        medication_id=med_id,
        scheduled_time=payload.scheduled_time,
        taken_at=datetime.now(timezone.utc),
        status="taken",
        amount=med.dose_count,
        notes=payload.notes,
    )
    adjust_stock(med, -(med.dose_count or 1))
    db.add(log)
    await db.flush()
    return log


@router.post("/{med_id}/skip", response_model=MedicationLogOut, status_code=status.HTTP_201_CREATED)
async def skip_medication(
    med_id: uuid.UUID,
    payload: TakeRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationLog:
    await _own_med(db, current_user, med_id)
    log = MedicationLog(
        user_id=current_user.id,
        medication_id=med_id,
        scheduled_time=payload.scheduled_time,
        status="skipped",
        notes=payload.notes,
    )
    db.add(log)
    await db.flush()
    return log


@router.post("/{med_id}/toggle")
async def toggle_medication(
    med_id: uuid.UUID,
    payload: TakeRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> dict:
    """Dashboard'daki dokun-işaretle/geri al. Stok buna göre düşer/geri gelir.

    Returns ``{"action": "taken" | "untaken"}``.
    """
    med = await _own_med(db, current_user, med_id)
    existing = await _slot_log(db, current_user, med_id, payload.scheduled_time)
    if existing is not None and existing.status == "taken":
        adjust_stock(med, existing.amount or med.dose_count or 1)
        await db.delete(existing)
        await db.flush()
        return {"action": "untaken"}
    if existing is not None:  # atlandı/bekliyor → alındı
        existing.status = "taken"
        existing.amount = med.dose_count
        existing.taken_at = datetime.now(timezone.utc)
        adjust_stock(med, -(med.dose_count or 1))
        await db.flush()
        return {"action": "taken"}
    log = MedicationLog(
        user_id=current_user.id,
        medication_id=med_id,
        scheduled_time=payload.scheduled_time,
        taken_at=datetime.now(timezone.utc),
        status="taken",
        amount=med.dose_count,
        notes=payload.notes,
    )
    adjust_stock(med, -(med.dose_count or 1))
    db.add(log)
    await db.flush()
    return {"action": "taken"}


@router.post("/{med_id}/mark", response_model=MedicationOut)
async def mark_medication(
    med_id: uuid.UUID,
    payload: MarkRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationOut:
    """Alarm ekranı / bildirim: bir doz saatini 'aldım' ya da 'almadım' yap
    (idempotent; tekrar basılırsa stok iki kez düşmez)."""
    med = await _own_med(db, current_user, med_id)
    log = await _slot_log(db, current_user, med_id, payload.scheduled_time)
    if log is None:
        log = MedicationLog(
            user_id=current_user.id, medication_id=med_id,
            scheduled_time=payload.scheduled_time, status="pending",
        )
        db.add(log)
    if log.status != payload.status:
        if payload.status == "taken":
            log.amount = med.dose_count
            log.taken_at = datetime.now(timezone.utc)
            adjust_stock(med, -(med.dose_count or 1))
        elif log.status == "taken":
            adjust_stock(med, log.amount or med.dose_count or 1)
            log.taken_at = None
        log.status = payload.status
    await db.flush()
    return await _view(db, current_user, med)


@router.post("/{med_id}/use", response_model=MedicationOut)
async def use_reliever(
    med_id: uuid.UUID,
    payload: RelieverUseRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationOut:
    """Kurtarıcı olarak kullanım kaydı (gerektiğinde / MART). Stoktan düşer."""
    med = await _own_med(db, current_user, med_id)
    when = payload.used_at or datetime.now(timezone.utc)
    db.add(MedicationLog(
        user_id=current_user.id, medication_id=med_id, scheduled_time=when,
        taken_at=when, status="reliever", amount=payload.amount,
    ))
    adjust_stock(med, -payload.amount)
    await db.flush()
    return await _view(db, current_user, med)


@router.post("/{med_id}/refill", response_model=MedicationOut)
async def refill_medication(
    med_id: uuid.UUID,
    payload: RefillRequest,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> MedicationOut:
    """Yeni kutuya geçildi: kalan = kutu doz sayısı (ya da verilen sayı)."""
    med = await _own_med(db, current_user, med_id)
    if payload.doses_remaining is not None:
        med.doses_remaining = payload.doses_remaining
    elif med.pack_size:
        med.doses_remaining = med.pack_size
    else:
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Kutu doz sayısı tanımlı değil")
    await db.flush()
    return await _view(db, current_user, med)


@router.get("/logs/", response_model=list[MedicationLogOut])
async def list_logs(
    days: int = 30,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> list[MedicationLog]:
    since = datetime.now(timezone.utc) - timedelta(days=days)
    result = await db.execute(
        select(MedicationLog)
        .where(
            and_(
                MedicationLog.user_id == current_user.id,
                MedicationLog.scheduled_time >= since,
            )
        )
        .order_by(MedicationLog.scheduled_time.desc())
    )
    return list(result.scalars().all())


@router.get("/adherence/", response_model=AdherenceResponse)
async def adherence(
    days: int = 30,
    current_user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> AdherenceResponse:
    since = datetime.now(timezone.utc) - timedelta(days=days)
    counts = await db.execute(
        select(MedicationLog.status, func.count(MedicationLog.id))
        .where(
            and_(
                MedicationLog.user_id == current_user.id,
                MedicationLog.scheduled_time >= since,
            )
        )
        .group_by(MedicationLog.status)
    )
    by_status = dict(counts.all())
    taken = int(by_status.get("taken", 0))
    skipped = int(by_status.get("skipped", 0))
    pending = int(by_status.get("pending", 0))
    total = taken + skipped + pending  # "reliever" kayıtları uyuma dahil değil
    pct = (taken / total * 100) if total else 0.0
    return AdherenceResponse(
        period_days=days,
        taken=taken,
        skipped=skipped,
        pending=pending,
        adherence_pct=round(pct, 1),
    )
