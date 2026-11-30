"""İlaç stok takibi: günlük kullanım tahmini, kalan gün, azalma uyarısı.

Düzenli kullanım: günlük doz saati sayısı × bir seferlik miktar (aralıklı
ilaçlarda aralığa bölünür). Kurtarıcı kullanım: son 14 günde kaydedilen
"reliever" loglarının günlük ortalaması. İkisi toplanır (MART = ikisi birden).
"""
from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone

from sqlalchemy import and_, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.medication_labels import FREQUENCY_INTERVAL_DAYS
from app.db.models.medication import Medication, MedicationLog
from app.schemas.medication import MedicationOut

LOW_STOCK_DAYS = 3
RELIEVER_WINDOW_DAYS = 14


def regular_daily_use(med: Medication) -> float:
    if med.usage == "as_needed" or (med.usage is None and med.type == "reliever"):
        return 0.0
    if med.frequency == "as_needed":
        return 0.0
    slots = len(med.times or [])
    if slots == 0:
        return 0.0
    per = med.dose_count or 1
    interval = FREQUENCY_INTERVAL_DAYS.get(med.frequency or "", 1)
    return slots * per / interval


def stock_view(med: Medication, reliever_per_day: float = 0.0) -> MedicationOut:
    out = MedicationOut.model_validate(med)
    daily = regular_daily_use(med) + reliever_per_day
    out.daily_use = round(daily, 2) if daily > 0 else None
    rem = med.doses_remaining
    if rem is None:
        return out
    if daily > 0:
        out.days_left = round(rem / daily, 1)
    per = med.dose_count or 1
    out.low_stock = (
        rem <= 0
        or (out.days_left is not None and out.days_left <= LOW_STOCK_DAYS)
        # kurtarıcıda kullanım geçmişi yoksa: ~3 kullanımlık doz kaldıysa
        or (daily == 0 and rem <= per * 3)
    )
    return out


async def reliever_use_per_day(
    db: AsyncSession, user_id: uuid.UUID, med_ids: list[uuid.UUID] | None = None
) -> dict[uuid.UUID, float]:
    since = datetime.now(timezone.utc) - timedelta(days=RELIEVER_WINDOW_DAYS)
    q = (
        select(MedicationLog.medication_id, func.coalesce(func.sum(MedicationLog.amount), 0))
        .where(
            and_(
                MedicationLog.user_id == user_id,
                MedicationLog.status == "reliever",
                MedicationLog.scheduled_time >= since,
            )
        )
        .group_by(MedicationLog.medication_id)
    )
    if med_ids:
        q = q.where(MedicationLog.medication_id.in_(med_ids))
    rows = (await db.execute(q)).all()
    return {mid: float(total) / RELIEVER_WINDOW_DAYS for mid, total in rows}


def adjust_stock(med: Medication, delta: int) -> None:
    """Kalan dozu değiştir (takip açıksa). Negatif delta = kullanım."""
    if med.doses_remaining is None:
        return
    new = med.doses_remaining + delta
    if med.pack_size:
        new = min(new, max(med.pack_size, med.doses_remaining))
    med.doses_remaining = max(0, new)
