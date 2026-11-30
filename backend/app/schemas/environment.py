from pydantic import BaseModel


class AirQuality(BaseModel):
    aqi: int
    category: str  # good|moderate|unhealthy_sensitive|unhealthy|very_unhealthy|hazardous
    pm25: float | None = None
    pm10: float | None = None
    o3: float | None = None
    no2: float | None = None
    so2: float | None = None
    source: str | None = None  # iqair | cams


class Weather(BaseModel):
    temperature_c: float
    feels_like_c: float | None = None
    humidity_pct: int
    wind_kmh: float
    wind_direction: str | None = None
    cloud_cover_pct: int | None = None


class Pollen(BaseModel):
    """Pollen levels in 0–5 buckets.

    The legacy ``tree`` / ``grass`` / ``weed`` fields are kept for backward
    compatibility (older app builds still read them) and computed as the
    max of their species. New builds render the per-species fields
    directly so users see e.g. *birch=4, olive=0* instead of a single
    aggregated "tree=4".
    """

    # Aggregated (legacy clients)
    tree: int   # max(alder, birch, olive)
    grass: int  # grass species
    weed: int   # max(mugwort, ragweed)
    mold: int   # not provided by Open-Meteo

    # Per-species (new). 0–5 same scale.
    alder: int = 0     # Kızılağaç
    birch: int = 0     # Huş
    olive: int = 0     # Zeytin
    mugwort: int = 0   # Pelin / misk otu
    ragweed: int = 0   # Amerikan otu / yabani ot

    # 4 günlük tahmin (günlük maksimum düzey, 0–5)
    forecast: list["PollenDay"] = []
    # Model bu konum için veri döndürdü mü (False → "veri alınamadı")
    data_available: bool = True
    # Bugün + 4 günde ölçülebilir polen var mı (False → "mevsim dışı")
    in_season: bool = True


class PollenDay(BaseModel):
    date: str
    alder: int = 0
    birch: int = 0
    olive: int = 0
    grass: int = 0
    mugwort: int = 0
    ragweed: int = 0


class EnvironmentSummary(BaseModel):
    city: str  # görüntülenen konum etiketi ("Elmalı, Antalya")
    province_code: int | None = None
    district: str | None = None
    location_resolved: bool = True  # False → konum bulunamadı, profil güncellenmeli
    air: AirQuality | None = None
    weather: Weather | None = None
    pollen: Pollen | None = None
    risk_level: str  # low|moderate|high
    advice: str


Pollen.model_rebuild()
