"""Shared pytest fixtures — ephemeral SQLite DB + ASGI client."""
import os
import sys

# Force a sqlite-backed test DB. The model layer uses async, so we mount
# aiosqlite. This must happen before any app import so the engine picks up
# the right URL.
os.environ.setdefault("DATABASE_URL", "sqlite+aiosqlite:///:memory:")
os.environ.setdefault("JWT_SECRET_KEY", "test_jwt_secret_only_for_pytest")
os.environ.setdefault("APP_ENV", "test")

import pytest
import pytest_asyncio
from httpx import ASGITransport, AsyncClient

# Lazy app import so env vars apply.
from app.db.base import Base, engine  # noqa: E402
from app.main import app  # noqa: E402


@pytest_asyncio.fixture(scope="function", autouse=True)
async def _setup_db():
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)
        await conn.run_sync(Base.metadata.create_all)
    yield
    async with engine.begin() as conn:
        await conn.run_sync(Base.metadata.drop_all)


@pytest_asyncio.fixture
async def client():
    async with AsyncClient(transport=ASGITransport(app=app), base_url="http://test") as c:
        yield c


@pytest_asyncio.fixture
async def authed_client(client: AsyncClient) -> AsyncClient:
    """Register + login a baseline user, return client with bearer token."""
    r = await client.post("/api/v1/auth/register", json={
        "email": "ayse@test.com",
        "password": "Test1234!",
        "first_name": "Ayşe",
        "last_name": "Demir",
        "birth_date": "1992-03-14",
        "gender": "female",
        "city": "Istanbul",
        "language": "tr",
    })
    assert r.status_code == 201, r.text
    token = r.json()["access_token"]
    client.headers["Authorization"] = f"Bearer {token}"
    return client
