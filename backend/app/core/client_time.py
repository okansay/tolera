"""Çevrimdışı girilen kayıtların gerçek zamanı.

Uygulama internet yokken kaydı telefonda saklar ve bağlantı gelince
gönderir; kayıt anı `client_time` ile gelir. Saati yanlış telefonlara karşı
yalnızca son 30 gün ile 5 dk sonrası arası kabul edilir, dışındaysa sunucu
saati kullanılır.
"""
from datetime import datetime, timedelta, timezone


def accepted_time(value: datetime | None) -> datetime | None:
    if value is None:
        return None
    if value.tzinfo is None:
        value = value.replace(tzinfo=timezone.utc)
    now = datetime.now(timezone.utc)
    if now - timedelta(days=30) <= value <= now + timedelta(minutes=5):
        return value
    return None
