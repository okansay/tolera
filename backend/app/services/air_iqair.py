"""IQAir client. Ücretsiz plan = 10K istek/ay — 0.1° hücre bazında 1 saat önbellek.

Şehir adıyla `/city` sorgusu Türkiye'de il adı + "state" uyuşmazlığı yüzünden
çoğu zaman boş dönüyordu; artık `/nearest_city` ile koordinattan sorgulanır.
Anahtar yoksa ya da çağrı başarısızsa çevre özeti Open-Meteo (CAMS) AQI'sini
kullanır.
"""
import logging

import httpx

from app.config import settings
from app.services.weather_openmeteo import _cache_get, _cache_set, _cell

log = logging.getLogger(__name__)

_BASE = "https://api.airvisual.com/v2"
_TTL = 3600


class IQAirClient:
    async def fetch(self, lat: float, lon: float) -> dict | None:
        if not settings.iqair_api_key:
            return None
        key = f"iqair:{_cell(lat, lon)}"
        cached = await _cache_get(key)
        if cached is not None:
            return cached
        try:
            async with httpx.AsyncClient(timeout=8.0) as client:
                r = await client.get(
                    f"{_BASE}/nearest_city",
                    params={"lat": lat, "lon": lon, "key": settings.iqair_api_key},
                )
                r.raise_for_status()
                pollution = r.json()["data"]["current"]["pollution"]
                payload = {"aqi": pollution["aqius"], "pm25": None, "pm10": None, "source": "iqair"}
        except (httpx.HTTPError, KeyError, ValueError) as e:
            log.warning("IQAir fetch failed for %s,%s: %r", lat, lon, e)
            return None
        await _cache_set(key, payload, _TTL)
        return payload
