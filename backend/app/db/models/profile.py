from __future__ import annotations

import uuid
from datetime import date, datetime
from typing import TYPE_CHECKING

from sqlalchemy import Date, DateTime, Float, ForeignKey, Integer, SmallInteger, String
from sqlalchemy.dialects.postgresql import JSONB, UUID
from sqlalchemy.orm import Mapped, mapped_column, relationship

from app.db.base import Base

if TYPE_CHECKING:
    from app.db.models.user import User


class Profile(Base):
    __tablename__ = "profiles"

    id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True), primary_key=True, default=uuid.uuid4
    )
    user_id: Mapped[uuid.UUID] = mapped_column(
        UUID(as_uuid=True),
        ForeignKey("users.id", ondelete="CASCADE"),
        unique=True,
        nullable=False,
    )

    first_name: Mapped[str] = mapped_column(String(100), nullable=False)
    last_name: Mapped[str] = mapped_column(String(100), nullable=False)
    birth_date: Mapped[date] = mapped_column(Date, nullable=False)
    gender: Mapped[str | None] = mapped_column(String(10), nullable=True)
    city: Mapped[str | None] = mapped_column(String(100), nullable=True)
    # İl plaka kodu (1–81) + ilçe adı — çevre/polen verisi bunlardan
    # çözülen koordinatla çekilir. `city` il adının görüntülenen halidir.
    province_code: Mapped[int | None] = mapped_column(SmallInteger, nullable=True)
    district: Mapped[str | None] = mapped_column(String(100), nullable=True)
    diagnosis_year: Mapped[int | None] = mapped_column(Integer, nullable=True)
    # Klinik özet: tanılar (allergic_rhinitis | asthma | allergic_conjunctivitis |
    # atopic_dermatitis), kilo/boy
    diagnoses: Mapped[list[str]] = mapped_column(JSONB, default=list, server_default="[]", nullable=False)
    weight_kg: Mapped[float | None] = mapped_column(Float, nullable=True)
    height_cm: Mapped[float | None] = mapped_column(Float, nullable=True)
    anthropometry_date: Mapped[date | None] = mapped_column(Date, nullable=True)

    doctor_name: Mapped[str | None] = mapped_column(String(200), nullable=True)
    doctor_email: Mapped[str | None] = mapped_column(String(255), nullable=True)
    doctor_clinic: Mapped[str | None] = mapped_column(String(200), nullable=True)

    notification_drug_times: Mapped[list[str]] = mapped_column(
        JSONB, default=lambda: ["08:00", "21:00"]
    )
    # Günlük semptom-ilaç günlüğü hatırlatma saati ve haftalık anket günü
    notification_diary_time: Mapped[str] = mapped_column(String(5), default="20:00")
    notification_questionnaire_day: Mapped[str] = mapped_column(String(10), default="sunday")

    avatar_url: Mapped[str | None] = mapped_column(String(500), nullable=True)

    # Per-user timezone (IANA name, e.g. "Europe/Istanbul"). Used by the
    # per-minute reminder dispatcher so reminders fire at the user's local time.
    timezone: Mapped[str] = mapped_column(String(50), default="Europe/Istanbul")

    # "Uygulama tedavinin yerine geçmez" bilgilendirmesinin onay zamanı.
    disclaimer_accepted_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )

    # KVKK aydınlatma metni + açık rıza: onay zamanı ve onaylanan metnin sürümü.
    kvkk_accepted_at: Mapped[datetime | None] = mapped_column(
        DateTime(timezone=True), nullable=True
    )
    consent_version: Mapped[str | None] = mapped_column(String(20), nullable=True)

    user: Mapped["User"] = relationship(back_populates="profile")
