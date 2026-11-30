"""AİT skor ve derecelendirme hesapları.

Kaynaklar
- CSMS: Pfaar O ve ark. EAACI Position Paper. Allergy 2014;69:854-67. doi:10.1111/all.12383
- SLIT lokal reaksiyon: Passalacqua G ve ark. WAO. JACI 2013;132:93-8. doi:10.1016/j.jaci.2013.03.039
- Sistemik reaksiyon: Turner PJ ve ark. WAO 2024 güncel derecelendirme.
  World Allergy Organ J 2024;17:100876. doi:10.1016/j.waojou.2024.100876
- Büyük lokal reaksiyon (SCIT/VIT): >10 cm kızarıklık/şişlik (aynı WAO 2024 metni).

Hesaplanan dereceler hasta beyanına dayanır ve "öneri"dir; hekim onayıyla kesinleşir.
"""
from __future__ import annotations

from collections.abc import Iterable

# ─── CSMS ─────────────────────────────────────────────────────────────

SYMPTOM_FIELDS = (
    "nasal_obstruction",
    "rhinorrhea",
    "sneezing",
    "nasal_itching",
    "ocular_itching",
    "ocular_watering",
)

# dMS kademeleri (EAACI 2014): 1 = oral ve/veya topikal (göz/burun) H1-antihistaminik,
# 2 = intranazal kortikosteroid (± H1A), 3 = oral kortikosteroid (± INCS ± H1A)
MED_LEVEL = {
    "oral_ah": 1,
    "nasal_ah": 1,
    "eye_ah": 1,
    "eye_cromone": 1,
    "incs": 2,
    "incs_ah_combo": 2,
    "ocs": 3,
}
# Rinit skoruna girmeyen, yalnızca kaydedilen ilaçlar (astım vb.)
OTHER_MEDS = {"saba", "ics", "ics_laba", "ltra", "decongestant", "other"}
ALL_MED_CODES = set(MED_LEVEL) | OTHER_MEDS


def daily_symptom_score(values: dict[str, int | None]) -> float | None:
    """dSS = 6 belirtinin ortalaması (0–3). Eksik belirti varsa hesaplanmaz."""
    vals = [values.get(f) for f in SYMPTOM_FIELDS]
    if any(v is None for v in vals):
        return None
    return round(sum(vals) / len(vals), 2)  # type: ignore[arg-type]


def daily_medication_score(meds: Iterable[str]) -> int:
    return max((MED_LEVEL.get(m, 0) for m in meds), default=0)


def csms(values: dict[str, int | None], meds: Iterable[str]) -> tuple[float | None, int, float | None]:
    dss = daily_symptom_score(values)
    dms = daily_medication_score(meds)
    total = round(dss + dms, 2) if dss is not None else None
    return dss, dms, total


# ─── WAO 2013 SLIT lokal reaksiyon ────────────────────────────────────

def wao_slit_local_grade(*, troublesome: bool, treated: bool, discontinued: bool) -> int:
    """1 hafif (rahatsız etmeyen, tedavi gerektirmeyen), 2 orta (rahatsız eden veya
    semptomatik tedavi gerektiren), 3 ağır (lokal yan etki nedeniyle SLIT bırakıldı)."""
    if discontinued:
        return 3
    if troublesome or treated:
        return 2
    return 1


# ─── WAO 2024 sistemik reaksiyon ──────────────────────────────────────
# Hasta/hekim tarafından işaretlenen belirti kodları → en düşük karşılık gelen derece.
# Kod: (derece, organ sistemi, Türkçe etiket)

SYMPTOM_CODES: dict[str, tuple[int, str, str]] = {
    # Derece 1 — hafif
    "hives_limited": (1, "skin", "Az sayıda / sınırlı kurdeşen"),
    "flushing_mild": (1, "skin", "Hafif kızarma veya hafif kaşıntı"),
    "lip_swelling": (1, "skin", "Dudakta şişlik"),
    "nasal_symptoms": (1, "upper_resp", "Hapşırık, burun akıntısı, burun kaşıntısı/tıkanıklığı"),
    "throat_itch": (1, "upper_resp", "Boğazda kaşıntı / boğaz temizleme / hafif sıkışma"),
    "cough_throat": (1, "upper_resp", "Boğaz tahrişine bağlı öksürük"),
    "nausea": (1, "gi", "Bulantı"),
    "abdominal_pain_mild": (1, "gi", "Aktiviteyi değiştirmeyen hafif karın ağrısı"),
    "conjunctival": (1, "other", "Gözde kızarıklık, kaşıntı veya sulanma"),
    "metallic_taste": (1, "other", "Ağızda metalik tat"),
    # Derece 2 — orta
    "urticaria_widespread": (2, "skin", "Yaygın kurdeşen"),
    "erythema_generalized": (2, "skin", "Vücudun yarısından fazlasında kızarıklık"),
    "pruritus_widespread": (2, "skin", "Sürekli kaşımaya yol açan yaygın kaşıntı"),
    "angioedema": (2, "skin", "Belirgin şişlik (dudak ve gırtlak dışı)"),
    "abdominal_pain_persistent": (2, "gi", "20 dk'dan uzun süren, dikkat dağıtılamayan karın ağrısı"),
    "vomiting_diarrhea": (2, "gi", "Kusma ve/veya ishal"),
    # Derece 3
    "wheeze_sob": (3, "lower_resp", "Hışıltı / nefes darlığı (ilk tedaviye yanıt veren)"),
    "cough_lower": (3, "lower_resp", "Gırtlak veya alt solunum yolu kaynaklı öksürük"),
    "throat_tightness_hoarse": (3, "upper_resp", "Ses kısıklığıyla birlikte boğazda sıkışma"),
    "stridor_no_wob": (3, "upper_resp", "Nefes alırken hırıltılı ses (solunum güçlüğü yok)"),
    "odynophagia": (3, "upper_resp", "20 dk'dan uzun süren yutma ağrısı"),
    "severe_gi_with_skin": (3, "gi", "Ciltte belirtilerle birlikte şiddetli karın ağrısı / tekrarlayan kusma"),
    "uterine_cramps": (3, "other", "Rahim krampları ± kanama"),
    # Derece 4
    "bronchospasm_refractory": (4, "lower_resp", "İki doz kas içi adrenaline yanıtsız ağır bronkospazm"),
    "stridor_wob": (4, "upper_resp", "Solunum güçlüğüyle birlikte hırıltılı solunum (stridor)"),
    "hypotension": (4, "cardiovascular", "Tansiyon düşüklüğü / bayılma / yığılma"),
    "consciousness": (4, "neuro", "Bilinç bulanıklığı (GKS < 13)"),
    # Derece 5
    "respiratory_failure": (5, "lower_resp", "Solunum yetmezliği / solunum durması"),
    "shock": (5, "cardiovascular", "Anafilaktik şok (damar yolundan vazopressör gerekti)"),
    "cardiac_arrest": (5, "cardiovascular", "Kalp durması"),
}

# Lokal (uygulama yeri) belirtiler — sistemik derecelendirmeye girmez
LOCAL_CODES: dict[str, str] = {
    "oral_itch": "Ağız içi / dil altı kaşıntı",
    "oral_swelling": "Ağız içi / dil altı şişlik",
    "throat_irritation_local": "Boğazda tahriş (SLIT sonrası)",
    "gi_upset_local": "Mide rahatsızlığı (SLIT sonrası, sistemik belirti olmadan)",
    "nausea_local": "Bulantı (SLIT sonrası, sistemik belirti olmadan)",
    "abdominal_pain_local": "Karın ağrısı (SLIT sonrası, sistemik belirti olmadan)",
    "injection_redness": "Enjeksiyon yerinde kızarıklık",
    "injection_swelling": "Enjeksiyon yerinde şişlik",
    "injection_itch": "Enjeksiyon yerinde kaşıntı",
    "injection_pain": "Enjeksiyon yerinde ağrı",
}

ORAL_LOCAL = {"oral_itch", "oral_swelling", "throat_irritation_local"}
GI_LOCAL = {"gi_upset_local", "nausea_local", "abdominal_pain_local"}

LARGE_LOCAL_THRESHOLD_MM = 100


def wao_systemic_grade(
    symptoms: Iterable[str], duration_minutes: float | None = None
) -> tuple[int | None, str | None]:
    """WAO 2024 derecesi (1–5) ve derece 1 alt tipi (1t / 1s / 1m)."""
    systemic = [SYMPTOM_CODES[s] for s in symptoms if s in SYMPTOM_CODES]
    if not systemic:
        return None, None
    grade = max(g for g, _, _ in systemic)
    subtype = None
    if grade == 1:
        organs = {o for _, o, _ in systemic}
        if duration_minutes is not None and duration_minutes < 20:
            subtype = "1t"
        elif len(organs) > 1:
            subtype = "1m"
        else:
            subtype = "1s"
    return grade, subtype


def classify_reaction(
    route: str | None, symptoms: Iterable[str], local_size_mm: int | None,
    local_size_class: str | None = None,
) -> str:
    """local_slit | local_scit | large_local | systemic"""
    syms = list(symptoms)
    if any(s in SYMPTOM_CODES for s in syms):
        return "systemic"
    if route in ("scit",) or any(s.startswith("injection_") for s in syms) or local_size_class:
        if (local_size_mm is not None and local_size_mm > LARGE_LOCAL_THRESHOLD_MM) or local_size_class == "gt_10":
            return "large_local"
        return "local_scit"
    return "local_slit"


def urgency(grade: int | None) -> str:
    """Hasta ekranındaki yönlendirme düzeyi.

    emergency: derece ≥3 (WAO 2020 anafilaksi kriterleriyle uyumlu) → adrenalin + 112
    action_plan: derece 1–2 sistemik → acil eylem planını uygula, hekimine hemen bildir
      (WAO 2024: SCIT/VIT sonrası ilerleyen yaygın kurdeşen de adrenalin gerektirebilir)
    report: yalnızca lokal reaksiyon → kaydet, bir sonraki dozdan önce hekimine bildir
    """
    if grade is None:
        return "report"
    return "emergency" if grade >= 3 else "action_plan"


# ── Günlükten türetilen ek EAACI sonlanımları ─────────────────────────
NASAL_FIELDS = ("nasal_obstruction", "rhinorrhea", "sneezing", "nasal_itching")
OCULAR_FIELDS = ("ocular_itching", "ocular_watering")
WELL_DAY_MAX_TSS = 2          # Durham SR ve ark. JACI 2006;117:802-9 (EMA "iyi gün")
VAS_UNCONTROLLED = 50         # MASK-air: VAS ≥50 kontrolsüz (Bousquet J ve ark.)


def _sum(entry, fields) -> int | None:
    vals = [getattr(entry, f, None) for f in fields]
    if any(v is None for v in vals):
        return None
    return int(sum(vals))


def tnss(entry) -> int | None:
    """Toplam burun semptom skoru (0–12)."""
    return _sum(entry, NASAL_FIELDS)


def toss(entry) -> int | None:
    """Toplam göz semptom skoru (bu günlükte 2 madde, 0–6)."""
    return _sum(entry, OCULAR_FIELDS)


def is_well_day(entry) -> bool:
    """Kurtarıcı/semptomatik ilaç yok ve toplam rinokonjonktivit semptom skoru ≤2."""
    total = _sum(entry, NASAL_FIELDS + OCULAR_FIELDS)
    return total is not None and total <= WELL_DAY_MAX_TSS and (entry.dms or 0) == 0
