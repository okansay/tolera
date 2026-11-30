"""Celery scheduled tasks — production-ready FCM dispatch."""
import asyncio
import logging
from datetime import datetime, timedelta, timezone

from sqlalchemy import and_, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.db.base import AsyncSessionLocal
from app.db.models.medication import Medication
from app.db.models.profile import Profile
from app.db.models.push_token import PushToken
from app.db.models.user import User
from app.services.push_fcm import send_to_user_tokens
from app.worker import celery_app

log = logging.getLogger(__name__)


async def _tokens_for_user(db: AsyncSession, user_id) -> list[str]:
    result = await db.execute(select(PushToken.token).where(PushToken.user_id == user_id))
    return list(result.scalars().all())


@celery_app.task(name="app.tasks.reminders.send_medication_reminders_morning")
def send_medication_reminders_morning() -> dict:
    return asyncio.run(_morning_meds())


async def _morning_meds() -> dict:
    """Notify all users who have an 08:00-08:59 medication scheduled."""
    sent = 0
    async with AsyncSessionLocal() as db:
        meds = (
            await db.execute(
                select(Medication, User.id, User.language)
                .join(User, User.id == Medication.user_id)
                .where(and_(Medication.is_active.is_(True), User.is_active.is_(True)))
            )
        ).all()
        notified_users: set = set()
        for m, user_id, lang in meds:
            if not m.times:
                continue
            if any(t.startswith("08") for t in m.times):
                if user_id in notified_users:
                    continue
                notified_users.add(user_id)
                tokens = await _tokens_for_user(db, user_id)
                if not tokens:
                    continue
                title = "💊 İlaç zamanı" if lang == "tr" else "💊 Medication time"
                body = (
                    f"{m.name} — {m.dose or ''}".strip()
                    if lang == "tr"
                    else f"Time for {m.name} ({m.dose or ''})".strip()
                )
                send_to_user_tokens(tokens, title, body, {"medication_id": str(m.id)})
                sent += 1
    return {"notified_users": sent}


@celery_app.task(name="app.tasks.reminders.send_weekly_summary_notification")
def send_weekly_summary_notification() -> dict:
    return asyncio.run(_weekly_summary())


async def _weekly_summary() -> dict:
    """Pazartesi sabahı haftalık özet — adherans + ACT trendi."""
    sent = 0
    async with AsyncSessionLocal() as db:
        users = (
            await db.execute(select(User.id, User.language).where(User.is_active.is_(True)))
        ).all()
        for user_id, lang in users:
            tokens = await _tokens_for_user(db, user_id)
            if not tokens:
                continue
            title = "📈 Haftalık özet" if lang == "tr" else "📈 Weekly summary"
            body = (
                "Geçen haftaki performansını uygulamada gör."
                if lang == "tr"
                else "Open the app to see your last week's recap."
            )
            send_to_user_tokens(tokens, title, body, {"action": "open_trends"})
            sent += 1
    return {"notified": sent}
