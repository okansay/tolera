"""Demo hesabı: mağaza incelemesi ve tanıtım için şifresiz giriş.

Giriş ekranındaki "Demo hesabıyla dene" düğmesi bu hesaba bağlanır. Veriler kurgusaldır
(gerçek kişi değildir) ve her gece sıfırlanır; böylece incelemeciler ve denemek isteyenler
uygulamanın tüm bölümlerini dolu veriyle görür.
"""
from __future__ import annotations

import random
import secrets
from datetime import date, datetime, time, timedelta, timezone
from zoneinfo import ZoneInfo

from sqlalchemy import delete, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import ait_scoring as sc
from app.core import instruments as ins
from app.core.security import hash_password
from app.db.models.ait import (
    AitCourse, AitDose, AitReaction, ClinicalMeasurement, DiaryEntry, QuestionnaireResponse,
    StingEvent, TreatmentPause,
)
from app.db.models.medication import Medication
from app.db.models.profile import Profile
from app.db.models.user import User

DEMO_EMAIL = "demo@aitakip.app"
TZ = ZoneInfo("Europe/Istanbul")


async def get_or_create_demo(db: AsyncSession, reset: bool = False) -> User:
    user = await db.scalar(select(User).where(User.email == DEMO_EMAIL))
    if user and not reset:
        return user
    if user:
        await db.delete(user)
        await db.flush()
    user = User(email=DEMO_EMAIL, password_hash=hash_password(secrets.token_urlsafe(32)), role="patient")
    db.add(user)
    await db.flush()
    db.add(Profile(
        user_id=user.id, first_name="Demo", last_name="Hasta", birth_date=date(1994, 5, 12), gender="female",
        city="İstanbul", province_code=34, district="Kadıköy",
        diagnoses=["allergic_rhinitis", "allergic_conjunctivitis", "asthma"], weight_kg=62, height_cm=168,
        anthropometry_date=date.today() - timedelta(days=20),
        kvkk_accepted_at=datetime.now(timezone.utc), consent_version="2026-11-30b",
        disclaimer_accepted_at=datetime.now(timezone.utc),
        doctor_name="Dr. Örnek Hekim", doctor_clinic="Örnek Alerji Polikliniği",
    ))
    await _seed(db, user.id)
    await db.flush()
    return user


async def _seed(db: AsyncSession, uid) -> None:
    rnd = random.Random(42)
    today = date.today()
    now = datetime.now(timezone.utc)
    start = today - timedelta(days=210)

    slit = AitCourse(
        user_id=uid, allergen_group="aero", allergens=["d_pteronyssinus", "d_farinae"], route="slit_drops",
        product_name="Ev tozu akarı dil altı damla (örnek)", protocol="perennial", phase="maintenance",
        start_date=start, first_dose_date=start, planned_end_date=start + timedelta(days=3 * 365),
        maintenance_dose="4 damla", daily_time="08:00", has_asthma=True, is_active=True,
        prescriber_name="Dr. Örnek Hekim",
    )
    vit = AitCourse(
        user_id=uid, allergen_group="venom", allergens=["apis_mellifera"], route="scit",
        product_name="Bal arısı venomu (örnek)", protocol="cluster", phase="maintenance",
        start_date=today - timedelta(days=150), maintenance_start_date=today - timedelta(days=120),
        planned_end_date=today + timedelta(days=5 * 365 - 150), maintenance_interval_days=28,
        maintenance_dose="100 µg", baseline_tryptase=4.2, has_autoinjector=True,
        autoinjector_expiry=today + timedelta(days=24), index_reaction_grade=3, is_active=True,
    )
    db.add_all([slit, vit])
    await db.flush()

    # SLIT dozları: son 90 günde ~%85 uyum, kısa bir ara verme
    pause_start, pause_end = today - timedelta(days=40), today - timedelta(days=35)
    db.add(TreatmentPause(user_id=uid, course_id=slit.id, start_date=pause_start, end_date=pause_end,
                          reason="illness", decided_by="doctor", resume_note="Aynı dozdan devam"))
    for i in range(90, 0, -1):
        d = today - timedelta(days=i)
        if pause_start <= d <= pause_end:
            continue
        at = datetime.combine(d, time(8, rnd.randint(0, 40)), TZ).astimezone(timezone.utc)
        if rnd.random() < 0.87:
            db.add(AitDose(user_id=uid, course_id=slit.id, taken_at=at, status="taken", site="sublingual",
                           dose_amount="4", dose_unit="damla"))
        elif rnd.random() < 0.6:
            db.add(AitDose(user_id=uid, course_id=slit.id, scheduled_at=at, status="missed",
                           skip_reason=rnd.choice(["forgot", "travel", "forgot", "oral_lesion"])))
    # VIT enjeksiyonları: kollar dönüşümlü
    sites = ["left_arm", "right_arm"]
    for n, back in enumerate([150, 143, 136, 129, 120, 92, 64, 36, 8]):
        at = datetime.combine(today - timedelta(days=back), time(10, 15), TZ).astimezone(timezone.utc)
        db.add(AitDose(user_id=uid, course_id=vit.id, taken_at=at, status="taken", site=sites[n % 2],
                       dose_amount="100" if back <= 120 else str(20 * (n + 1)), dose_unit="µg",
                       administered_at_place="clinic", observation_minutes=30))

    # Günlük: 75 gün, belirtiler zamanla azalır
    for i in range(75, -1, -1):
        d = today - timedelta(days=i)
        if rnd.random() < 0.12:
            continue
        lvl = max(0, min(3, int(round(2.2 - (75 - i) * 0.02 + rnd.uniform(-0.8, 0.8)))))
        vals = {f: max(0, min(3, lvl + rnd.choice([-1, 0, 0, 1]))) for f in sc.SYMPTOM_FIELDS}
        meds = ["incs"] if lvl >= 2 else (["oral_ah"] if lvl == 1 and rnd.random() < 0.6 else [])
        dss, dms, csms = sc.csms(vals, meds)
        db.add(DiaryEntry(
            user_id=uid, entry_date=d, **vals, meds_used=meds, dss=dss, dms=dms, csms=csms,
            asthma_symptoms=max(0, lvl - 1), reliever_puffs=(2 if lvl >= 2 else 0),
            vas_global=int(min(100, max(0, lvl * 22 + rnd.randint(-8, 10)))),
            vas_nose=int(min(100, max(0, lvl * 24 + rnd.randint(-8, 10)))),
            vas_eyes=int(min(100, max(0, lvl * 15 + rnd.randint(-8, 10)))),
            vas_asthma=int(min(100, max(0, (lvl - 1) * 15 + rnd.randint(0, 10)))),
            vas_work=int(min(100, max(0, lvl * 12 + rnd.randint(-5, 8)))),
        ))

    # Reaksiyonlar
    db.add(AitReaction(user_id=uid, course_id=slit.id, occurred_at=now - timedelta(days=170), onset_minutes=5,
                       category="local_slit", symptoms=["oral_itch"], wao_slit_grade=1, treatments=["none"],
                       duration_hours=0.5))
    db.add(AitReaction(user_id=uid, course_id=vit.id, occurred_at=now - timedelta(days=64), onset_minutes=240,
                       category="local_scit", symptoms=["injection_swelling", "injection_redness", "injection_itch"],
                       local_size_class="2_5_to_10", treatments=["ice_local", "antihistamine"], duration_hours=24))

    # Ölçümler
    for back, fev1, feno in ((200, 84, 42), (110, 89, 31), (20, 93, 22)):
        db.add(ClinicalMeasurement(user_id=uid, measured_on=today - timedelta(days=back), kind="fev1_pct",
                                   value=fev1, source="clinic"))
        db.add(ClinicalMeasurement(user_id=uid, measured_on=today - timedelta(days=back), kind="feno",
                                   value=feno, source="clinic"))

    # Ölçek yanıtları (kodda metni olan ölçekler)
    def resp(code, back, answers):
        sc_ = ins.score(code, answers)
        db.add(QuestionnaireResponse(
            user_id=uid, instrument=code, instrument_version=ins.CATALOG[code].version,
            administered_at=now - timedelta(days=back), respondent="self", answers=answers, scores=sc_))
    resp("gina_control", 180, {"day": 1, "night": 1, "reliever": 1, "activity": 0})
    resp("gina_control", 90, {"day": 1, "night": 0, "reliever": 0, "activity": 0})
    resp("gina_control", 5, {"day": 0, "night": 0, "reliever": 0, "activity": 0})
    resp("ait_global", 30, {"benefit": 7, "burden": 3})
    resp("aai_readiness", 60, {"carry": 1, "two": 1, "expiry": 1, "practice": 0, "plan": 1})
    for back, missed in ((21, 1), (14, 0), (7, 2)):
        resp("slit_adherence", back, {"missed": missed, "reasons": ["forgot"] if missed else []})

    db.add(StingEvent(user_id=uid, occurred_at=now - timedelta(days=45), insect="honeybee",
                      reaction="large_local", autoinjector_used=False, emergency_visit=False))
    db.add(Medication(user_id=uid, name="Mometazon burun spreyi (örnek)", type="controller", usage="regular",
                      dose="Günde 1 kez 2 puf", frequency="daily", times=["08:30"], is_active=True))
    db.add(Medication(user_id=uid, name="Salbutamol inhaler (örnek)", type="reliever", usage="as_needed",
                      dose="Gerektiğinde 2 puf", is_active=True))
