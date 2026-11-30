"""İlaç cihazı / grubu / sıklık anahtarları ve Türkçe etiketleri.

Mobil uygulamadaki `med_catalog.dart` ile aynı anahtarlar. Eski kayıtlar
(MDI, DPI, oral, monthly) geçerli kalır.
"""

DEVICE_LABELS: dict[str, str] = {
    "pmdi": "Basınçlı sprey inhaler",
    "diskus": "Diskus",
    "turbuhaler": "Turbuhaler",
    "ellipta": "Ellipta",
    "capsule": "Kapsüllü inhaler",
    "dpi": "Toz inhaler",
    "respimat": "Respimat",
    "nebulizer": "Nebülizatör",
    "tablet": "Tablet / granül",
    "syrup": "Şurup",
    "injection": "Enjeksiyon",
    "nasal": "Burun spreyi",
    # eski anahtarlar
    "MDI": "Basınçlı sprey inhaler",
    "DPI": "Toz inhaler",
    "oral": "Ağızdan",
}

SPACER_LABELS: dict[str, str] = {
    "mask": "maskeli hazne",
    "mouthpiece": "ağızlıklı hazne",
    "none": "haznesiz",
}

GROUP_LABELS: dict[str, str] = {
    "controller": "Koruyucu",
    "preventer": "Koruyucu",
    "reliever": "Rahatlatıcı",
    "biologic": "Biyolojik",
}

FREQUENCY_LABELS: dict[str, str] = {
    "daily": "Günde 1",
    "twice_daily": "Günde 2",
    "three_times_daily": "Günde 3",
    "four_times_daily": "Günde 4",
    "as_needed": "Gerektiğinde",
    "weekly": "Haftada 1",
    "every_2_weeks": "2 haftada 1",
    "every_4_weeks": "4 haftada 1",
    "monthly": "Ayda 1",
}

USAGE_LABELS: dict[str, str] = {
    "regular": "Her gün düzenli",
    "as_needed": "Gerektiğinde (kurtarıcı)",
    "both": "Düzenli + gerektiğinde (MART)",
}

REMINDER_STYLES = ("sound", "alarm", "quiet", "off")

# Günlük olmayan sıklıklarda kaç günde bir
FREQUENCY_INTERVAL_DAYS: dict[str, int] = {
    "weekly": 7, "every_2_weeks": 14, "every_4_weeks": 28, "monthly": 28,
}

DEVICE_PATTERN = "^(" + "|".join(DEVICE_LABELS) + ")$"
SPACER_PATTERN = "^(" + "|".join(SPACER_LABELS) + ")$"
USAGE_PATTERN = "^(" + "|".join(USAGE_LABELS) + ")$"
REMINDER_PATTERN = "^(" + "|".join(REMINDER_STYLES) + ")$"
FREQUENCY_PATTERN = "^(" + "|".join(FREQUENCY_LABELS) + ")$"


def device_text(device: str | None, spacer: str | None) -> str:
    if not device:
        return "—"
    label = DEVICE_LABELS.get(device, device)
    if spacer and device in ("pmdi", "MDI"):
        label += f" ({SPACER_LABELS.get(spacer, spacer)})"
    return label


def usage_text(usage: str | None, med_type: str | None) -> str:
    if usage:
        return USAGE_LABELS.get(usage, usage)
    return GROUP_LABELS.get(med_type or "", "—")
