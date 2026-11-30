"""Yönetim komutları.

    python -m app.cli create-superadmin --email ad@ornek.com --name "Ad Soyad"

Geçici şifre ekrana bir kez yazılır; ilk girişte şifre değiştirilmesi zorunludur.
"""
from __future__ import annotations

import argparse
import asyncio

from sqlalchemy import func, select

from app.core.security import hash_password
from app.db.base import AsyncSessionLocal
from app.db.models.admin import AdminUser


async def create_superadmin(email: str, name: str) -> None:
    from app.api.v1.admin.core import temp_password

    email = email.strip().lower()
    async with AsyncSessionLocal() as db:
        a = await db.scalar(select(AdminUser).where(func.lower(AdminUser.email) == email))
        pw = temp_password()
        if a is None:
            a = AdminUser(email=email, full_name=name, password_hash=hash_password(pw), is_super=True,
                          must_change_password=True)
            db.add(a)
            action = "oluşturuldu"
        else:
            a.is_super, a.is_active = True, True
            a.password_hash, a.must_change_password = hash_password(pw), True
            a.totp_enabled, a.totp_secret = False, None
            action = "süper admin yapıldı, şifre sıfırlandı"
        await db.commit()
    print(f"{email} {action}.\nGeçici şifre: {pw}")


def main() -> None:
    ap = argparse.ArgumentParser(prog="python -m app.cli")
    sub = ap.add_subparsers(dest="cmd", required=True)
    c = sub.add_parser("create-superadmin")
    c.add_argument("--email", required=True)
    c.add_argument("--name", required=True)
    args = ap.parse_args()
    if args.cmd == "create-superadmin":
        asyncio.run(create_superadmin(args.email, args.name))


if __name__ == "__main__":
    main()
