import uuid
from datetime import date

from pydantic import BaseModel, ConfigDict, EmailStr, Field


class ChildCreate(BaseModel):
    first_name: str = Field(min_length=1, max_length=100)
    last_name: str = Field(min_length=1, max_length=100)
    birth_date: date
    gender: str | None = None
    diagnosis_year: int | None = None


class ChildOut(BaseModel):
    model_config = ConfigDict(from_attributes=True)
    id: uuid.UUID
    user_id: uuid.UUID
    first_name: str
    last_name: str
    birth_date: date
    gender: str | None
