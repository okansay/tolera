"""Medication CRUD + adherence percentage."""
from datetime import datetime, timezone

import pytest
from httpx import AsyncClient


@pytest.mark.asyncio
async def test_medication_crud(authed_client: AsyncClient) -> None:
    # Create
    r = await authed_client.post("/api/v1/medications/", json={
        "name": "Symbicort",
        "type": "controller",
        "device_type": "DPI",
        "dose": "2 puf",
        "frequency": "twice_daily",
        "times": ["08:00", "21:00"],
    })
    assert r.status_code == 201, r.text
    med_id = r.json()["id"]

    # List
    r = await authed_client.get("/api/v1/medications/")
    assert r.status_code == 200
    assert len(r.json()) == 1
    assert r.json()[0]["name"] == "Symbicort"

    # Get
    r = await authed_client.get(f"/api/v1/medications/{med_id}")
    assert r.status_code == 200

    # Update
    r = await authed_client.put(f"/api/v1/medications/{med_id}", json={"dose": "4 puf"})
    assert r.status_code == 200
    assert r.json()["dose"] == "4 puf"

    # Soft delete
    r = await authed_client.delete(f"/api/v1/medications/{med_id}")
    assert r.status_code == 204

    # List should be empty (is_active=false filter)
    r = await authed_client.get("/api/v1/medications/")
    assert r.json() == []


@pytest.mark.asyncio
async def test_take_skip_and_adherence(authed_client: AsyncClient) -> None:
    r = await authed_client.post("/api/v1/medications/", json={
        "name": "Ventolin",
        "type": "reliever",
        "device_type": "MDI",
        "dose": "2 puf",
    })
    med_id = r.json()["id"]

    now = datetime.now(timezone.utc).isoformat()
    # 2 taken
    for _ in range(2):
        r = await authed_client.post(
            f"/api/v1/medications/{med_id}/take",
            json={"scheduled_time": now},
        )
        assert r.status_code == 201

    # 1 skipped
    r = await authed_client.post(
        f"/api/v1/medications/{med_id}/skip",
        json={"scheduled_time": now},
    )
    assert r.status_code == 201

    r = await authed_client.get("/api/v1/medications/adherence/")
    assert r.status_code == 200
    body = r.json()
    assert body["taken"] == 2
    assert body["skipped"] == 1
    # 2 / (2+1) = 66.7%
    assert abs(body["adherence_pct"] - 66.7) < 0.1


@pytest.mark.asyncio
async def test_medication_device_spacer_and_interval(authed_client: AsyncClient) -> None:
    r = await authed_client.post("/api/v1/medications/", json={
        "name": "Flixotide İnhaler",
        "type": "controller",
        "device_type": "pmdi",
        "spacer": "mask",
        "dose": "2 puf",
        "frequency": "twice_daily",
        "times": ["08:00", "20:00"],
    })
    assert r.status_code == 201, r.text
    assert r.json()["spacer"] == "mask" and r.json()["device_type"] == "pmdi"

    r = await authed_client.post("/api/v1/medications/", json={
        "name": "Dupixent", "type": "biologic", "device_type": "injection",
        "dose": "1 doz", "frequency": "every_2_weeks", "times": ["10:00"],
        "start_date": "2026-10-20",
    })
    assert r.status_code == 201, r.text

    bad = await authed_client.post("/api/v1/medications/", json={
        "name": "X", "type": "controller", "device_type": "roket", "spacer": "mask",
    })
    assert bad.status_code == 422
    bad = await authed_client.post("/api/v1/medications/", json={
        "name": "X", "type": "controller", "frequency": "sometimes",
    })
    assert bad.status_code == 422

    # PDF rapor ilaç tablosu yeni alanlarla üretilebiliyor
    from datetime import date, timedelta
    today = date.today()
    r = await authed_client.get("/api/v1/reports/preview", params={
        "date_from": (today - timedelta(days=30)).isoformat(),
        "date_to": today.isoformat(),
    })
    assert r.status_code == 200, r.text
    assert r.content[:4] == b"%PDF"


@pytest.mark.asyncio
async def test_stock_tracking_mart_and_ownership(authed_client: AsyncClient, client: AsyncClient) -> None:
    from datetime import datetime, timezone
    r = await authed_client.post("/api/v1/medications/", json={
        "name": "Symbicort Turbuhaler", "type": "controller", "device_type": "turbuhaler",
        "usage": "both", "dose": "1 inhalasyon", "dose_count": 1, "pack_size": 60,
        "frequency": "twice_daily", "times": ["08:00", "20:00"], "reminder_style": "alarm",
    })
    assert r.status_code == 201, r.text
    m = r.json()
    assert m["doses_remaining"] == 60 and m["usage"] == "both" and m["type"] == "controller"
    assert m["daily_use"] == 2.0 and m["days_left"] == 30.0 and m["low_stock"] is False
    mid = m["id"]

    t = datetime(2026, 10, 14, 5, 0, tzinfo=timezone.utc).isoformat()
    r = await authed_client.post(f"/api/v1/medications/{mid}/mark", json={"scheduled_time": t, "status": "taken"})
    assert r.json()["doses_remaining"] == 59
    r = await authed_client.post(f"/api/v1/medications/{mid}/mark", json={"scheduled_time": t, "status": "taken"})
    assert r.json()["doses_remaining"] == 59  # idempotent
    r = await authed_client.post(f"/api/v1/medications/{mid}/mark", json={"scheduled_time": t, "status": "skipped"})
    assert r.json()["doses_remaining"] == 60  # geri geldi

    # Toggle → düşer, tekrar → geri gelir
    await authed_client.post(f"/api/v1/medications/{mid}/toggle", json={"scheduled_time": t})
    assert (await authed_client.get(f"/api/v1/medications/{mid}")).json()["doses_remaining"] == 59
    await authed_client.post(f"/api/v1/medications/{mid}/toggle", json={"scheduled_time": t})
    assert (await authed_client.get(f"/api/v1/medications/{mid}")).json()["doses_remaining"] == 60

    # Kurtarıcı kullanım → stok düşer, günlük kullanım artar
    r = await authed_client.post(f"/api/v1/medications/{mid}/use", json={"amount": 2})
    assert r.json()["doses_remaining"] == 58 and r.json()["daily_use"] > 2.0

    # 5 doz kalınca (2.x/gün) → 3 günden az → uyarı
    r = await authed_client.put(f"/api/v1/medications/{mid}", json={"doses_remaining": 5})
    assert r.json()["low_stock"] is True
    r = await authed_client.post(f"/api/v1/medications/{mid}/refill", json={})
    assert r.json()["doses_remaining"] == 60 and r.json()["low_stock"] is False

    # Gerektiğinde kullanım → grup otomatik kurtarıcı; geçmişsiz düşük stok
    r = await authed_client.post("/api/v1/medications/", json={
        "name": "Ventolin İnhaler", "type": "controller", "device_type": "pmdi", "spacer": "mask",
        "usage": "as_needed", "dose_count": 2, "pack_size": 200, "doses_remaining": 6,
        "frequency": "as_needed", "times": [],
    })
    assert r.json()["type"] == "reliever" and r.json()["low_stock"] is True

    # Başkasının ilacına log yazılamaz
    r2 = await client.post("/api/v1/auth/register", json={
        "email": "baska@ornek.com", "password": "Sifre1234", "first_name": "B", "last_name": "C",
        "birth_date": "2015-01-01", "medical_disclaimer_accepted": True,
    })
    other = {"Authorization": f"Bearer {r2.json()['access_token']}"}
    r = await client.post(f"/api/v1/medications/{mid}/toggle", json={"scheduled_time": t}, headers=other)
    assert r.status_code == 404
    r = await client.post(f"/api/v1/medications/{mid}/use", json={"amount": 1}, headers=other)
    assert r.status_code == 404
    p = await client.get("/api/v1/profile/", headers=other)
    assert p.json()["disclaimer_accepted_at"] is not None
