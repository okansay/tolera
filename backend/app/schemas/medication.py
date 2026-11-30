import uuid
from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field

from app.core.medication_labels import (
    DEVICE_PATTERN,
    FREQUENCY_PATTERN,
    REMINDER_PATTERN,
    SPACER_PATTERN,
    USAGE_PATTERN,
)


class MedicationBase(BaseModel):
    name: str = Field(min_length=1, max_length=200)
    type: str = Field(pattern="^(controller|reliever|preventer|biologic)$")
    device_type: str | None = Field(default=None, pattern=DEVICE_PATTERN)
    spacer: str | None = Field(default=None, pattern=SPACER_PATTERN)
    usage: str | None = Field(default=None, pattern=USAGE_PATTERN)
    dose: str | None = Field(default=None, max_length=100)
    dose_count: int | None = Field(default=None, ge=1, le=50)
    pack_size: int | None = Field(default=None, ge=1, le=1000)
    doses_remaining: int | None = Field(default=None, ge=0, le=1000)
    reminder_style: str | None = Field(default=None, pattern=REMINDER_PATTERN)
    frequency: str | None = Field(default=None, pattern=FREQUENCY_PATTERN)
    times: list[str] | None = None
    start_date: date | None = None
    end_date: date | None = None
    notes: str | None = Field(default=None, max_length=2000)


class MedicationCreate(MedicationBase):
    pass


class MedicationUpdate(BaseModel):
    name: str | None = Field(default=None, min_length=1, max_length=200)
    type: str | None = Field(default=None, pattern="^(controller|reliever|preventer|biologic)$")
    device_type: str | None = Field(default=None, pattern=DEVICE_PATTERN)
    spacer: str | None = Field(default=None, pattern=SPACER_PATTERN)
    usage: str | None = Field(default=None, pattern=USAGE_PATTERN)
    dose: str | None = Field(default=None, max_length=100)
    dose_count: int | None = Field(default=None, ge=1, le=50)
    pack_size: int | None = Field(default=None, ge=1, le=1000)
    doses_remaining: int | None = Field(default=None, ge=0, le=1000)
    reminder_style: str | None = Field(default=None, pattern=REMINDER_PATTERN)
    frequency: str | None = Field(default=None, pattern=FREQUENCY_PATTERN)
    times: list[str] | None = None
    start_date: date | None = None
    end_date: date | None = None
    notes: str | None = Field(default=None, max_length=2000)
    is_active: bool | None = None


class MedicationOut(MedicationBase):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    is_active: bool
    created_at: datetime
    # Stok tahmini (sunucuda hesaplanır)
    daily_use: float | None = None
    days_left: float | None = None
    low_stock: bool = False


class MedicationLogOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    medication_id: uuid.UUID
    scheduled_time: datetime
    taken_at: datetime | None
    status: str
    notes: str | None


class TakeRequest(BaseModel):
    scheduled_time: datetime
    notes: str | None = None


class MarkRequest(BaseModel):
    scheduled_time: datetime
    status: str = Field(pattern="^(taken|skipped)$")


class RelieverUseRequest(BaseModel):
    amount: int = Field(ge=1, le=20)
    used_at: datetime | None = None


class RefillRequest(BaseModel):
    doses_remaining: int | None = Field(default=None, ge=0, le=1000)


class AdherenceResponse(BaseModel):
    period_days: int
    taken: int
    skipped: int
    pending: int
    adherence_pct: float
