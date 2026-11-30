"""KVKK onayı kayıtta saklanır; profilde tüm alanlar güncellenebilir."""
import pytest
from httpx import AsyncClient


@pytest.mark.asyncio
async def test_kvkk_and_full_profile_edit(client: AsyncClient) -> None:
    r = await client.post("/api/v1/auth/register", json={
        "email": "k@ornek.com", "password": "Sifre1234", "first_name": "Ece", "last_name": "Kaya",
        "birth_date": "2016-05-01", "gender": "male", "medical_disclaimer_accepted": True,
        "kvkk_accepted": True, "consent_version": "2026-10-21"})
    assert r.status_code == 201, r.text
    h = {"Authorization": f"Bearer {r.json()['access_token']}"}
    p = (await client.get("/api/v1/profile/", headers=h)).json()
    assert p["kvkk_accepted_at"] and p["consent_version"] == "2026-10-21"

    r = await client.put("/api/v1/profile/", headers=h, json={
        "first_name": "Elif", "last_name": "Kara", "birth_date": "2015-03-02", "gender": "female",
        "province_code": 34, "district": "Kadıköy", "diagnosis_year": 2020,
        "notification_diary_time": "21:30"})
    assert r.status_code == 200, r.text
    p = r.json()
    assert (p["first_name"], p["birth_date"], p["gender"], p["city"], p["notification_diary_time"], p["diagnosis_year"]) == (
        "Elif", "2015-03-02", "female", "İstanbul", "21:30", 2020)
    bad = await client.put("/api/v1/profile/", headers=h, json={"birth_date": None})
    assert bad.status_code == 422


@pytest.mark.asyncio
async def test_account_deletion_removes_child_profiles(client: AsyncClient) -> None:
    r = await client.post("/api/v1/auth/register", json={
        "email": "veli@ornek.com", "password": "Sifre1234", "first_name": "Veli", "last_name": "Bir",
        "birth_date": "1985-01-01", "role": "parent", "medical_disclaimer_accepted": True, "kvkk_accepted": True})
    h = {"Authorization": f"Bearer {r.json()['access_token']}"}
    c = await client.post("/api/v1/profile/children/", headers=h, json={
        "first_name": "Can", "last_name": "Bir", "birth_date": "2016-01-01"})
    assert c.status_code == 201, c.text
    d = await client.post("/api/v1/auth/delete-account-immediate",
                          json={"email": "veli@ornek.com", "password": "Sifre1234"})
    assert d.status_code == 200, d.text
    from sqlalchemy import func, select

    from app.db.base import AsyncSessionLocal
    from app.db.models.user import User
    async with AsyncSessionLocal() as db:
        n = await db.scalar(select(func.count()).select_from(User).where(User.email.like("child+%")))
    assert n == 0


@pytest.mark.asyncio
async def test_reconsent_for_existing_account(authed_client: AsyncClient) -> None:
    p = (await authed_client.get("/api/v1/profile/")).json()
    assert p["consent_version"] is None
    bad = await authed_client.post("/api/v1/profile/consent", json={"kvkk": True, "disclaimer": False, "version": "x"})
    assert bad.status_code == 422
    r = await authed_client.post("/api/v1/profile/consent", json={"kvkk": True, "disclaimer": True, "version": "2026-10-21"})
    assert r.status_code == 200 and r.json()["consent_version"] == "2026-10-21" and r.json()["kvkk_accepted_at"]
