from celery import Celery
from celery.schedules import crontab

from app.config import settings

celery_app = Celery(
    "tolera",
    broker=settings.redis_url,
    backend=settings.redis_url,
    include=[
        "app.tasks.reminders",
        "app.tasks.environment",
    ],
)

celery_app.conf.update(
    task_serializer="json",
    accept_content=["json"],
    result_serializer="json",
    timezone="UTC",          # Run beat in UTC; per-user TZ resolved inside the task
    enable_utc=True,
)

# beat_schedule:
#   - İlaç ve egzersiz hatırlatmaları telefonda YEREL bildirim olarak kurulur
#     (NotificationService) — sunucudan dakikalık dağıtıcı yok. Eskiden burada
#     tanımlı "dispatch-minute-reminders" görevinin kodu hiç yazılmamıştı ve
#     worker her dakika "unregistered task" hatası veriyordu; kaldırıldı.
#   - The legacy hour-of-day jobs (ACT, AQLQ, weekly summary) keep running
#     at fixed UTC times — they're coarse-grained reminders, not patient-set.
celery_app.conf.beat_schedule = {
    "reset-demo-account": {
        "task": "app.tasks.reminders.reset_demo_account",
        "schedule": crontab(hour=0, minute=17),  # ~03:17 IST
    },
    "prefetch-environment": {
        "task": "app.tasks.environment.prefetch_environment",
        "schedule": crontab(minute=7, hour="*/3"),  # 3 saatte bir, il merkezleri
    },
    # Ölçek hatırlatmaları şimdilik yalnızca telefonda yerel bildirimle (NefesAl'daki gibi).
    # Firebase tanımlanınca sunucu push'u açmak için:
    # "questionnaire-reminders": {"task": "app.tasks.reminders.send_questionnaire_reminders",
    #                             "schedule": crontab(hour=7, minute=13)},
    # "weekly-summary" push'u da Firebase gelene kadar kapalı.
}
