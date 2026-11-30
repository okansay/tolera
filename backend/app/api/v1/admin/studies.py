"""Panel: çalışmalar ve takip numaraları."""

import uuid
from datetime import datetime

from fastapi import APIRouter, Depends, HTTPException, Request, status
from fastapi.responses import StreamingResponse
from pydantic import BaseModel, Field
from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.study_codes import PREFIX_RX, make_code
from app.db.base import get_db
from app.db.models.admin import AdminUser
from app.db.models.profile import Profile
from app.db.models.research import Study, StudyCode

from .deps import audit, current_admin, current_admin_or_query

router = APIRouter()


class StudyIn(BaseModel):
    prefix: str = Field(min_length=2, max_length=8)
    name: str = Field(min_length=2, max_length=200)
    description: str | None = Field(default=None, max_length=2000)


class StudyPatch(BaseModel):
    name: str | None = Field(default=None, min_length=2, max_length=200)
    description: str | None = Field(default=None, max_length=2000)
    is_active: bool | None = None


class StudyOut(BaseModel):
    id: uuid.UUID
    prefix: str
    name: str
    description: str | None
    is_active: bool
    created_at: datetime | None
    codes_total: int = 0
    codes_assigned: int = 0
    codes_withdrawn: int = 0


async def _counts(db: AsyncSession, study_id: uuid.UUID) -> tuple[int, int, int]:
    total = await db.scalar(select(func.count()).where(StudyCode.study_id == study_id)) or 0
    assigned = await db.scalar(
        select(func.count()).where(StudyCode.study_id == study_id, StudyCode.user_id.is_not(None),
                                   StudyCode.withdrawn_at.is_(None))
    ) or 0
    withdrawn = await db.scalar(
        select(func.count()).where(StudyCode.study_id == study_id, StudyCode.withdrawn_at.is_not(None))
    ) or 0
    return total, assigned, withdrawn


async def _out(db: AsyncSession, s: Study) -> StudyOut:
    t, a, w = await _counts(db, s.id)
    return StudyOut(id=s.id, prefix=s.prefix, name=s.name, description=s.description,
                    is_active=s.is_active, created_at=s.created_at,
                    codes_total=t, codes_assigned=a, codes_withdrawn=w)


@router.get("/studies", response_model=list[StudyOut])
async def list_studies(_: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db)):
    rows = (await db.execute(select(Study).order_by(Study.created_at.desc()))).scalars().all()
    return [await _out(db, s) for s in rows]


@router.post("/studies", response_model=StudyOut, status_code=201)
async def create_study(
    payload: StudyIn, request: Request,
    admin: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db),
) -> StudyOut:
    prefix = payload.prefix.strip().upper()
    if not PREFIX_RX.match(prefix):
        raise HTTPException(status.HTTP_422_UNPROCESSABLE_ENTITY, "Kısaltma 2–8 harf olmalı (örn. NFS)")
    if await db.scalar(select(Study).where(Study.prefix == prefix)):
        raise HTTPException(status.HTTP_409_CONFLICT, "Bu kısaltmayla bir çalışma zaten var")
    s = Study(prefix=prefix, name=payload.name.strip(), description=payload.description, created_by=admin.id)
    db.add(s)
    await db.flush()
    await db.refresh(s)
    audit(db, admin, "study_created", request, "study", s.id, prefix=prefix, name=s.name)
    return await _out(db, s)


@router.patch("/studies/{study_id}", response_model=StudyOut)
async def update_study(
    study_id: uuid.UUID, payload: StudyPatch, request: Request,
    admin: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db),
) -> StudyOut:
    s = await db.get(Study, study_id)
    if s is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Çalışma bulunamadı")
    for k, v in payload.model_dump(exclude_unset=True).items():
        setattr(s, k, v)
    audit(db, admin, "study_updated", request, "study", s.id, **payload.model_dump(exclude_unset=True))
    await db.flush()
    return await _out(db, s)


class GenerateIn(BaseModel):
    count: int = Field(ge=1, le=500)
    note: str | None = Field(default=None, max_length=200)


class CodeOut(BaseModel):
    id: uuid.UUID
    code: str
    seq: int
    note: str | None
    user_id: uuid.UUID | None
    patient_name: str | None = None
    assigned_at: datetime | None
    withdrawn_at: datetime | None
    status: str  # free | active | withdrawn


def _code_out(c: StudyCode, name: str | None) -> CodeOut:
    st = "withdrawn" if c.withdrawn_at else ("active" if c.user_id else "free")
    return CodeOut(id=c.id, code=c.code, seq=c.seq, note=c.note, user_id=c.user_id, patient_name=name,
                   assigned_at=c.assigned_at, withdrawn_at=c.withdrawn_at, status=st)


async def _codes(db: AsyncSession, study_id: uuid.UUID) -> list[CodeOut]:
    rows = (
        await db.execute(
            select(StudyCode, Profile.first_name, Profile.last_name)
            .outerjoin(Profile, Profile.user_id == StudyCode.user_id)
            .where(StudyCode.study_id == study_id)
            .order_by(StudyCode.seq)
        )
    ).all()
    return [_code_out(c, f"{fn} {ln}" if fn else None) for c, fn, ln in rows]


@router.post("/studies/{study_id}/codes", response_model=list[CodeOut], status_code=201)
async def generate_codes(
    study_id: uuid.UUID, payload: GenerateIn, request: Request,
    admin: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db),
) -> list[CodeOut]:
    s = await db.get(Study, study_id)
    if s is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Çalışma bulunamadı")
    last = await db.scalar(select(func.max(StudyCode.seq)).where(StudyCode.study_id == study_id)) or 0
    new = [
        StudyCode(study_id=s.id, seq=last + i, code=make_code(s.prefix, last + i), note=payload.note)
        for i in range(1, payload.count + 1)
    ]
    db.add_all(new)
    await db.flush()
    audit(db, admin, "codes_generated", request, "study", s.id, count=payload.count,
          first=new[0].code, last=new[-1].code)
    return [_code_out(c, None) for c in new]


@router.get("/studies/{study_id}/codes", response_model=list[CodeOut])
async def list_codes(study_id: uuid.UUID, _: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db)):
    return await _codes(db, study_id)


class CodePatch(BaseModel):
    note: str | None = Field(default=None, max_length=200)


@router.patch("/codes/{code_id}", response_model=CodeOut)
async def update_code(
    code_id: uuid.UUID, payload: CodePatch, request: Request,
    admin: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db),
) -> CodeOut:
    c = await db.get(StudyCode, code_id)
    if c is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Numara bulunamadı")
    c.note = payload.note
    audit(db, admin, "code_note", request, "code", c.code)
    return _code_out(c, None)


@router.post("/codes/{code_id}/release", response_model=CodeOut)
async def release_code(
    code_id: uuid.UUID, request: Request,
    admin: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db),
) -> CodeOut:
    """Yanlış eşleşmeyi geri al: numara boşa çıkar (hasta verisi silinmez)."""
    c = await db.get(StudyCode, code_id)
    if c is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Numara bulunamadı")
    audit(db, admin, "code_released", request, "code", c.code, user_id=str(c.user_id) if c.user_id else None)
    c.user_id = None
    c.assigned_at = None
    c.withdrawn_at = None
    return _code_out(c, None)


@router.delete("/codes/{code_id}", status_code=204)
async def delete_code(
    code_id: uuid.UUID, request: Request,
    admin: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db),
) -> None:
    c = await db.get(StudyCode, code_id)
    if c is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Numara bulunamadı")
    if c.user_id is not None or c.assigned_at is not None:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Eşleşmiş numara silinemez; önce boşa çıkarın")
    audit(db, admin, "code_deleted", request, "code", c.code)
    await db.delete(c)


@router.get("/studies/{study_id}/codes.xlsx")
async def codes_xlsx(
    study_id: uuid.UUID, request: Request,
    admin: AdminUser = Depends(current_admin_or_query), db: AsyncSession = Depends(get_db),
) -> StreamingResponse:
    from app.services.admin_export import workbook_response

    s = await db.get(Study, study_id)
    if s is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Çalışma bulunamadı")
    rows = await _codes(db, study_id)
    label = {"free": "Boş", "active": "Katılımcı", "withdrawn": "Ayrıldı"}
    sheet = (
        ["Takip No", "Durum", "Hasta", "Eşleşme", "Ayrılma", "Not"],
        [[r.code, label[r.status], r.patient_name, r.assigned_at, r.withdrawn_at, r.note] for r in rows],
    )
    audit(db, admin, "export", request, "study", s.id, kind="codes")
    return workbook_response({"Takip numaraları": sheet}, f"takip-no-{s.prefix}.xlsx")
