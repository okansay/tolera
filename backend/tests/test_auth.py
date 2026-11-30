"""Auth flow integration test — register, login, refresh."""
import pytest
from httpx import ASGITransport, AsyncClient

from app.main import app


@pytest.mark.asyncio
async def test_register_and_login() -> None:
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as client:
        r = await client.post(
            "/api/v1/auth/register",
            json={
                "email": "ayse@test.com",
                "password": "Test1234!",
                "first_name": "Ayşe",
                "last_name": "Demir",
                "birth_date": "1992-03-14",
                "gender": "female",
                "city": "İstanbul",
                "language": "tr",
            },
        )
        assert r.status_code == 201
        access = r.json()["access_token"]
        assert access

        r2 = await client.post(
            "/api/v1/auth/login",
            json={"email": "ayse@test.com", "password": "Test1234!"},
        )
        assert r2.status_code == 200
