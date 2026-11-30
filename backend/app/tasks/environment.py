"""Çevre verisi ön-çekimi — 81 il merkezi için polen/hava kalitesi/hava durumu.

3 saatte bir çalışır; kullanıcı ana ekranı açtığında veri önbellekten anında
gelir ve Open-Meteo'ya kullanıcı başına istek gitmez. İlçeler ilk istekte
kendi 0.1° hücresinde önbelleğe alınır.
"""
import asyncio
import logging

from app.core import locations
from app.services.weather_openmeteo import OpenMeteoClient
from app.worker import celery_app

log = logging.getLogger(__name__)


async def _prefetch_all(concurrency: int = 6) -> int:
    om = OpenMeteoClient()
    sem = asyncio.Semaphore(concurrency)
    ok = 0

    async def one(code: int) -> None:
        nonlocal ok
        loc = locations.resolve(code)
        if not loc:
            return
        async with sem:
            res = await om.fetch_air_and_pollen(loc.lat, loc.lon)
            await om.fetch_weather(loc.lat, loc.lon)
            if res:
                ok += 1

    await asyncio.gather(*(one(p["code"]) for p in locations.provinces()))
    return ok


@celery_app.task(name="app.tasks.environment.prefetch_environment")
def prefetch_environment() -> int:
    n = asyncio.run(_prefetch_all())
    log.info("environment prefetch: %s/81 il güncellendi", n)
    return n
