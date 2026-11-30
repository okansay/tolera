import asyncio

from fastapi import APIRouter, Depends, Query
from sqlalchemy import select
from sqlalchemy.ext.asyncio import AsyncSession

from app.core import locations
from app.db.base import get_db
from app.db.models.profile import Profile
from app.db.models.user import User
from app.deps import get_current_user
from app.schemas.environment import (
    AirQuality,
    EnvironmentSummary,
    Pollen,
    Weather,
)
from app.services.air_iqair import IQAirClient
from app.services.weather_openmeteo import OpenMeteoClient

router = APIRouter()


def _aqi_category(aqi: int) -> str:
    if aqi <= 50:
        return "good"
    if aqi <= 100:
        return "moderate"
    if aqi <= 150:
        return "unhealthy_sensitive"
    if aqi <= 200:
        return "unhealthy"
    if aqi <= 300:
        return "very_unhealthy"
    return "hazardous"


def _risk(aqi: int | None, humidity: int | None, pollen: Pollen | None) -> tuple[str, str]:
    score = 0
    if aqi and aqi > 100:
        score += 2
    elif aqi and aqi > 50:
        score += 1
    if humidity and humidity > 70:
        score += 1
    if pollen and max(pollen.tree, pollen.grass, pollen.weed) >= 4:
        score += 2

    if score >= 4:
        return "high", "Yüksek risk — dışarıda maske ve kontrolör ilacını atlama."
    if score >= 2:
        return "moderate", "Orta risk — semptomlarına dikkat et."
    return "low", "Risk düşük — günün tadını çıkar."


@router.get("/summary", response_model=EnvironmentSummary)
async def summary(
    province_code: int | None = Query(default=None, ge=1, le=81),
    district: str | None = Query(default=None, max_length=100),
    city: str | None = Query(default=None, max_length=100),  # eski istemciler
    user: User = Depends(get_current_user),
    db: AsyncSession = Depends(get_db),
) -> EnvironmentSummary:
    """Konum önceliği: sorgudaki il/ilçe → (eski) şehir adı → profildeki
    il/ilçe → İstanbul. Konum çözülemezse `location_resolved=False` döner ve
    uygulama kullanıcıdan ilini seçmesini ister."""
    loc = None
    if province_code:
        loc = locations.resolve(province_code, district)
    elif city:
        loc = locations.resolve_name(city)
    if loc is None and not province_code and not city:
        prof = (
            await db.execute(select(Profile).where(Profile.user_id == user.id))
        ).scalar_one_or_none()
        if prof and prof.province_code:
            loc = locations.resolve(prof.province_code, prof.district)
        elif prof and prof.city:
            loc = locations.resolve_name(prof.city)
    resolved = loc is not None
    if loc is None:
        loc = locations.resolve(34)  # İstanbul — yalnızca yedek

    om = OpenMeteoClient()
    weather_data, air_pollen, iq = await asyncio.gather(
        om.fetch_weather(loc.lat, loc.lon),
        om.fetch_air_and_pollen(loc.lat, loc.lon),
        IQAirClient().fetch(loc.lat, loc.lon),
    )

    air_data = iq or (air_pollen or {}).get("air")
    air = (
        AirQuality(
            aqi=air_data["aqi"],
            category=_aqi_category(air_data["aqi"]),
            pm25=air_data.get("pm25") or ((air_pollen or {}).get("air") or {}).get("pm25"),
            pm10=air_data.get("pm10") or ((air_pollen or {}).get("air") or {}).get("pm10"),
            source=air_data.get("source"),
        )
        if air_data
        else None
    )
    weather = (
        Weather(
            temperature_c=weather_data["temperature_c"],
            feels_like_c=weather_data.get("feels_like_c"),
            humidity_pct=weather_data["humidity_pct"],
            wind_kmh=weather_data["wind_kmh"],
            wind_direction=weather_data.get("wind_direction"),
            cloud_cover_pct=weather_data.get("cloud_cover_pct"),
        )
        if weather_data
        else None
    )
    pollen_data = (air_pollen or {}).get("pollen")
    pollen = Pollen(**pollen_data) if pollen_data else None

    risk, advice = _risk(
        air.aqi if air else None,
        weather.humidity_pct if weather else None,
        pollen,
    )

    return EnvironmentSummary(
        city=loc.label,
        province_code=loc.province_code,
        district=loc.district,
        location_resolved=resolved,
        air=air,
        weather=weather,
        pollen=pollen,
        risk_level=risk,
        advice=advice,
    )


@router.get("/locations")
async def list_locations() -> list[dict]:
    """81 il ve ilçeleri (kimlik doğrulama gerekmez — kayıt ekranı kullanır)."""
    return locations.provinces()
