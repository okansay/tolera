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


# ─── Ölçek hatırlatmaları ────────────────────────────────────────────
# Takvimde sırası gelen (etkin) ölçekler için günde en fazla bir push. Aynı uygulama
# dönemi (due_on) için en fazla 3 hatırlatma: sırası geldiğinde, 3 gün sonra, 7 gün sonra.
REMINDER_GAPS = (0, 3, 7)


@celery_app.task(name="app.tasks.reminders.send_questionnaire_reminders")
def send_questionnaire_reminders() -> dict:
    return asyncio.run(_questionnaire_reminders())


async def _questionnaire_reminders(today=None) -> dict:
    from datetime import date as _date

    from sqlalchemy import func as _f

    from app.db.models.ait import AitCourse, ReminderLog
    from app.services.questionnaire_schedule import available_codes, schedule_for

    today = today or _date.today()
    sent = 0
    async with AsyncSessionLocal() as db:
        available = await available_codes(db)
        user_ids = (await db.execute(
            select(AitCourse.user_id).where(AitCourse.is_active.is_(True)).distinct()
        )).scalars().all()
        for uid in user_ids:
            user = await db.get(User, uid)
            if not user or not user.is_active:
                continue
            due = [s for s in await schedule_for(db, uid, today, available)
                   if s["status"] in ("due", "overdue")]
            to_send = []
            for s in due:
                prev = (await db.execute(
                    select(_f.count(), _f.max(ReminderLog.sent_at)).where(
                        ReminderLog.user_id == uid, ReminderLog.kind == "questionnaire",
                        ReminderLog.ref == s["code"], ReminderLog.due_on == s["next_due"],
                    )
                )).one()
                n, last_sent = prev
                if n >= len(REMINDER_GAPS):
                    continue
                if n and (today - last_sent.date()).days < REMINDER_GAPS[n]:
                    continue
                to_send.append((s, n + 1))
            if not to_send:
                continue
            token_owner = user.parent_id or uid
            tokens = await _tokens_for_user(db, token_owner)
            names = ", ".join(s["short_name"] for s, _ in to_send)
            who = ""
            if user.parent_id:
                prof = await db.scalar(select(Profile).where(Profile.user_id == uid))
                who = f"{prof.first_name}: " if prof and prof.first_name else "Çocuğun: "
            title = "📝 Ölçek zamanı"
            body = f"{who}{names} doldurma zamanı geldi." if len(to_send) > 1 else f"{who}{names} ölçeğini doldurma zamanı."
            if tokens and send_to_user_tokens(tokens, title, body, {"action": "open_questionnaires", "subject_id": str(uid)}):
                for s, attempt in to_send:
                    db.add(ReminderLog(user_id=uid, kind="questionnaire", ref=s["code"],
                                       due_on=s["next_due"], attempt=attempt))
                sent += 1
        await db.commit()
    return {"notified": sent}


@celery_app.task(name="app.tasks.reminders.reset_demo_account")
def reset_demo_account() -> dict:
    return asyncio.run(_reset_demo())


async def _reset_demo() -> dict:
    from app.services.demo import get_or_create_demo
    async with AsyncSessionLocal() as db:
        await get_or_create_demo(db, reset=True)
        await db.commit()
    return {"ok": True}
