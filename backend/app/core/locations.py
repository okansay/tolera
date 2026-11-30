"""Türkiye il/ilçe listesi ve merkez koordinatları.

Veri: `app/core/data/tr_locations.json` — 81 il, 973 ilçe.
- İl/ilçe adları: turkey-neighbourhoods (MIT, Murat Gözel).
- İlçe merkez koordinatları: GeoNames (Open-Meteo geocoding API) — ilçe
  merkezi (PPLA2) ile ilin eşleştiği kayıt; bulunamazsa il merkezi.

Polen/hava kalitesi ~10 km çözünürlükte değiştiği için ilçe merkezi yeterli;
kullanıcının tam konumu hiçbir yerde saklanmaz (KVKK).
"""
from __future__ import annotations

import json
from dataclasses import dataclass
from functools import lru_cache
from pathlib import Path

_DATA = Path(__file__).parent / "data" / "tr_locations.json"

_TR = str.maketrans("ÇĞİIıÖŞÜçğöşü", "CGIIiOSUcgosu")


def norm(s: str | None) -> str:
    return (s or "").strip().translate(_TR).lower()


@dataclass(frozen=True)
class Location:
    province_code: int
    province: str
    district: str | None
    lat: float
    lon: float

    @property
    def label(self) -> str:
        if self.district and self.district != "Merkez":
            return f"{self.district}, {self.province}"
        return self.province


@lru_cache
def _data() -> list[dict]:
    return json.loads(_DATA.read_text(encoding="utf-8"))


@lru_cache
def _by_code() -> dict[int, dict]:
    return {p["code"]: p for p in _data()}


def provinces() -> list[dict]:
    """Uygulama için sade liste: [{code, name, districts: [..]}]."""
    return [
        {"code": p["code"], "name": p["name"], "districts": [d["name"] for d in p["districts"]]}
        for p in _data()
    ]


def is_valid(province_code: int | None, district: str | None) -> bool:
    if province_code is None:
        return district is None
    p = _by_code().get(province_code)
    if not p:
        return False
    if district is None:
        return True
    return any(norm(d["name"]) == norm(district) for d in p["districts"])


def province_name(code: int) -> str | None:
    p = _by_code().get(code)
    return p["name"] if p else None


def resolve(province_code: int | None, district: str | None = None) -> Location | None:
    p = _by_code().get(province_code or 0)
    if not p:
        return None
    if district:
        for d in p["districts"]:
            if norm(d["name"]) == norm(district):
                return Location(p["code"], p["name"], d["name"], d["lat"], d["lon"])
    return Location(p["code"], p["name"], None, p["lat"], p["lon"])


def resolve_name(city: str | None) -> Location | None:
    """Eski istemciler için: serbest metin il (ya da ilçe) adından konum."""
    key = norm(city)
    if not key:
        return None
    for p in _data():
        if norm(p["name"]) == key:
            return Location(p["code"], p["name"], None, p["lat"], p["lon"])
    for p in _data():
        for d in p["districts"]:
            if d["name"] != "Merkez" and norm(d["name"]) == key:
                return Location(p["code"], p["name"], d["name"], d["lat"], d["lon"])
    return None
