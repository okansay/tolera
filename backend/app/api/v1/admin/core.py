"""Panel: giriş (e-posta + şifre; ilk girişte geçici şifre değiştirilir), şifre değiştirme, admin yönetimi, denetim kaydı."""

import secrets
import uuid
from datetime import datetime, timezone

from fastapi import APIRouter, Depends, HTTPException, Request, status
from pydantic import BaseModel, EmailStr, Field
from sqlalchemy import desc, func, select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core.security import hash_password, verify_password
from app.db.base import get_db
from app.db.models.admin import AdminAudit, AdminUser

from .deps import (
    audit,
    audit_now,
    current_admin,
    current_admin_any,
    failed_logins,
    make_token,
    require_super,
)

router = APIRouter()
MAX_FAILS = 5


class AdminOut(BaseModel):
    id: uuid.UUID
    email: str
    full_name: str
    is_super: bool
    is_active: bool
    totp_enabled: bool
    must_change_password: bool
    created_at: datetime | None = None
    last_login_at: datetime | None = None

    model_config = {"from_attributes": True}


class LoginRequest(BaseModel):
    email: EmailStr
    password: str = Field(max_length=200)
    code: str | None = Field(default=None, max_length=10)  # eski istemciler için; yok sayılır


class LoginResponse(BaseModel):
    status: str  # ok
    token: str | None = None
    admin: AdminOut | None = None


def _ok(admin: AdminUser) -> LoginResponse:
    return LoginResponse(status="ok", token=make_token(admin.id), admin=AdminOut.model_validate(admin))


@router.post("/auth/login", response_model=LoginResponse)
async def login(payload: LoginRequest, request: Request, db: AsyncSession = Depends(get_db)) -> LoginResponse:
    email = payload.email.lower()
    if await failed_logins(db, email) >= MAX_FAILS:
        raise HTTPException(
            status.HTTP_429_TOO_MANY_REQUESTS, "Çok fazla hatalı deneme. 15 dakika sonra tekrar deneyin."
        )
    admin = await db.scalar(select(AdminUser).where(func.lower(AdminUser.email) == email))
    if admin is None or not admin.is_active or not verify_password(payload.password, admin.password_hash):
        await audit_now("login_failed", request, email, reason="password")
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "E-posta ya da şifre hatalı")
    admin.last_login_at = datetime.now(timezone.utc)
    audit(db, admin, "login", request)
    return _ok(admin)


@router.get("/auth/me", response_model=AdminOut)
async def me(admin: AdminUser = Depends(current_admin_any)) -> AdminUser:
    return admin


class ChangePassword(BaseModel):
    current_password: str = Field(max_length=200)
    new_password: str = Field(min_length=10, max_length=128)


@router.post("/auth/change-password", response_model=AdminOut)
async def change_password(
    payload: ChangePassword,
    request: Request,
    admin: AdminUser = Depends(current_admin_any),
    db: AsyncSession = Depends(get_db),
) -> AdminUser:
    if not verify_password(payload.current_password, admin.password_hash):
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Mevcut şifre hatalı")
    if payload.new_password == payload.current_password:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Yeni şifre eskisiyle aynı olamaz")
    admin.password_hash = hash_password(payload.new_password)
    admin.must_change_password = False
    audit(db, admin, "password_changed", request)
    return admin


# ── Admin yönetimi (ekleme / silme / sıfırlama yalnızca süper admin) ─────


def temp_password() -> str:
    alphabet = "ABCDEFGHJKMNPQRSTUVWXYZabcdefghjkmnpqrstuvwxyz23456789"
    return "-".join("".join(secrets.choice(alphabet) for _ in range(4)) for _ in range(3))


class AdminCreate(BaseModel):
    email: EmailStr
    full_name: str = Field(min_length=2, max_length=200)
    is_super: bool = False


class AdminCreated(BaseModel):
    admin: AdminOut
    temp_password: str


@router.get("/admins", response_model=list[AdminOut])
async def list_admins(_: AdminUser = Depends(current_admin), db: AsyncSession = Depends(get_db)):
    return list((await db.execute(select(AdminUser).order_by(AdminUser.created_at))).scalars())


@router.post("/admins", response_model=AdminCreated, status_code=201)
async def create_admin(
    payload: AdminCreate,
    request: Request,
    me_: AdminUser = Depends(require_super),
    db: AsyncSession = Depends(get_db),
) -> AdminCreated:
    email = payload.email.lower()
    if await db.scalar(select(AdminUser).where(func.lower(AdminUser.email) == email)):
        raise HTTPException(status.HTTP_409_CONFLICT, "Bu e-posta ile bir panel kullanıcısı zaten var")
    pw = temp_password()
    a = AdminUser(
        email=email,
        full_name=payload.full_name.strip(),
        password_hash=hash_password(pw),
        is_super=payload.is_super,
        must_change_password=True,
    )
    db.add(a)
    await db.flush()
    await db.refresh(a)
    audit(db, me_, "admin_created", request, "admin", a.id, email=email, is_super=payload.is_super)
    return AdminCreated(admin=AdminOut.model_validate(a), temp_password=pw)


async def _supers(db: AsyncSession) -> int:
    return (
        await db.scalar(
            select(func.count())
            .select_from(AdminUser)
            .where(AdminUser.is_super.is_(True), AdminUser.is_active.is_(True))
        )
        or 0
    )


@router.delete("/admins/{admin_id}", status_code=204)
async def delete_admin(
    admin_id: uuid.UUID,
    request: Request,
    me_: AdminUser = Depends(require_super),
    db: AsyncSession = Depends(get_db),
) -> None:
    a = await db.get(AdminUser, admin_id)
    if a is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Kullanıcı bulunamadı")
    if a.id == me_.id:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Kendinizi silemezsiniz")
    if a.is_super and await _supers(db) <= 1:
        raise HTTPException(status.HTTP_400_BAD_REQUEST, "Son süper admin silinemez")
    audit(db, me_, "admin_deleted", request, "admin", a.id, deleted_email=a.email)
    await db.delete(a)


@router.post("/admins/{admin_id}/reset", response_model=AdminCreated)
async def reset_admin(
    admin_id: uuid.UUID,
    request: Request,
    me_: AdminUser = Depends(require_super),
    db: AsyncSession = Depends(get_db),
) -> AdminCreated:
    """Geçici şifre üret; kullanıcı ilk girişte kendi şifresini belirler."""
    a = await db.get(AdminUser, admin_id)
    if a is None:
        raise HTTPException(status.HTTP_404_NOT_FOUND, "Kullanıcı bulunamadı")
    pw = temp_password()
    a.password_hash = hash_password(pw)
    a.must_change_password = True
    a.totp_enabled = False
    a.totp_secret = None
    audit(db, me_, "admin_reset", request, "admin", a.id, reset_email=a.email)
    return AdminCreated(admin=AdminOut.model_validate(a), temp_password=pw)


class AuditOut(BaseModel):
    at: datetime
    admin_email: str | None
    action: str
    target_type: str | None
    target_id: str | None
    detail: dict | None
    ip: str | None

    model_config = {"from_attributes": True}


@router.get("/audit", response_model=list[AuditOut])
async def list_audit(
    limit: int = 300,
    action: str | None = None,
    _: AdminUser = Depends(current_admin),
    db: AsyncSession = Depends(get_db),
):
    q = select(AdminAudit).order_by(desc(AdminAudit.at)).limit(min(max(limit, 1), 2000))
    if action:
        q = q.where(AdminAudit.action == action)
    return list((await db.execute(q)).scalars())
