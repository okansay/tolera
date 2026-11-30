"""Ölçek (anket) kataloğu ve puanlama motoru.

Her ölçeğin yapısı (madde sayısı, yanıt aralığı, puanlama, yaş aralığı, lisans durumu)
burada tanımlıdır. Lisanslı ya da Türkçe geçerlilik çalışması yapılmış ölçeklerin
madde METİNLERİ koda gömülmez: geliştiriciden/lisans sahibinden alınan geçerli Türkçe
form, yönetim panelinden `instrument_texts` tablosuna yüklenir. Metni yüklenmemiş
ölçek uygulamada "henüz etkin değil" olarak görünür ve doldurulamaz.

Puanlama yönü `higher_is_better` alanında belirtilir; raporlar buna göre yorumlar.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from statistics import mean
from typing import Any


@dataclass(frozen=True)
class Instrument:
    code: str
    name: str
    short_name: str
    version: str
    allergen_groups: tuple[str, ...]          # ("aero",) | ("venom",) | ("aero","venom")
    age_min: int
    age_max: int
    respondent: str                            # self | caregiver | child_with_caregiver
    n_items: int
    scale_min: int
    scale_max: int
    recall: str
    scoring: str                               # mean | sum | carat | caratkids
    higher_is_better: bool
    frequency: str                             # baseline+3m | weekly | monthly | season
    license: str                               # free | permission_required | licensed
    license_holder: str
    reference: str
    turkish_validation: str | None = None
    cutoffs: dict[str, Any] = field(default_factory=dict)
    builtin_text: bool = False                 # madde metni kodda (yalnızca kendi ölçeklerimiz)


CATALOG: dict[str, Instrument] = {
    # ── Aeroalerjen: kontrol ──────────────────────────────────────────
    "carat": Instrument(
        code="carat", name="Alerjik Rinit ve Astım Kontrol Testi", short_name="CARAT",
        version="CARAT10", allergen_groups=("aero",), age_min=12, age_max=120,
        respondent="self", n_items=10, scale_min=0, scale_max=3, recall="son 4 hafta",
        scoring="carat", higher_is_better=True, frequency="monthly", license="free",
        license_holder="CARAT Network (Fonseca JA ve ark.)",
        reference="Fonseca JA ve ark. Allergy 2010;65:1042-8",
        turkish_validation="Clin Respir J 2021;15:1186. doi:10.1111/crj.13428",
        cutoffs={"total_controlled_gt": 24, "upper_controlled_gt": 8, "lower_controlled_gt": 15},
    ),
    "caratkids": Instrument(
        code="caratkids", name="Çocuklar için Alerjik Rinit ve Astım Kontrol Testi",
        short_name="CARATKids", version="CARATKids13", allergen_groups=("aero",),
        age_min=6, age_max=12, respondent="child_with_caregiver", n_items=13, scale_min=0,
        scale_max=1, recall="son 4 hafta", scoring="caratkids", higher_is_better=False,
        frequency="monthly", license="free", license_holder="CARAT Network",
        reference="Borrego LM ve ark. BMC Pediatr 2014;14:34",
        turkish_validation="J Asthma 2019. doi:10.1080/02770903.2018.1534969",
        cutoffs={"uncontrolled_gt": 3},
    ),
    # ── Aeroalerjen: hayat kalitesi (QOL Technologies) ─────────────────
    "rqlq_s": Instrument(
        code="rqlq_s", name="Rinokonjonktivit Yaşam Kalitesi Anketi (standart aktiviteler)",
        short_name="RQLQ(S)", version="RQLQ(S)", allergen_groups=("aero",), age_min=18,
        age_max=120, respondent="self", n_items=28, scale_min=0, scale_max=6,
        recall="son 1 hafta", scoring="mean", higher_is_better=False,
        frequency="baseline+3m", license="permission_required",
        license_holder="QOL Technologies Ltd. (Prof. E. Juniper)",
        reference="Juniper EF ve ark. Clin Exp Allergy 1991;21:77-83",
        turkish_validation="Allergol Immunopathol 2009. doi:10.1016/j.aller.2009.04.006",
        cutoffs={"mcid": 0.5},
    ),
    "mini_rqlq": Instrument(
        code="mini_rqlq", name="Mini Rinokonjonktivit Yaşam Kalitesi Anketi",
        short_name="Mini-RQLQ", version="MiniRQLQ", allergen_groups=("aero",), age_min=18,
        age_max=120, respondent="self", n_items=14, scale_min=0, scale_max=6,
        recall="son 1 hafta", scoring="mean", higher_is_better=False,
        frequency="baseline+3m", license="permission_required",
        license_holder="QOL Technologies Ltd.",
        reference="Juniper EF ve ark. Clin Exp Allergy 2000;30:132-40",
        turkish_validation="Allergol Immunopathol 2009. doi:10.1016/j.aller.2009.04.006",
        cutoffs={"mcid": 0.7},
    ),
    "adol_rqlq": Instrument(
        code="adol_rqlq", name="Ergen Rinokonjonktivit Yaşam Kalitesi Anketi",
        short_name="AdolRQLQ", version="AdolRQLQ", allergen_groups=("aero",), age_min=12,
        age_max=17, respondent="self", n_items=25, scale_min=0, scale_max=6,
        recall="son 1 hafta", scoring="mean", higher_is_better=False,
        frequency="baseline+3m", license="permission_required",
        license_holder="QOL Technologies Ltd.",
        reference="Juniper EF ve ark. J Allergy Clin Immunol 1994;93:413-23",
        cutoffs={"mcid": 0.5},
    ),
    "prqlq": Instrument(
        code="prqlq", name="Pediatrik Rinokonjonktivit Yaşam Kalitesi Anketi",
        short_name="PRQLQ", version="PRQLQ", allergen_groups=("aero",), age_min=6,
        age_max=12, respondent="child_with_caregiver", n_items=23, scale_min=0,
        scale_max=6, recall="son 1 hafta", scoring="mean", higher_is_better=False,
        frequency="baseline+3m", license="permission_required",
        license_holder="QOL Technologies Ltd.",
        reference="Juniper EF ve ark. J Allergy Clin Immunol 1998;101:163-70",
        turkish_validation="Türkçe geçerlilik çalışması 2009 (Allergol Immunopathol)",
        cutoffs={"mcid": 0.5},
    ),
    # ── Venom ─────────────────────────────────────────────────────────
    "vqlq": Instrument(
        code="vqlq", name="Vespid (Arı) Alerjisi Yaşam Kalitesi Anketi",
        short_name="VQLQ", version="VQLQ-T", allergen_groups=("venom",), age_min=17,
        age_max=120, respondent="self", n_items=14, scale_min=1, scale_max=7,
        recall="genel", scoring="mean", higher_is_better=False,
        frequency="baseline+12m", license="permission_required",
        license_holder="Dr. J.N.G. Oude Elberink (UMCG)",
        reference="Oude Elberink JNG ve ark. J Allergy Clin Immunol 2002;109:162-8",
        turkish_validation="Sin BA ve ark. SpringerPlus 2016;5:583. doi:10.1186/s40064-016-2246-x",
        cutoffs={"mcid": 0.5},
    ),
    "eoo": Instrument(
        code="eoo", name="Sonuç Beklentisi (yeniden sokulmada ağır reaksiyon/ölüm beklentisi)",
        short_name="EoO", version="EoO-2", allergen_groups=("venom",), age_min=17,
        age_max=120, respondent="self", n_items=2, scale_min=1, scale_max=7, recall="şu an",
        scoring="mean", higher_is_better=False, frequency="baseline+12m",
        license="permission_required", license_holder="Dr. J.N.G. Oude Elberink (UMCG)",
        reference="Oude Elberink JNG ve ark. J Allergy Clin Immunol 2002;109:162-8",
        turkish_validation="Sin BA ve ark. SpringerPlus 2016 (VQLQ-T ile birlikte)",
    ),
    # ── Tedavi memnuniyeti ───────────────────────────────────────────
    "espia": Instrument(
        code="espia", name="İmmünoterapi Alan Hastalarda Memnuniyet Ölçeği",
        short_name="ESPIA", version="ESPIA-16", allergen_groups=("aero", "venom"),
        age_min=18, age_max=120, respondent="self", n_items=16, scale_min=1, scale_max=5,
        recall="tedavi süresince", scoring="mean", higher_is_better=True,
        frequency="12m", license="permission_required",
        license_holder="Justicia JL ve ark.",
        reference="Justicia JL ve ark. J Allergy Clin Immunol 2013;131:1539-46",
        turkish_validation=None,
    ),
    # ── Tolera'nın kendi kısa ölçekleri (metin kodda) ───────────────
    "ait_global": Instrument(
        code="ait_global", name="Tedaviden genel fayda algısı",
        short_name="Genel fayda", version="1", allergen_groups=("aero", "venom"),
        age_min=6, age_max=120, respondent="self", n_items=2, scale_min=0, scale_max=10,
        recall="tedavi başından bu yana", scoring="mean", higher_is_better=True,
        frequency="season", license="free", license_holder="Tolera",
        reference="Uygulama içi tek maddelik sayısal derecelendirme (NRS)",
        builtin_text=True,
    ),
}

BUILTIN_ITEMS: dict[str, list[dict[str, Any]]] = {
    "ait_global": [
        {"id": "benefit", "text": "İmmünoterapiye başladığından bu yana alerji belirtilerinde ne kadar fayda gördün? (0 = hiç, 10 = tamamen düzeldi)", "min": 0, "max": 10},
        {"id": "burden", "text": "Tedavinin (doz, iğne/damla, kontrol ziyaretleri) günlük hayatına getirdiği yük ne kadar? (0 = hiç yük değil, 10 = çok ağır)", "min": 0, "max": 10, "reverse": True},
    ],
}


class ScoringError(ValueError):
    pass


def _validate(inst: Instrument, answers: dict[str, int | float]) -> list[float]:
    vals: list[float] = []
    for k, v in answers.items():
        if v is None:
            continue
        if not (inst.scale_min <= float(v) <= inst.scale_max):
            raise ScoringError(f"{k}: {v} geçersiz ({inst.scale_min}–{inst.scale_max})")
        vals.append(float(v))
    if len(vals) < inst.n_items:
        raise ScoringError(f"{inst.short_name}: {inst.n_items} maddenin hepsi yanıtlanmalı")
    return vals


def score(
    code: str,
    answers: dict[str, int | float],
    item_domains: dict[str, str] | None = None,
    reverse_items: set[str] | None = None,
) -> dict[str, Any]:
    inst = CATALOG[code]
    reverse_items = reverse_items or set()
    adj: dict[str, float] = {}
    for k, v in answers.items():
        if v is None:
            continue
        fv = float(v)
        adj[k] = (inst.scale_max + inst.scale_min - fv) if k in reverse_items else fv
    _validate(inst, adj)
    out: dict[str, Any] = {}

    if inst.scoring == "mean":
        out["total"] = round(mean(adj.values()), 2)
    elif inst.scoring == "sum":
        out["total"] = round(sum(adj.values()), 2)
    elif inst.scoring == "carat":
        # Madde sırası q1..q10; q1–q4 üst, q5–q10 alt solunum yolu.
        ordered = [adj[f"q{i}"] for i in range(1, 11)]
        upper, lower = sum(ordered[:4]), sum(ordered[4:])
        total = upper + lower
        c = inst.cutoffs
        out.update(
            total=total, upper=upper, lower=lower,
            controlled=total > c["total_controlled_gt"],
            upper_controlled=upper > c["upper_controlled_gt"],
            lower_controlled=lower > c["lower_controlled_gt"],
        )
    elif inst.scoring == "caratkids":
        total = sum(adj.values())
        out.update(total=total, controlled=total <= inst.cutoffs["uncontrolled_gt"])
    else:  # pragma: no cover
        raise ScoringError(f"Bilinmeyen puanlama: {inst.scoring}")

    if item_domains and inst.scoring in ("mean", "sum"):
        by: dict[str, list[float]] = {}
        for k, v in adj.items():
            d = item_domains.get(k)
            if d:
                by.setdefault(d, []).append(v)
        out["domains"] = {d: round(mean(vs), 2) for d, vs in by.items()}
    return out


def catalog_for(age_years: int | None, groups: set[str]) -> list[Instrument]:
    res = []
    for inst in CATALOG.values():
        if groups and not (set(inst.allergen_groups) & groups):
            continue
        if age_years is not None and not (inst.age_min <= age_years <= inst.age_max):
            continue
        res.append(inst)
    return res
