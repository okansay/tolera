"""Kayıt/giriş sağlamlaştırma: e-posta harf duyarsızlığı, uzunluk sınırları."""
import pytest
from httpx import AsyncClient

BASE = {
    "password": "Sifre1234",
    "first_name": "Okan",
    "last_name": "Dolu",
    "birth_date": "2015-05-01",
    "gender": "male",
    "language": "tr",
}


@pytest.mark.asyncio
async def test_email_is_normalized_and_case_insensitive(client: AsyncClient) -> None:
    r = await client.post("/api/v1/auth/register", json={**BASE, "email": "  Okan.Test@Gmail.COM "})
    assert r.status_code == 201, r.text

    # Aynı adres farklı harflerle → ikinci hesap açılmaz
    r = await client.post("/api/v1/auth/register", json={**BASE, "email": "okan.test@gmail.com"})
    assert r.status_code == 409
    assert "zaten kayıtlı" in r.json()["detail"]

    # Giriş harf/boşluk duyarsız
    for e in ["okan.test@gmail.com", "OKAN.TEST@GMAIL.COM", " Okan.Test@gmail.com "]:
        r = await client.post("/api/v1/auth/login", json={"email": e, "password": "Sifre1234"})
        assert r.status_code == 200, (e, r.text)

    r = await client.post("/api/v1/auth/login", json={"email": "okan.test@gmail.com", "password": "yanlis123"})
    assert r.status_code == 401


@pytest.mark.asyncio
async def test_legacy_mixed_case_duplicates_can_still_log_in(client: AsyncClient) -> None:
    """Düzeltmeden önce açılmış 'Ali@x.com' ve 'ali@x.com' hesapları 500 vermeden giriş yapabilmeli."""
    from app.core.security import hash_password
    from app.db.base import AsyncSessionLocal
    from app.db.models.user import User

    async with AsyncSessionLocal() as db:
        db.add(User(email="Ali@x.com", password_hash=hash_password("BirinciSifre1"), role="patient"))
        db.add(User(email="ali@x.com", password_hash=hash_password("IkinciSifre22"), role="patient"))
        await db.commit()

    r1 = await client.post("/api/v1/auth/login", json={"email": "ali@x.com", "password": "BirinciSifre1"})
    r2 = await client.post("/api/v1/auth/login", json={"email": "ALI@x.com", "password": "IkinciSifre22"})
    assert r1.status_code == 200 and r2.status_code == 200
    r = await client.post("/api/v1/auth/forgot-password", json={"email": "ali@X.com"})
    assert r.status_code == 200


@pytest.mark.asyncio
async def test_overlong_fields_return_422_not_500(client: AsyncClient) -> None:
    for field, value in [
        ("city", "İ" * 101),
        ("doctor_name", "D" * 201),
        ("doctor_clinic", "K" * 201),
        ("first_name", "A" * 101),
    ]:
        r = await client.post(
            "/api/v1/auth/register",
            json={**BASE, "email": f"{field}@ornek.com", field: value},
        )
        assert r.status_code == 422, (field, r.status_code, r.text[:200])
        assert r.json()["detail"][0]["loc"][-1] == field
