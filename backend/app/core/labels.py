"""Görüntüleme etiketleri (uygulama, PDF ve panel ortak)."""

ALLERGEN_LABELS = {
    "d_pteronyssinus": "Ev tozu akarı (D. pteronyssinus)",
    "d_farinae": "Ev tozu akarı (D. farinae)",
    "grass_pollen": "Çayır polenleri",
    "tree_pollen": "Ağaç polenleri (karışık)",
    "olive": "Zeytin poleni",
    "birch": "Huş poleni",
    "cypress": "Servi poleni",
    "weed_pollen": "Yabani ot polenleri",
    "parietaria": "Parietaria",
    "ragweed": "Ambrosia",
    "mugwort": "Pelin otu",
    "alternaria": "Alternaria (küf)",
    "cat": "Kedi",
    "dog": "Köpek",
    "cockroach": "Hamamböceği",
    "apis_mellifera": "Bal arısı (Apis mellifera)",
    "vespula": "Yaban arısı (Vespula)",
    "polistes": "Kağıt eşek arısı (Polistes)",
    "vespa": "Eşek arısı (Vespa)",
    "other": "Diğer",
}


# Doz atlama / kaçırma nedenleri (doz kaydı ve SLIT haftalık uyum sorusu ortak).
# Kaynak: SLIT uyum çalışmalarında en sık bildirilen nedenler — unutma, yan etki,
# maliyet, fayda görmeme, kullanım güçlüğü/tat, seyahat, hastalık (ör. Incorvaia C ve ark.
# Eur Ann Allergy Clin Immunol 2010; Kiel MA ve ark. JACI 2013;132:353-60).
SKIP_REASONS: dict[str, str] = {
    "forgot": "Unuttum",
    "side_effect": "Yan etki",
    "travel": "Seyahat / tatil",
    "ran_out": "İlaç bitti",
    "child_refused": "Çocuk istemedi",
    "family_refused": "Aile istemedi",
    "financial": "Ekonomik neden",
    "illness": "Hastalık (ateş, enfeksiyon)",
    "asthma_flare": "Astım kötüleşmesi",
    "oral_lesion": "Ağızda yara / diş tedavisi",
    "doctor_advice": "Hekim önerisiyle ara verildi",
    "no_benefit": "Fayda görmediğimi düşündüm",
    "taste_inconvenient": "Tadı / kullanımı zor",
    "other": "Diğer",
}

MEASUREMENT_KINDS: dict[str, tuple[str, str]] = {
    "fev1_l": ("FEV1", "L"),
    "fev1_pct": ("FEV1 (% beklenen)", "%"),
    "fvc_l": ("FVC", "L"),
    "fev1_fvc": ("FEV1/FVC", "%"),
    "pef": ("PEF (zirve akım)", "L/dk"),
    "feno": ("FeNO", "ppb"),
    "blood_eos": ("Kan eozinofili", "hücre/µL"),
    "total_ige": ("Total IgE", "kU/L"),
}

LOCAL_SIZE_CLASSES: dict[str, str] = {
    "none": "Yok",
    "lt_2_5": "< 2,5 cm",
    "2_5_to_10": "2,5–10 cm",
    "gt_10": "> 10 cm (büyük lokal)",
}
