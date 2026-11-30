from datetime import date

from pydantic import BaseModel, Field, model_validator

from app.core import locations

from app.schemas.common import NormEmail


class RegisterRequest(BaseModel):
    # Uzunluk sınırları DB sütunlarıyla aynı: aşılırsa 500 yerine 422 dönsün.
    email: NormEmail
    password: str = Field(min_length=8, max_length=128)
    role: str = Field(default="patient", pattern="^(patient|parent)$")
    first_name: str = Field(min_length=1, max_length=100)
    last_name: str = Field(min_length=1, max_length=100)
    birth_date: date
    gender: str | None = Field(default=None, pattern="^(male|female|other)$")
    city: str | None = Field(default=None, max_length=100)
    province_code: int | None = Field(default=None, ge=1, le=81)
    district: str | None = Field(default=None, max_length=100)
    diagnosis_year: int | None = Field(default=None, ge=1900, le=2100)
    doctor_name: str | None = Field(default=None, max_length=200)
    doctor_email: NormEmail | None = None
    doctor_clinic: str | None = Field(default=None, max_length=200)
    language: str = Field(default="tr", pattern="^(tr|en)$")
    # "Uygulama tedavinin yerine geçmez" bilgilendirmesi kabul edildi mi
    medical_disclaimer_accepted: bool = False
    # KVKK aydınlatma metni okundu + sağlık verisi için açık rıza
    kvkk_accepted: bool = False
    # Onaylanan metinlerin sürümü (uygulamadaki metinle birlikte değişir)
    consent_version: str | None = Field(default=None, max_length=20)
    # Araştırma takip numarası (isteğe bağlı; panelden üretilir)
    study_code: str | None = Field(default=None, max_length=40)

    @model_validator(mode="after")
    def _location(self) -> "RegisterRequest":
        if self.province_code is not None or self.district is not None:
            if not locations.is_valid(self.province_code, self.district):
                raise ValueError("Geçersiz il/ilçe seçimi")
            self.city = locations.province_name(self.province_code)  # type: ignore[arg-type]
        return self


class LoginRequest(BaseModel):
    email: NormEmail
    password: str


class TokenResponse(BaseModel):
    access_token: str
    refresh_token: str
    token_type: str = "bearer"


class RefreshRequest(BaseModel):
    refresh_token: str
