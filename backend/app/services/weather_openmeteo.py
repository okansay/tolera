"""Open-Meteo — ücretsiz, anahtarsız. Hava durumu + hava kalitesi + polen.

Konumlar artık serbest metin şehir adıyla değil, il/ilçe merkez
koordinatıyla sorgulanır (bkz. `app.core.locations`). Önbellek anahtarı
0.1°'lik ızgara hücresidir (~10 km): aynı hücredeki ilçeler tek çağrıyı
paylaşır; Celery 3 saatte bir 81 il merkezini önceden ısıtır.

Pollen verisi Copernicus CAMS Avrupa modelinden gelir (Türkiye'nin tamamı
kapsamda). Atıf: "Copernicus Atmosphere Monitoring Service (CAMS)".
"""
from __future__ import annotations

import logging
from collections import defaultdict

import httpx

from app.config import settings
from app.services.redis_cache import get_json, set_json

log = logging.getLogger(__name__)

_TTL_WEATHER = 1800  # 30 dk
_TTL_AIR = 4 * 3600  # 4 sa (ön-çekim 3 saatte bir)

POLLEN_SPECIES = ["alder", "birch", "olive", "grass", "mugwort", "ragweed"]


def _cell(lat: float, lon: float) -> str:
    return f"{round(lat, 1)}:{round(lon, 1)}"


def bucket(v: float | None) -> int:
    """grains/m³ → 0–5 düzey (0 yok, 1 çok düşük, 2 düşük, 3 orta, 4 yüksek, 5 çok yüksek)."""
    v = v or 0
    if v <= 0:
        return 0
    if v < 5:
        return 1
    if v < 20:
        return 2
    if v < 50:
        return 3
    if v < 100:
        return 4
    return 5


def _wind_dir(deg: float) -> str:
    dirs = ["K", "KKD", "KD", "DKD", "D", "DGD", "GD", "GGD",
            "G", "GGB", "GB", "BGB", "B", "BKB", "KB", "KKB"]
    idx = int((deg + 11.25) // 22.5) % 16
    return dirs[idx]


async def _cache_get(key: str):
    try:
        return await get_json(key)
    except Exception as e:  # noqa: BLE001 — önbellek yoksa da çalışmaya devam
        log.warning("cache get failed (%s): %s", key, e)
        return None


async def _cache_set(key: str, value, ttl: int) -> None:
    try:
        await set_json(key, value, ttl)
    except Exception as e:  # noqa: BLE001
        log.warning("cache set failed (%s): %s", key, e)


class OpenMeteoClient:
    async def fetch_weather(self, lat: float, lon: float) -> dict | None:
        key = f"openmeteo:weather:{_cell(lat, lon)}"
        cached = await _cache_get(key)
        if cached is not None:
            return cached
        try:
            async with httpx.AsyncClient(timeout=10.0) as client:
                r = await client.get(
                    f"{settings.openmeteo_base_url}/v1/forecast",
                    params={
                        "latitude": lat,
                        "longitude": lon,
                        "current": "temperature_2m,apparent_temperature,relative_humidity_2m,"
                        "wind_speed_10m,wind_direction_10m,cloud_cover",
                        "wind_speed_unit": "kmh",
                    },
                )
                r.raise_for_status()
                cur = r.json()["current"]
                payload = {
                    "temperature_c": cur["temperature_2m"],
                    "feels_like_c": cur.get("apparent_temperature"),
                    "humidity_pct": int(cur["relative_humidity_2m"]),
                    "wind_kmh": cur["wind_speed_10m"],
                    "wind_direction": _wind_dir(cur.get("wind_direction_10m", 0)),
                    "cloud_cover_pct": int(cur.get("cloud_cover", 0)),
                }
        except (httpx.HTTPError, KeyError, ValueError) as e:
            log.warning("OpenMeteo weather fetch failed for %s,%s: %r", lat, lon, e)
            return None
        await _cache_set(key, payload, _TTL_WEATHER)
        return payload

    async def fetch_air_and_pollen(self, lat: float, lon: float) -> dict | None:
        """Tek çağrıda: anlık polen (6 takson) + 4 günlük günlük-maksimum
        tahmin + PM2.5/PM10/US AQI.

        Dönüş: {"air": {...} | None, "pollen": {...}}
        """
        key = f"openmeteo:air:{_cell(lat, lon)}"
        cached = await _cache_get(key)
        if cached is not None:
            return cached
        pollen_vars = ",".join(f"{s}_pollen" for s in POLLEN_SPECIES)
        try:
            async with httpx.AsyncClient(timeout=12.0) as client:
                r = await client.get(
                    "https://air-quality-api.open-meteo.com/v1/air-quality",
                    params={
                        "latitude": lat,
                        "longitude": lon,
                        "current": f"{pollen_vars},pm2_5,pm10,us_aqi",
                        "hourly": pollen_vars,
                        "forecast_days": 4,
                        "timezone": "Europe/Istanbul",
                    },
                )
                r.raise_for_status()
                body = r.json()
        except (httpx.HTTPError, ValueError) as e:
            log.warning("OpenMeteo air/pollen fetch failed for %s,%s: %r", lat, lon, e)
            return None

        cur = body.get("current") or {}
        current = {s: bucket(cur.get(f"{s}_pollen")) for s in POLLEN_SPECIES}

        # Saatlik → günlük maksimum (yerel gün)
        hourly = body.get("hourly") or {}
        times = hourly.get("time") or []
        daily: dict[str, dict[str, float]] = defaultdict(lambda: {s: 0.0 for s in POLLEN_SPECIES})
        for s in POLLEN_SPECIES:
            values = hourly.get(f"{s}_pollen") or []
            for t, v in zip(times, values):
                if v is None:
                    continue
                day = t[:10]
                daily[day][s] = max(daily[day][s], v)
        forecast = [
            {"date": day, **{s: bucket(v) for s, v in vals.items()}}
            for day, vals in sorted(daily.items())
        ]
        any_data = any(
            any(v is not None for v in (hourly.get(f"{s}_pollen") or [])) for s in POLLEN_SPECIES
        )

        pollen = {
            # Eski istemciler için toplu alanlar
            "tree": max(current["alder"], current["birch"], current["olive"]),
            "grass": current["grass"],
            "weed": max(current["mugwort"], current["ragweed"]),
            "mold": 0,  # Open-Meteo küf sporu vermiyor
            **current,
            "forecast": forecast,
            "data_available": any_data,
            # Önümüzdeki 4 günde hiç ölçülebilir polen yoksa mevsim dışı say
            "in_season": any(
                any(d[s] > 0 for s in POLLEN_SPECIES) for d in forecast
            ) or any(v > 0 for v in current.values()),
        }
        aqi = cur.get("us_aqi")
        air = (
            {
                "aqi": int(round(aqi)),
                "pm25": cur.get("pm2_5"),
                "pm10": cur.get("pm10"),
                "source": "cams",
            }
            if aqi is not None
            else None
        )
        payload = {"air": air, "pollen": pollen}
        await _cache_set(key, payload, _TTL_AIR)
        return payload
