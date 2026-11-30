"""Alerjen immünoterapisi (AİT) alan modelleri.

Kapsam: aeroalerjen (SCIT, SLIT damla/tablet) ve venom (VIT) immünoterapisi.
Skor hesapları app/core/ait_scoring.py, anket tanımları app/core/instruments/.
"""
from __future__ import annotations

import uuid
from datetime import date, datetime

from sqlalchemy import (
    Boolean,
    Date,
    DateTime,
    Float,
    ForeignKey,
    Integer,
    SmallInteger,
    String,
    Text,
    UniqueConstraint,
)
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column
from sqlalchemy.sql import func

from app.db.base import Base, TimestampMixin


def _uuid_pk() -> Mapped[uuid.UUID]:
    return mapped_column(UUID(as_uuid=True), primary_key=True, default=uuid.uuid4)


def _user_fk() -> Mapped[uuid.UUID]:
    return mapped_column(
        UUID(as_uuid=True), ForeignKey("users.id", ondelete="CASCADE"), nullable=False, index=True
    )


class AitCourse(Base, TimestampMixin):
    """Bir immünoterapi tedavisi (ürün + yol + protokol).

    Bir hasta aynı anda birden fazla tedavi alabilir (ör. ev tozu SLIT + arı VIT).
    """

    __tablename__ = "ait_courses"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()

    # aero | venom
    allergen_group: Mapped[str] = mapped_column(String(10), nullable=False)
    # Kod listesi: ör. ["d_pteronyssinus","grass_pollen"] ya da ["apis_mellifera"]
    allergens: Mapped[list[str]] = mapped_column(JSONB, default=list, nullable=False)
    # scit | slit_drops | slit_tablet
    route: Mapped[str] = mapped_column(String(15), nullable=False)
    product_name: Mapped[str | None] = mapped_column(String(200), nullable=True)
    manufacturer: Mapped[str | None] = mapped_column(String(120), nullable=True)
    # conventional | cluster | rush | ultra_rush | preseasonal | coseasonal | perennial
    protocol: Mapped[str | None] = mapped_column(String(20), nullable=True)
    # initiation (başlangıç) | buildup (yükseltme) | maintenance (idame) | completed | stopped
    phase: Mapped[str] = mapped_column(String(12), default="buildup", nullable=False)

    start_date: Mapped[date] = mapped_column(Date, nullable=False)
    first_dose_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    maintenance_start_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    planned_end_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    end_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    stop_reason: Mapped[str | None] = mapped_column(String(200), nullable=True)

    # İdame: SCIT/VIT için enjeksiyon aralığı (gün), SLIT için günlük saat
    maintenance_interval_days: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    maintenance_dose: Mapped[str | None] = mapped_column(String(60), nullable=True)
    daily_time: Mapped[str | None] = mapped_column(String(5), nullable=True)

    prescriber_name: Mapped[str | None] = mapped_column(String(200), nullable=True)
    clinic: Mapped[str | None] = mapped_column(String(200), nullable=True)

    # Venom: bazal triptaz (µg/L), adrenalin otoenjektörü
    baseline_tryptase: Mapped[float | None] = mapped_column(Float, nullable=True)
    has_autoinjector: Mapped[bool | None] = mapped_column(Boolean, nullable=True)
    # Eşlik eden astım → astım ölçekleri (ACT/ACQ/AQLQ/GINA) takvime girer
    has_asthma: Mapped[bool | None] = mapped_column(Boolean, nullable=True)
    autoinjector_expiry: Mapped[date | None] = mapped_column(Date, nullable=True)
    # Tedavi öncesi en ağır sistemik reaksiyon (WAO 2024 derecesi 1–5)
    index_reaction_grade: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)

    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    is_active: Mapped[bool] = mapped_column(Boolean, default=True, nullable=False)


class AitDose(Base):
    """Uygulanan ya da planlanan tek bir doz (enjeksiyon veya dil altı)."""

    __tablename__ = "ait_doses"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()
    course_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("ait_courses.id", ondelete="CASCADE"), index=True
    )
    scheduled_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    taken_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    # planned | taken | missed | postponed
    status: Mapped[str] = mapped_column(String(10), default="taken", nullable=False)

    dose_amount: Mapped[str | None] = mapped_column(String(40), nullable=True)
    dose_unit: Mapped[str | None] = mapped_column(String(20), nullable=True)
    vial: Mapped[str | None] = mapped_column(String(60), nullable=True)
    # left_arm | right_arm | sublingual
    site: Mapped[str | None] = mapped_column(String(15), nullable=True)
    # Doz alınmadıysa neden: forgot | side_effect | illness | ran_out | travel |
    # doctor_advice | asthma_flare | other
    skip_reason: Mapped[str | None] = mapped_column(String(20), nullable=True)
    # clinic | home
    administered_at_place: Mapped[str | None] = mapped_column(String(10), nullable=True)
    # SCIT/VIT: uygulama sonrası gözlem süresi (dk) tamamlandı mı
    observation_minutes: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    # SLIT: doz öncesi kontrol listesi (ağız yarası, ateş, astım alevlenmesi…)
    precheck: Mapped[dict | None] = mapped_column(JSONB, nullable=True)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )


class AitReaction(Base):
    """AİT dozuna bağlı yan etki kaydı.

    Lokal SLIT reaksiyonları WAO 2013 (Passalacqua) derecelendirmesiyle,
    sistemik reaksiyonlar WAO 2024 güncel derecelendirmesiyle sınıflanır.
    """

    __tablename__ = "ait_reactions"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()
    course_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("ait_courses.id", ondelete="SET NULL"), nullable=True
    )
    dose_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("ait_doses.id", ondelete="SET NULL"), nullable=True
    )
    occurred_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    onset_minutes: Mapped[int | None] = mapped_column(Integer, nullable=True)
    # local_slit | local_scit | large_local | systemic
    category: Mapped[str] = mapped_column(String(15), nullable=False)
    # Belirti kodları (app/core/ait_scoring.py SYMPTOM_CODES)
    symptoms: Mapped[list[str]] = mapped_column(JSONB, default=list, nullable=False)
    local_size_mm: Mapped[int | None] = mapped_column(Integer, nullable=True)
    # Lokal reaksiyon boyutu sınıfı: none | lt_2_5 | 2_5_to_10 | gt_10 (cm)
    local_size_class: Mapped[str | None] = mapped_column(String(12), nullable=True)
    duration_hours: Mapped[float | None] = mapped_column(Float, nullable=True)
    # Hastanın/hekimin işaretlediği önlemler
    led_to_discontinuation: Mapped[bool] = mapped_column(Boolean, default=False)
    treatments: Mapped[list[str]] = mapped_column(JSONB, default=list, nullable=False)
    # Hesaplanan dereceler (sunucuda; hekim düzeltebilir)
    wao_slit_grade: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    wao_systemic_grade: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    grade_confirmed_by_doctor: Mapped[bool] = mapped_column(Boolean, default=False)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )


class DiaryEntry(Base):
    """Günlük semptom–ilaç kaydı (EAACI CSMS + MASK-air VAS).

    dSS: 6 belirtinin (4 burun + 2 göz, her biri 0–3) ortalaması → 0–3
    dMS: 0 ilaç yok, 1 oral/topikal antihistaminik, 2 nazal steroid (±AH),
         3 oral steroid (±diğerleri) → 0–3
    CSMS = dSS + dMS → 0–6  (Pfaar ve ark., Allergy 2014)
    """

    __tablename__ = "diary_entries"
    __table_args__ = (UniqueConstraint("user_id", "entry_date", name="uq_diary_user_date"),)

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()
    entry_date: Mapped[date] = mapped_column(Date, nullable=False)

    nasal_obstruction: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    rhinorrhea: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    sneezing: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    nasal_itching: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    ocular_itching: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    ocular_watering: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    # Astım eşlik ediyorsa: öksürük/hışıltı/nefes darlığı (0–3), gece uyanma
    asthma_symptoms: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    # Astım: günlük kurtarıcı (SABA/ICS-formoterol) puf/inhalasyon sayısı
    reliever_puffs: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    # Atopik dermatit: son 24 saatte en şiddetli kaşıntı ve uyku kaybı (0–10 NRS)
    itch_nrs: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    sleep_loss_nrs: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    night_awakening: Mapped[bool | None] = mapped_column(Boolean, nullable=True)

    # Kullanılan semptomatik ilaç kodları: oral_ah, nasal_ah, eye_ah, incs, ocs, saba, ics…
    meds_used: Mapped[list[str]] = mapped_column(JSONB, default=list, nullable=False)

    # MASK-air VAS 0–100
    vas_global: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    vas_nose: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    vas_eyes: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    vas_asthma: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    vas_work: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)

    dss: Mapped[float | None] = mapped_column(Float, nullable=True)
    dms: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    csms: Mapped[float | None] = mapped_column(Float, nullable=True)

    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now(), onupdate=func.now()
    )


class QuestionnaireResponse(Base):
    """Herhangi bir ölçeğin (CARAT, VQLQ, RQLQ…) tek bir doldurulması."""

    __tablename__ = "questionnaire_responses"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()
    course_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("ait_courses.id", ondelete="SET NULL"), nullable=True
    )
    instrument: Mapped[str] = mapped_column(String(30), nullable=False, index=True)
    instrument_version: Mapped[str] = mapped_column(String(20), nullable=False)
    administered_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    # self | caregiver | child_with_caregiver
    respondent: Mapped[str] = mapped_column(String(25), default="self", nullable=False)
    answers: Mapped[dict] = mapped_column(JSONB, nullable=False)
    scores: Mapped[dict] = mapped_column(JSONB, nullable=False)
    # baseline | follow_up | season_peak | end_of_treatment
    timepoint: Mapped[str | None] = mapped_column(String(20), nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )


class StingEvent(Base):
    """Venom alerjisinde arazi sokması (tedavi etkinliğinin gerçek yaşam göstergesi)."""

    __tablename__ = "sting_events"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()
    course_id: Mapped[uuid.UUID | None] = mapped_column(
        UUID(as_uuid=True), ForeignKey("ait_courses.id", ondelete="SET NULL"), nullable=True
    )
    occurred_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), nullable=False)
    # honeybee | wasp | hornet | unknown
    insect: Mapped[str] = mapped_column(String(12), default="unknown", nullable=False)
    insect_certainty: Mapped[str | None] = mapped_column(String(10), nullable=True)
    body_site: Mapped[str | None] = mapped_column(String(60), nullable=True)
    # none | local | large_local | systemic
    reaction: Mapped[str] = mapped_column(String(12), nullable=False)
    symptoms: Mapped[list[str]] = mapped_column(JSONB, default=list, nullable=False)
    wao_systemic_grade: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    autoinjector_used: Mapped[bool] = mapped_column(Boolean, default=False)
    emergency_visit: Mapped[bool] = mapped_column(Boolean, default=False)
    hospitalized: Mapped[bool] = mapped_column(Boolean, default=False)
    notes: Mapped[str | None] = mapped_column(Text, nullable=True)
    created_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), server_default=func.now()
    )


class InstrumentText(Base, TimestampMixin):
    """Yönetim panelinden yüklenen, geçerliliği gösterilmiş Türkçe ölçek metni.

    items: [{"id": "q1", "text": "...", "domain": "nasal", "reverse": false}, ...]
    options: [{"value": 0, "label": "..."}, ...] (tüm maddeler için ortak)
    """

    __tablename__ = "instrument_texts"

    instrument: Mapped[str] = mapped_column(String(30), primary_key=True)
    language: Mapped[str] = mapped_column(String(5), primary_key=True, default="tr")
    title: Mapped[str] = mapped_column(String(200), nullable=False)
    instructions: Mapped[str | None] = mapped_column(Text, nullable=True)
    items: Mapped[list] = mapped_column(JSONB, nullable=False)
    options: Mapped[list | None] = mapped_column(JSONB, nullable=True)
    source_note: Mapped[str | None] = mapped_column(String(300), nullable=True)
    license_confirmed: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)
    is_enabled: Mapped[bool] = mapped_column(Boolean, default=False, nullable=False)


class ReminderLog(Base):
    """Sunucudan gönderilen hatırlatmaların kaydı (aynı hatırlatmayı tekrar göndermemek için)."""

    __tablename__ = "reminder_log"
    __table_args__ = (UniqueConstraint("user_id", "kind", "ref", "due_on", "attempt", name="uq_reminder_log"),)

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()
    kind: Mapped[str] = mapped_column(String(20), nullable=False)       # questionnaire
    ref: Mapped[str] = mapped_column(String(40), nullable=False)        # ölçek kodu
    due_on: Mapped[date] = mapped_column(Date, nullable=False)
    attempt: Mapped[int] = mapped_column(SmallInteger, default=1, nullable=False)
    sent_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class ReactionPhoto(Base):
    """Reaksiyon fotoğrafı (enjeksiyon yeri / cilt). Dosya diskte, kayıt burada."""

    __tablename__ = "reaction_photos"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()
    reaction_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("ait_reactions.id", ondelete="CASCADE"), index=True
    )
    path: Mapped[str] = mapped_column(String(300), nullable=False)
    content_type: Mapped[str] = mapped_column(String(40), nullable=False)
    size_bytes: Mapped[int] = mapped_column(Integer, nullable=False)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class ClinicalMeasurement(Base):
    """Solunum fonksiyonu ve biyobelirteçler (FEV1, FeNO, PEF…) — hasta ya da hekim girer."""

    __tablename__ = "clinical_measurements"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()
    measured_on: Mapped[date] = mapped_column(Date, nullable=False)
    # fev1_l | fev1_pct | fvc_l | fev1_fvc | pef | feno | blood_eos | total_ige
    kind: Mapped[str] = mapped_column(String(15), nullable=False)
    value: Mapped[float] = mapped_column(Float, nullable=False)
    source: Mapped[str] = mapped_column(String(10), default="patient", nullable=False)  # patient | clinic
    note: Mapped[str | None] = mapped_column(String(300), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())


class EducationVideo(Base):
    """Eğitim konusu için video bağlantısı (metin içerik uygulamada; video panelden atanır)."""

    __tablename__ = "education_videos"

    topic: Mapped[str] = mapped_column(String(40), primary_key=True)
    url: Mapped[str] = mapped_column(String(500), nullable=False)
    title: Mapped[str | None] = mapped_column(String(200), nullable=True)
    source: Mapped[str | None] = mapped_column(String(200), nullable=True)
    updated_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now(), onupdate=func.now())


class TreatmentPause(Base):
    """Tedaviye ara verme dönemi (başlangıç, bitiş, neden). Bitiş boşsa ara sürüyor."""

    __tablename__ = "treatment_pauses"

    id: Mapped[uuid.UUID] = _uuid_pk()
    user_id: Mapped[uuid.UUID] = _user_fk()
    course_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), ForeignKey("ait_courses.id", ondelete="CASCADE"), index=True
    )
    start_date: Mapped[date] = mapped_column(Date, nullable=False)
    end_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    planned_end_date: Mapped[date | None] = mapped_column(Date, nullable=True)
    reason: Mapped[str] = mapped_column(String(25), nullable=False)
    decided_by: Mapped[str | None] = mapped_column(String(10), nullable=True)   # doctor | patient
    note: Mapped[str | None] = mapped_column(String(500), nullable=True)
    resume_note: Mapped[str | None] = mapped_column(String(300), nullable=True)  # ör. devam dozu
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), server_default=func.now())
