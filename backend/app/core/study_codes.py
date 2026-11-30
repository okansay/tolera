"""Takip numarası biçimi: PREFIX-NNN-K (örn. NFS-012-K).

K, prefix+numaradan hesaplanan kontrol harfidir (karışabilen I, L, O, U,
0/1 hariç 22 harflik alfabe). Hasta kodu boşluklu, küçük harfli ya da
tiresiz yazsa da normalize edilir.
"""
from __future__ import annotations

import re

_ALPHA = "ABCDEFGHJKMNPQRSTVWXYZ"  # 22 harf, karışanlar yok


def check_letter(prefix: str, seq: int) -> str:
    s = f"{prefix.upper()}{seq:03d}"
    total = 0
    for i, ch in enumerate(s):
        total += (i + 1) * (ord(ch) * 31 + 7)
    return _ALPHA[total % len(_ALPHA)]


def make_code(prefix: str, seq: int) -> str:
    p = prefix.upper()
    return f"{p}-{seq:03d}-{check_letter(p, seq)}"


_RX = re.compile(r"^([A-Z]{2,8})-?(\d{1,6})-?([A-Z])$")


def normalize(raw: str) -> str | None:
    """Kullanıcı girdisini standart biçime çevirir; geçersizse None."""
    # Klavyeler/kopyala-yapıştır farklı tire karakterleri üretebilir (– — ‑ −).
    s = re.sub(r"[\u2010-\u2015\u2212\uFE58\uFE63\uFF0D]", "-", raw or "")
    s = re.sub(r"[\s_.\u00A0\u200B]", "", s.upper()).replace("İ", "I")
    m = _RX.match(s)
    if not m:
        return None
    prefix, num, letter = m.group(1), int(m.group(2)), m.group(3)
    if check_letter(prefix, num) != letter:
        return None
    return make_code(prefix, num)


PREFIX_RX = re.compile(r"^[A-Z]{2,8}$")
