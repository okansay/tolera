import uuid
from datetime import date, datetime

from pydantic import BaseModel, ConfigDict, Field

from app.schemas.common import NormEmail

SECTIONS = ("summary", "timeline", "courses", "adherence", "diary", "reactions", "questionnaires", "stings", "medications")


class SendReportRequest(BaseModel):
    date_from: date
    date_to: date
    include: list[str] = Field(
        default_factory=lambda: list(SECTIONS)
    )
    doctor_email: NormEmail | None = None  # boşsa profildeki hekim e-postası
    doctor_name: str | None = Field(default=None, max_length=200)
    save_to_profile: bool = False
    note: str | None = Field(default=None, max_length=1000)


class ReportLogOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    sent_at: datetime
    doctor_email: str | None
    date_from: date | None
    date_to: date | None
    included_data: list[str] | None
    status: str | None
    channel: str | None = None


class SendReportResult(ReportLogOut):
    message: str
