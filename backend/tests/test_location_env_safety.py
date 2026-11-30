"""İl/ilçe konumu, çevre özeti, hekim onayı ve güvenlik kontrolü."""
from datetime import datetime, timedelta, timezone
from zoneinfo import ZoneInfo

import pytest
from httpx import AsyncClient

from app.core import locations

BASE = {
    "password": "Sifre1234",
    "first_name": "Ece",
    "last_name": "Yıldız",
    "birth_date": "2016-04-02",
    "gender": "female",
    "language": "tr",
}


def test_location_dataset_complete() -> None:
    provs = locations.provinces()
    assert len(provs) == 81
    assert sum(len(p["districts"]) for p in provs) == 973
    ank = locations.resolve(6, "Çankaya")
    assert ank and ank.province == "Ankara" and abs(ank.lat - 39.9) < 0.3
    el = locations.resolve(7, "Elmalı")
    assert el and abs(el.lat - 36.74) < 0.2 and abs(el.lon - 29.92) < 0.2
    # il merkezine düşüş
    assert locations.resolve(34).label == "İstanbul"
    assert locations.resolve_name("istanbul").province_code == 34
    assert locations.resolve_name("BAŞAKŞEHİR").province == "İstanbul"
    assert locations.is_valid(34, "Kadıköy")
    assert not locations.is_valid(34, "Çankaya")
    assert not locations.is_valid(99, None)


@pytest.mark.asyncio
async def test_register_with_province_sets_city(client: AsyncClient) -> None:
    r = await client.post(
        "/api/v1/auth/register",
        json={**BASE, "email": "ece@ornek.com", "province_code": 7, "district": "Elmalı"},
    )
    assert r.status_code == 201, r.text
    client.headers["Authorization"] = f"Bearer {r.json()['access_token']}"
    p = (await client.get("/api/v1/profile/")).json()
    assert p["province_code"] == 7 and p["district"] == "Elmalı" and p["city"] == "Antalya"

    bad = await client.post(
        "/api/v1/auth/register",
        json={**BASE, "email": "x@ornek.com", "province_code": 34, "district": "Çankaya"},
    )
    assert bad.status_code == 422

    r = await client.put("/api/v1/profile/", json={"province_code": 6, "district": "Çankaya"})
    assert r.status_code == 200 and r.json()["city"] == "Ankara"


@pytest.fixture
def stub_env(monkeypatch):
    calls = []

    async def air(self, lat, lon):
        calls.append((lat, lon))
        return {
            "air": {"aqi": 42, "pm25": 8.0, "pm10": 15.0, "source": "cams"},
            "pollen": {
                "tree": 4, "grass": 2, "weed": 0, "mold": 0,
                "alder": 1, "birch": 4, "olive": 0, "mugwort": 0, "ragweed": 0,
                "forecast": [{"date": "2026-04-20", "alder": 1, "birch": 4, "olive": 0,
                              "grass": 2, "mugwort": 0, "ragweed": 0}],
                "data_available": True, "in_season": True,
            },
        }

    async def weather(self, lat, lon):
        return {"temperature_c": 18.0, "humidity_pct": 55, "wind_kmh": 9.0}

    async def iq(self, lat, lon):
        return None

    from app.services import air_iqair, weather_openmeteo
    monkeypatch.setattr(weather_openmeteo.OpenMeteoClient, "fetch_air_and_pollen", air)
    monkeypatch.setattr(weather_openmeteo.OpenMeteoClient, "fetch_weather", weather)
    monkeypatch.setattr(air_iqair.IQAirClient, "fetch", iq)
    return calls


@pytest.mark.asyncio
async def test_environment_uses_district_coordinates(authed_client: AsyncClient, stub_env) -> None:
    r = await authed_client.get(
        "/api/v1/environment/summary", params={"province_code": 7, "district": "Elmalı"}
    )
    assert r.status_code == 200, r.text
    body = r.json()
    assert body["city"] == "Elmalı, Antalya"
    assert body["location_resolved"] is True
    assert body["air"]["aqi"] == 42 and body["air"]["source"] == "cams"
    assert body["pollen"]["birch"] == 4
    assert body["pollen"]["forecast"][0]["birch"] == 4
    lat, lon = stub_env[-1]
    assert abs(lat - 36.74) < 0.2  # il merkezi değil, ilçe merkezi

    # Profilde il yok ve "Istanbul" (eski serbest metin) → çözülür
    r = await authed_client.get("/api/v1/environment/summary")
    assert r.json()["location_resolved"] is True
    assert r.json()["province_code"] == 34

    # Hiç çözülemeyen konum → İstanbul yedeği + location_resolved=False
    await authed_client.put("/api/v1/profile/", json={"city": "Bilinmeyen Kasaba"})
    r = await authed_client.get("/api/v1/environment/summary")
    assert r.json()["location_resolved"] is False


@pytest.mark.asyncio
async def test_locations_endpoint_public(client: AsyncClient) -> None:
    r = await client.get("/api/v1/environment/locations")
    assert r.status_code == 200
    assert len(r.json()) == 81


@pytest.mark.asyncio
async def test_pollen_parsing(monkeypatch) -> None:
    """Open-Meteo yanıtı → düzeyler, 4 günlük maksimum, mevsim bayrağı."""
    from app.services import weather_openmeteo as W

    hours = [f"2026-04-2{d}T{h:02d}:00" for d in range(0, 2) for h in range(24)]
    birch = [0.0] * 24 + [0.0] * 23 + [120.0]
    payload = {
        "current": {"alder_pollen": 3.0, "birch_pollen": 60.0, "olive_pollen": 0,
                    "grass_pollen": 12.0, "mugwort_pollen": None, "ragweed_pollen": 0,
                    "pm2_5": 7.1, "pm10": 14.0, "us_aqi": 33},
        "hourly": {"time": hours, "birch_pollen": birch,
                   **{f"{s}_pollen": [0.0] * 48 for s in ["alder", "olive", "grass", "mugwort", "ragweed"]}},
    }

    class _Resp:
        def raise_for_status(self): ...
        def json(self): return payload

    class _Client:
        def __init__(self, *a, **k): ...
        async def __aenter__(self): return self
        async def __aexit__(self, *a): ...
        async def get(self, *a, **k): return _Resp()

    async def _none(*a, **k): return None
    monkeypatch.setattr(W.httpx, "AsyncClient", _Client)
    monkeypatch.setattr(W, "get_json", _none)
    monkeypatch.setattr(W, "set_json", _none)

    res = await W.OpenMeteoClient().fetch_air_and_pollen(36.9, 30.7)
    p = res["pollen"]
    assert (p["alder"], p["birch"], p["grass"], p["mugwort"]) == (1, 4, 2, 0)
    assert p["tree"] == 4 and p["in_season"] is True and p["data_available"] is True
    assert [d["birch"] for d in p["forecast"]] == [0, 5]
    assert res["air"] == {"aqi": 33, "pm25": 7.1, "pm10": 14.0, "source": "cams"}


@pytest.mark.asyncio
async def test_cache_failure_is_not_fatal(monkeypatch) -> None:
    from app.services import weather_openmeteo as W

    async def boom(*a, **k):
        raise ConnectionError("redis down")

    monkeypatch.setattr(W, "get_json", boom)
    monkeypatch.setattr(W, "set_json", boom)
    assert await W._cache_get("x") is None
    await W._cache_set("x", 1, 10)  # istisna fırlatmamalı
