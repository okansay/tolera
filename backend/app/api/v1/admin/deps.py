"""Panel kimlik doğrulama yardımcıları ve denetim kaydı."""
from __future__ import annotations

import uuid
from datetime import datetime, timedelta, timezone
from typing import Any

from fastapi import Depends, HTTPException, Request, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from jose import JWTError, jwt
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.config import settings
from app.db.base import AsyncSessionLocal, get_db
from app.db.models.admin import AdminAudit, AdminUser

ADMIN_TOKEN_HOURS = 8
SETUP_TOKEN_MINUTES = 10

_bearer = HTTPBearer(auto_error=False)


def make_token(admin_id: uuid.UUID, kind: str = "admin", minutes: int | None = None) -> str:
    now = datetime.now(timezone.utc)
    exp = now + (timedelta(minutes=minutes) if minutes else timedelta(hours=ADMIN_TOKEN_HOURS))
    return jwt.encode(
        {"sub": str(admin_id), "type": kind, "iat": now, "exp": exp, "aud": "tolera-admin"},
        settings.jwt_secret_key,
        algorithm=settings.jwt_algorithm,
    )


def read_token(token: str, kind: str) -> uuid.UUID:
    try:
        p = jwt.decode(
            token, settings.jwt_secret_key, algorithms=[settings.jwt_algorithm], audience="tolera-admin"
        )
    except JWTError as e:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Oturum geçersiz ya da süresi doldu") from e
    if p.get("type") != kind:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Oturum geçersiz")
    return uuid.UUID(p["sub"])


def client_ip(request: Request) -> str | None:
    fwd = request.headers.get("x-forwarded-for")
    if fwd:
        return fwd.split(",")[0].strip()[:64]
    return request.client.host if request.client else None


async def _admin_from(token: str | None, db: AsyncSession) -> AdminUser:
    if not token:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Giriş gerekli")
    aid = read_token(token, "admin")
    admin = await db.get(AdminUser, aid)
    if admin is None or not admin.is_active:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, "Hesap etkin değil")
    return admin


async def current_admin_any(
    cred: HTTPAuthorizationCredentials | None = Depends(_bearer),
    db: AsyncSession = Depends(get_db),
) -> AdminUser:
    """Şifre değiştirme zorunluluğu olsa da geçer (yalnızca me / şifre değiştir)."""
    return await _admin_from(cred.credentials if cred else None, db)


async def current_admin(admin: AdminUser = Depends(current_admin_any)) -> AdminUser:
    if admin.must_change_password:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Önce geçici şifrenizi değiştirin")
    return admin


async def current_admin_or_query(
    request: Request,
    cred: HTTPAuthorizationCredentials | None = Depends(_bearer),
    db: AsyncSession = Depends(get_db),
) -> AdminUser:
    """İndirme bağlantıları için: başlık yoksa ?t= sorgu parametresi."""
    token = cred.credentials if cred else request.query_params.get("t")
    admin = await _admin_from(token, db)
    if admin.must_change_password:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Önce geçici şifrenizi değiştirin")
    return admin


async def require_super(admin: AdminUser = Depends(current_admin)) -> AdminUser:
    if not admin.is_super:
        raise HTTPException(status.HTTP_403_FORBIDDEN, "Bu işlem yalnızca süper admin içindir")
    return admin


def audit(
    db: AsyncSession,
    admin: AdminUser | None,
    action: str,
    request: Request | None = None,
    target_type: str | None = None,
    target_id: Any = None,
    **detail: Any,
) -> None:
    db.add(AdminAudit(
        admin_id=admin.id if admin else None,
        admin_email=admin.email if admin else detail.pop("email", None),
        action=action,
        target_type=target_type,
        target_id=str(target_id) if target_id is not None else None,
        detail=detail or None,
        ip=client_ip(request) if request else None,
    ))


async def audit_now(action: str, request: Request, email: str | None, **detail: Any) -> None:
    """İstek hatayla bitse bile kalıcı olması gereken kayıt (başarısız giriş)."""
    async with AsyncSessionLocal() as s:
        s.add(AdminAudit(action=action, admin_email=email, ip=client_ip(request), detail=detail or None))
        await s.commit()


async def failed_logins(db: AsyncSession, email: str, minutes: int = 15) -> int:
    since = datetime.now(timezone.utc) - timedelta(minutes=minutes)
    rows = await db.execute(
        select(AdminAudit.id).where(
            AdminAudit.action == "login_failed",
            AdminAudit.admin_email == email,
            AdminAudit.at >= since,
        )
    )
    return len(rows.all())
