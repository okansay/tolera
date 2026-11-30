import uuid
from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field, model_validator

from app.core import locations

from app.schemas.common import NormEmail


class ProfileOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    user_id: uuid.UUID
    first_name: str
    last_name: str
    birth_date: date
    gender: str | None
    city: str | None
    province_code: int | None = None
    district: str | None = None
    disclaimer_accepted_at: datetime | None = None
    kvkk_accepted_at: datetime | None = None
    consent_version: str | None = None
    diagnosis_year: int | None
    doctor_name: str | None
    doctor_email: str | None
    doctor_clinic: str | None
    notification_drug_times: list[str]
    notification_diary_time: str
    notification_questionnaire_day: str
    avatar_url: str | None


class ProfileUpdate(BaseModel):
    # Sınırlar DB sütunlarıyla aynı — aşılırsa 500 yerine anlaşılır 422.
    first_name: str | None = Field(default=None, min_length=1, max_length=100)
    last_name: str | None = Field(default=None, min_length=1, max_length=100)
    birth_date: date | None = None
    gender: str | None = Field(default=None, pattern="^(male|female|other)$")
    city: str | None = Field(default=None, max_length=100)
    province_code: int | None = Field(default=None, ge=1, le=81)
    district: str | None = Field(default=None, max_length=100)
    diagnosis_year: int | None = Field(default=None, ge=1900, le=2100)
    doctor_name: str | None = Field(default=None, max_length=200)
    doctor_email: NormEmail | None = None
    doctor_clinic: str | None = Field(default=None, max_length=200)
    notification_drug_times: list[str] | None = None
    notification_diary_time: str | None = Field(default=None, pattern=r"^\d{2}:\d{2}$")
    notification_questionnaire_day: str | None = Field(
        default=None,
        pattern="^(monday|tuesday|wednesday|thursday|friday|saturday|sunday)$",
    )

    @model_validator(mode="after")
    def _no_null_required(self) -> "ProfileUpdate":
        for f in ("birth_date", "first_name", "last_name"):
            if f in self.model_fields_set and getattr(self, f) is None:
                raise ValueError(f"{f} boş bırakılamaz")
        return self

    @model_validator(mode="after")
    def _location(self) -> "ProfileUpdate":
        if self.province_code is not None or self.district is not None:
            if not locations.is_valid(self.province_code, self.district):
                raise ValueError("Geçersiz il/ilçe seçimi")
            # Görünen şehir adı il adından türetilir
            self.city = locations.province_name(self.province_code)  # type: ignore[arg-type]
        return self
