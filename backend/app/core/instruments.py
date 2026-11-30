"""Ölçek (anket) kataloğu, uygulama sıklığı ve puanlama motoru.

Kapsam — EAACI'nin AİT sonlanım ölçütleri belgelerinde geçen hasta bildirimli ölçekler:
  * Pfaar O ve ark. Allergy 2014;69:854-67 (rinokonjonktivitte AİT sonlanımları; dokuz alan:
    semptom skoru, ilaç skoru, CSMS, sağlıkla ilişkili yaşam kalitesi, VAS, iyi/kötü günler,
    global değerlendirme ve hasta memnuniyeti, rinit kontrolü, immünolojik belirteçler)
  * Kappen J ve ark. Allergy 2023;78:2835-50 (astımda AİT sonlanımları: ACT, ACQ, AQLQ,
    PAQLQ, CARAT, semptom/kurtarıcı ilaç kullanımı, alevlenme)
  * Sturm GJ ve ark. Allergy 2018;73:744-64 (venom AİT; hastalığa özgü yaşam kalitesi —
    VQLQ/EoO —, adrenalin otoenjektörü yükü, anksiyete/depresyon)
  * Bousquet J ve ark. ARIA-EAACI dijital biyobelirteçler (CSMS, VAS, EQ-5D, iş verimliliği)

Günlükten hesaplanan skorlar (TNSS, TOSS, dSS, dMS, CSMS, VAS, iyi gün) burada değil
`ait_scoring.py` ve günlük özetinde üretilir.

Lisanslı ya da Türkçe geçerlilik çalışması yapılmış ölçeklerin madde METİNLERİ koda
gömülmez: geçerli Türkçe form, lisans/izin alındıktan sonra yönetim panelinden
`instrument_texts` tablosuna yüklenir. Metni yüklenmemiş ölçek "henüz etkin değil" görünür.
Kodda metni olan ölçekler yalnızca Tolera'nın kendi kısa ölçekleri ile GINA semptom kontrolü
ölçütlerinin (dört klinik soru; kendi Türkçe ifademizle) uygulamasıdır.
"""
from __future__ import annotations

from dataclasses import dataclass, field
from statistics import mean
from typing import Any

from app.core.labels import SKIP_REASONS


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
    scoring: str
    higher_is_better: bool
    license: str                               # free | permission_required | licensed
    license_holder: str
    reference: str
    # Uygulama takvimi: ilk uygulama tedavi başlangıcından kaç gün sonra (0 = başlangıçta),
    # sonra kaç günde bir tekrarlanır.
    first_offset_days: int = 0
    interval_days: int = 90
    # Koşul: "asthma" | "atopic_dermatitis" | "allergic_conjunctivitis" (tanı listesinde
    # ya da tedavide işaretli olmalı) | "slit" (dil altı tedavisi olmalı)
    condition: str | None = None
    domain: str = "qol"                        # control | qol | asthma | venom | psych | satisfaction | generic
    eaaci_source: str = ""
    turkish_validation: str | None = None
    cutoffs: dict[str, Any] = field(default_factory=dict)
    required_ids: tuple[str, ...] = ()         # puanlama belirli madde kimliklerine dayanıyorsa
    builtin_text: bool = False

    @property
    def frequency(self) -> str:
        d = self.interval_days
        if d % 365 == 0:
            rep = "yılda bir" if d == 365 else f"{d // 365} yılda bir"
        elif d % 28 == 0 and d < 90:
            rep = "4 haftada bir" if d == 28 else f"{d // 7} haftada bir"
        elif d % 30 == 0 or d in (90, 180):
            rep = f"{round(d / 30)} ayda bir"
        else:
            rep = f"{d} günde bir"
        start = "başlangıçta, sonra " if self.first_offset_days == 0 else f"{round(self.first_offset_days / 30)}. aydan itibaren "
        return start + rep


_EAACI_ARC = "EAACI 2014 AİT sonlanımları (rinokonjonktivit)"
_EAACI_ASTHMA = "EAACI 2023 AİT sonlanımları (astım)"
_EAACI_VIT = "EAACI 2018 venom AİT kılavuzu"
_ARIA_EAACI = "ARIA-EAACI dijital biyobelirteç raporu"

_QOLTECH = "QOL Technologies Ltd. (Prof. E. Juniper)"

CATALOG: dict[str, Instrument] = {
    # ── Aeroalerjen: rinit (± astım) kontrolü ─────────────────────────
    "carat": Instrument(
        code="carat", name="Alerjik Rinit ve Astım Kontrol Testi", short_name="CARAT",
        version="CARAT10", allergen_groups=("aero",), age_min=12, age_max=120,
        respondent="self", n_items=10, scale_min=0, scale_max=3, recall="son 4 hafta",
        scoring="carat", higher_is_better=True, license="free",
        license_holder="CARAT Network (Fonseca JA ve ark.)",
        reference="Fonseca JA ve ark. Allergy 2010;65:1042-8",
        interval_days=28, domain="control", eaaci_source=f"{_EAACI_ARC}; {_EAACI_ASTHMA}",
        turkish_validation="Clin Respir J 2021;15:1186. doi:10.1111/crj.13428",
        cutoffs={"total_controlled_gt": 24, "upper_controlled_gt": 8, "lower_controlled_gt": 15, "mcid": 3.5},
        required_ids=tuple(f"q{i}" for i in range(1, 11)),
    ),
    "caratkids": Instrument(
        code="caratkids", name="Çocuklar için Alerjik Rinit ve Astım Kontrol Testi",
        short_name="CARATKids", version="CARATKids13", allergen_groups=("aero",),
        age_min=6, age_max=12, respondent="child_with_caregiver", n_items=13, scale_min=0,
        scale_max=1, recall="son 4 hafta", scoring="caratkids", higher_is_better=False,
        license="free", license_holder="CARAT Network",
        reference="Borrego LM ve ark. BMC Pediatr 2014;14:34",
        interval_days=28, domain="control", eaaci_source=_EAACI_ARC,
        turkish_validation="J Asthma 2019. doi:10.1080/02770903.2018.1534969",
        cutoffs={"uncontrolled_gt": 3},
    ),
    "rcat": Instrument(
        code="rcat", name="Rinit Kontrol Değerlendirme Testi", short_name="RCAT",
        version="RCAT-6", allergen_groups=("aero",), age_min=12, age_max=120,
        respondent="self", n_items=6, scale_min=1, scale_max=5, recall="son 1 hafta",
        scoring="sum", higher_is_better=True, license="permission_required",
        license_holder="Nathan RA ve ark. (geliştirici)",
        reference="Nathan RA ve ark. J Allergy Clin Immunol 2008;121:1384-91; Schatz M ve ark. Ann Allergy Asthma Immunol 2010;104:118-24",
        interval_days=28, domain="control", eaaci_source=_EAACI_ARC,
        cutoffs={"uncontrolled_le": 21, "mcid": 3},
    ),
    "acs": Instrument(
        code="acs", name="Alerji Kontrol Skoru (semptom + ilaç)", short_name="ACS",
        version="Allergy-Control-SCORE", allergen_groups=("aero",), age_min=12, age_max=120,
        respondent="self", n_items=13, scale_min=0, scale_max=3, recall="son 1 hafta",
        scoring="sum", higher_is_better=False, license="licensed",
        license_holder="Häfner D ve ark. / ALK-Abelló (tescilli)",
        reference="Häfner D ve ark. Allergy 2011;66:629-36",
        interval_days=28, domain="control", eaaci_source=_EAACI_ARC,
    ),
    # ── Aeroalerjen: rinokonjonktivit yaşam kalitesi ──────────────────
    "rqlq_s": Instrument(
        code="rqlq_s", name="Rinokonjonktivit Yaşam Kalitesi Anketi (standart aktiviteler)",
        short_name="RQLQ(S)", version="RQLQ(S)", allergen_groups=("aero",), age_min=18,
        age_max=120, respondent="self", n_items=28, scale_min=0, scale_max=6,
        recall="son 1 hafta", scoring="mean", higher_is_better=False,
        license="permission_required", license_holder=_QOLTECH,
        reference="Juniper EF ve ark. Clin Exp Allergy 1991;21:77-83",
        interval_days=90, eaaci_source=_EAACI_ARC,
        turkish_validation="Allergol Immunopathol 2009. doi:10.1016/j.aller.2009.04.006",
        cutoffs={"mcid": 0.5},
    ),
    "mini_rqlq": Instrument(
        code="mini_rqlq", name="Mini Rinokonjonktivit Yaşam Kalitesi Anketi",
        short_name="Mini-RQLQ", version="MiniRQLQ", allergen_groups=("aero",), age_min=18,
        age_max=120, respondent="self", n_items=14, scale_min=0, scale_max=6,
        recall="son 1 hafta", scoring="mean", higher_is_better=False,
        license="permission_required", license_holder=_QOLTECH,
        reference="Juniper EF ve ark. Clin Exp Allergy 2000;30:132-40",
        interval_days=90, eaaci_source=_EAACI_ARC,
        turkish_validation="Allergol Immunopathol 2009. doi:10.1016/j.aller.2009.04.006",
        cutoffs={"mcid": 0.7},
    ),
    "adol_rqlq": Instrument(
        code="adol_rqlq", name="Ergen Rinokonjonktivit Yaşam Kalitesi Anketi",
        short_name="AdolRQLQ", version="AdolRQLQ", allergen_groups=("aero",), age_min=12,
        age_max=17, respondent="self", n_items=25, scale_min=0, scale_max=6,
        recall="son 1 hafta", scoring="mean", higher_is_better=False,
        license="permission_required", license_holder=_QOLTECH,
        reference="Juniper EF ve ark. J Allergy Clin Immunol 1994;93:413-23",
        interval_days=90, eaaci_source=_EAACI_ARC, cutoffs={"mcid": 0.5},
    ),
    "prqlq": Instrument(
        code="prqlq", name="Pediatrik Rinokonjonktivit Yaşam Kalitesi Anketi",
        short_name="PRQLQ", version="PRQLQ", allergen_groups=("aero",), age_min=6,
        age_max=12, respondent="child_with_caregiver", n_items=23, scale_min=0,
        scale_max=6, recall="son 1 hafta", scoring="mean", higher_is_better=False,
        license="permission_required", license_holder=_QOLTECH,
        reference="Juniper EF ve ark. J Allergy Clin Immunol 1998;101:163-70",
        interval_days=90, eaaci_source=_EAACI_ARC,
        turkish_validation="Türkçe geçerlilik çalışması 2009 (Allergol Immunopathol)",
        cutoffs={"mcid": 0.5},
    ),
    # ── Eşlik eden astım (yalnızca tedavisinde "astım var" işaretli hastalar) ──
    "gina_control": Instrument(
        code="gina_control", name="GINA astım semptom kontrolü (son 4 hafta)",
        short_name="GINA kontrol", version="GINA-4", allergen_groups=("aero",),
        age_min=6, age_max=120, respondent="self", n_items=4, scale_min=0, scale_max=1,
        recall="son 4 hafta", scoring="gina", higher_is_better=False, license="free",
        license_holder="GINA ölçütleri (kaynak gösterilerek; Türkçe ifade Tolera)",
        reference="Global Initiative for Asthma. Global Strategy for Asthma Management and Prevention (güncel rapor), Kutu 2-2",
        interval_days=28, condition="asthma", domain="asthma", eaaci_source=_EAACI_ASTHMA,
        builtin_text=True,
    ),
    "act": Instrument(
        code="act", name="Astım Kontrol Testi", short_name="ACT", version="ACT",
        allergen_groups=("aero",), age_min=12, age_max=120, respondent="self", n_items=5,
        scale_min=1, scale_max=5, recall="son 4 hafta", scoring="sum", higher_is_better=True,
        license="permission_required", license_holder="QualityMetric / GSK",
        reference="Nathan RA ve ark. J Allergy Clin Immunol 2004;113:59-65",
        interval_days=28, condition="asthma", domain="asthma", eaaci_source=_EAACI_ASTHMA,
        turkish_validation="Uysal MA ve ark. Qual Life Res 2013;22:1773-9",
        cutoffs={"uncontrolled_le": 19, "very_poor_le": 15, "mcid": 3},
    ),
    "cact": Instrument(
        code="cact", name="Çocukluk Çağı Astım Kontrol Testi", short_name="c-ACT",
        version="C-ACT", allergen_groups=("aero",), age_min=4, age_max=11,
        respondent="child_with_caregiver", n_items=7, scale_min=0, scale_max=5,
        recall="son 4 hafta", scoring="sum", higher_is_better=True,
        license="permission_required", license_holder="QualityMetric / GSK",
        reference="Liu AH ve ark. J Allergy Clin Immunol 2007;119:817-25",
        interval_days=28, condition="asthma", domain="asthma", eaaci_source=_EAACI_ASTHMA,
        turkish_validation="Sekerel BE ve ark. Qual Life Res 2012;21:685-90",
        cutoffs={"uncontrolled_le": 19},
    ),
    "acq5": Instrument(
        code="acq5", name="Astım Kontrol Anketi (5 madde)", short_name="ACQ-5",
        version="ACQ-5", allergen_groups=("aero",), age_min=6, age_max=120,
        respondent="self", n_items=5, scale_min=0, scale_max=6, recall="son 1 hafta",
        scoring="mean", higher_is_better=False, license="permission_required",
        license_holder=_QOLTECH, reference="Juniper EF ve ark. Eur Respir J 1999;14:902-7",
        interval_days=28, condition="asthma", domain="asthma", eaaci_source=_EAACI_ASTHMA,
        cutoffs={"controlled_le": 0.75, "uncontrolled_ge": 1.5, "mcid": 0.5},
    ),
    "aqlq_s": Instrument(
        code="aqlq_s", name="Astım Yaşam Kalitesi Anketi (standart aktiviteler)",
        short_name="AQLQ(S)", version="AQLQ(S)", allergen_groups=("aero",), age_min=17,
        age_max=120, respondent="self", n_items=32, scale_min=1, scale_max=7,
        recall="son 2 hafta", scoring="mean", higher_is_better=True,
        license="permission_required", license_holder=_QOLTECH,
        reference="Juniper EF ve ark. Chest 1999;115:1265-70",
        interval_days=90, condition="asthma", domain="asthma", eaaci_source=_EAACI_ASTHMA,
        cutoffs={"mcid": 0.5},
    ),
    "mini_aqlq": Instrument(
        code="mini_aqlq", name="Mini Astım Yaşam Kalitesi Anketi", short_name="Mini-AQLQ",
        version="MiniAQLQ", allergen_groups=("aero",), age_min=17, age_max=120,
        respondent="self", n_items=15, scale_min=1, scale_max=7, recall="son 2 hafta",
        scoring="mean", higher_is_better=True, license="permission_required",
        license_holder=_QOLTECH, reference="Juniper EF ve ark. Eur Respir J 1999;14:32-8",
        interval_days=90, condition="asthma", domain="asthma", eaaci_source=_EAACI_ASTHMA,
        cutoffs={"mcid": 0.5},
    ),
    "paqlq": Instrument(
        code="paqlq", name="Pediatrik Astım Yaşam Kalitesi Anketi", short_name="PAQLQ(S)",
        version="PAQLQ(S)", allergen_groups=("aero",), age_min=7, age_max=17,
        respondent="child_with_caregiver", n_items=23, scale_min=1, scale_max=7,
        recall="son 1 hafta", scoring="mean", higher_is_better=True,
        license="permission_required", license_holder=_QOLTECH,
        reference="Juniper EF ve ark. Qual Life Res 1996;5:35-46",
        interval_days=90, condition="asthma", domain="asthma", eaaci_source=_EAACI_ASTHMA,
        cutoffs={"mcid": 0.5},
    ),
    # ── Venom ─────────────────────────────────────────────────────────
    "vqlq": Instrument(
        code="vqlq", name="Vespid (Arı) Alerjisi Yaşam Kalitesi Anketi",
        short_name="VQLQ", version="VQLQ-T", allergen_groups=("venom",), age_min=17,
        age_max=120, respondent="self", n_items=14, scale_min=1, scale_max=7,
        recall="genel", scoring="mean", higher_is_better=False,
        license="permission_required", license_holder="Dr. J.N.G. Oude Elberink (UMCG)",
        reference="Oude Elberink JNG ve ark. J Allergy Clin Immunol 2002;109:162-8",
        interval_days=365, domain="venom", eaaci_source=_EAACI_VIT,
        turkish_validation="Sin BA ve ark. SpringerPlus 2016;5:583. doi:10.1186/s40064-016-2246-x",
        cutoffs={"mcid": 0.5},
    ),
    "eoo": Instrument(
        code="eoo", name="Sonuç Beklentisi (yeniden sokulmada ağır reaksiyon/ölüm beklentisi)",
        short_name="EoO", version="EoO-2", allergen_groups=("venom",), age_min=17,
        age_max=120, respondent="self", n_items=2, scale_min=1, scale_max=7, recall="şu an",
        scoring="mean", higher_is_better=False,
        license="permission_required", license_holder="Dr. J.N.G. Oude Elberink (UMCG)",
        reference="Oude Elberink JNG ve ark. J Allergy Clin Immunol 2002;109:162-8",
        interval_days=365, domain="venom", eaaci_source=_EAACI_VIT,
        turkish_validation="Sin BA ve ark. SpringerPlus 2016 (VQLQ-T ile birlikte)",
    ),
    "chvaqols": Instrument(
        code="chvaqols", name="Çocuk ve Ergenlerde Arı Venomu Alerjisi Yaşam Kalitesi Ölçeği",
        short_name="CHVAQoLS", version="CHVAQoLS", allergen_groups=("venom",), age_min=7,
        age_max=17, respondent="self", n_items=24, scale_min=1, scale_max=5,
        recall="genel", scoring="mean", higher_is_better=False,
        license="permission_required", license_holder="Cichocka-Jarosz E, Brzyski P (Jagiellonian Üniv.)",
        reference="Cichocka-Jarosz E ve ark. Clin Transl Allergy 2013;3:25",
        interval_days=365, domain="venom", eaaci_source=_EAACI_VIT + " (çocuk sürümü literatürden)",
    ),
    "aai_readiness": Instrument(
        code="aai_readiness", name="Acil durum hazırlığı (otoenjektör ve eylem planı)",
        short_name="Acil hazırlık", version="1", allergen_groups=("venom",), age_min=6,
        age_max=120, respondent="self", n_items=5, scale_min=0, scale_max=1,
        recall="son 1 ay", scoring="sum", higher_is_better=True, license="free",
        license_holder="Tolera",
        reference="EAACI 2018 venom kılavuzu ve EAACI anafilaksi kılavuzundaki acil durum seti önerilerine dayalı kontrol listesi",
        interval_days=90, domain="venom", eaaci_source=_EAACI_VIT, builtin_text=True,
        cutoffs={"max": 5},
    ),
    # ── Ruhsal durum (venom kılavuzunda anksiyete/depresyon) ──────────
    "hads": Instrument(
        code="hads", name="Hastane Anksiyete ve Depresyon Ölçeği", short_name="HADS",
        version="HADS", allergen_groups=("venom",), age_min=18, age_max=120,
        respondent="self", n_items=14, scale_min=0, scale_max=3, recall="son 1 hafta",
        scoring="hads", higher_is_better=False, license="licensed",
        license_holder="GL Assessment Ltd.",
        reference="Zigmond AS, Snaith RP. Acta Psychiatr Scand 1983;67:361-70",
        interval_days=180, domain="psych", eaaci_source=_EAACI_VIT,
        turkish_validation="Aydemir Ö ve ark. Türk Psikiyatri Derg 1997;8:280-7",
        # Türkçe geçerlilik çalışmasındaki kesme puanları: anksiyete ≥10, depresyon ≥7
        cutoffs={"anxiety_ge": 10, "depression_ge": 7},
    ),
    "gad7": Instrument(
        code="gad7", name="Yaygın Anksiyete Bozukluğu Ölçeği-7", short_name="GAD-7",
        version="GAD-7", allergen_groups=("venom",), age_min=18, age_max=120,
        respondent="self", n_items=7, scale_min=0, scale_max=3, recall="son 2 hafta",
        scoring="sum", higher_is_better=False, license="free",
        license_holder="Pfizer (izin gerektirmez)",
        reference="Spitzer RL ve ark. Arch Intern Med 2006;166:1092-7",
        interval_days=180, domain="psych", eaaci_source=_EAACI_VIT + " (anksiyete; ölçek literatürden)",
        turkish_validation="Konkan R ve ark. Nöropsikiyatri Arşivi 2013;50:53-8",
        cutoffs={"mild_ge": 5, "moderate_ge": 10, "severe_ge": 15},
    ),
    # ── Genel sağlık ve iş verimliliği (ARIA-EAACI) ──────────────────
    "eq5d5l": Instrument(
        code="eq5d5l", name="EQ-5D-5L genel sağlık durumu", short_name="EQ-5D-5L",
        version="EQ-5D-5L", allergen_groups=("aero", "venom"), age_min=16, age_max=120,
        respondent="self", n_items=6, scale_min=1, scale_max=5, recall="bugün",
        scoring="eq5d", higher_is_better=True, license="licensed",
        license_holder="EuroQol Research Foundation (akademik kullanım için kayıt)",
        reference="Herdman M ve ark. Qual Life Res 2011;20:1727-36",
        interval_days=180, domain="generic", eaaci_source=_ARIA_EAACI,
        turkish_validation="EuroQol resmi Türkçe sürümü",
        required_ids=("mo", "sc", "ua", "pd", "ad", "vas"),
    ),
    "eq5dy": Instrument(
        code="eq5dy", name="EQ-5D-Y (çocuk/genç) genel sağlık durumu", short_name="EQ-5D-Y",
        version="EQ-5D-Y-3L", allergen_groups=("aero", "venom"), age_min=8, age_max=15,
        respondent="self", n_items=6, scale_min=1, scale_max=3, recall="bugün",
        scoring="eq5d", higher_is_better=True, license="licensed",
        license_holder="EuroQol Research Foundation",
        reference="Wille N ve ark. Qual Life Res 2010;19:875-86",
        interval_days=180, domain="generic", eaaci_source=_ARIA_EAACI,
        turkish_validation="EuroQol resmi Türkçe sürümü",
        required_ids=("mo", "sc", "ua", "pd", "ad", "vas"),
    ),
    "wpai_as": Instrument(
        code="wpai_as", name="İş Verimliliği ve Etkinlik Kısıtlılığı — Alerji", short_name="WPAI-AS",
        version="WPAI:AS", allergen_groups=("aero",), age_min=18, age_max=120,
        respondent="self", n_items=6, scale_min=0, scale_max=10, recall="son 7 gün",
        scoring="wpai", higher_is_better=False, license="permission_required",
        license_holder="Reilly Associates (ücretsiz, kayıtla)",
        reference="Reilly MC ve ark. Pharmacoeconomics 1993;4:353-65",
        interval_days=90, domain="generic", eaaci_source=f"{_ARIA_EAACI}; {_EAACI_ARC}",
        turkish_validation="Reilly Associates resmi Türkçe çevirisi",
        required_ids=("q1", "q2", "q3", "q4", "q5", "q6"),
    ),
    # ── Atopik dermatit (tanı listesinde AD varsa) ────────────────────
    # AİT kılavuzlarında AD birincil endikasyon değildir; AD'si olan hastada hastalık seyrini
    # izlemek için HOME (Harmonising Outcome Measures for Eczema) çekirdek ölçekleri kullanılır.
    "poem": Instrument(
        code="poem", name="Hasta Odaklı Egzama Ölçeği", short_name="POEM", version="POEM",
        allergen_groups=("aero", "venom"), age_min=0, age_max=120, respondent="self", n_items=7,
        scale_min=0, scale_max=4, recall="son 1 hafta", scoring="sum", higher_is_better=False,
        license="free", license_holder="University of Nottingham (ücretsiz)",
        reference="Charman CR ve ark. Arch Dermatol 2004;140:1513-9; HOME çekirdek belirti ölçeği",
        interval_days=28, condition="atopic_dermatitis", domain="control",
        eaaci_source="HOME konsensüsü (AD belirtileri)",
        cutoffs={"bands": [(2, "Temiz/neredeyse temiz"), (7, "Hafif"), (16, "Orta"), (24, "Ağır"), (28, "Çok ağır")], "mcid": 3.4},
    ),
    "po_scorad": Instrument(
        code="po_scorad", name="Hasta Odaklı SCORAD", short_name="PO-SCORAD", version="PO-SCORAD",
        allergen_groups=("aero", "venom"), age_min=0, age_max=120, respondent="self", n_items=10,
        scale_min=0, scale_max=10, recall="son 3 gün", scoring="sum", higher_is_better=False,
        license="permission_required", license_holder="Stalder JF ve ark. (PO-SCORAD grubu)",
        reference="Stalder JF ve ark. Allergy 2011;66:1114-21",
        interval_days=28, condition="atopic_dermatitis", domain="control",
        eaaci_source="EAACI/ETFAD AD önerileri",
    ),
    "adct": Instrument(
        code="adct", name="Atopik Dermatit Kontrol Aracı", short_name="ADCT", version="ADCT",
        allergen_groups=("aero", "venom"), age_min=12, age_max=120, respondent="self", n_items=6,
        scale_min=0, scale_max=4, recall="son 1 hafta", scoring="sum", higher_is_better=False,
        license="permission_required", license_holder="Sanofi / Regeneron (Mapi aracılığıyla)",
        reference="Pariser DM ve ark. Curr Med Res Opin 2020;36:367-76",
        interval_days=28, condition="atopic_dermatitis", domain="control",
        eaaci_source="HOME (uzun dönem kontrol)",
        cutoffs={"uncontrolled_ge": 7, "mcid": 5},
    ),
    "dlqi": Instrument(
        code="dlqi", name="Dermatoloji Yaşam Kalitesi İndeksi", short_name="DLQI", version="DLQI",
        allergen_groups=("aero", "venom"), age_min=17, age_max=120, respondent="self", n_items=10,
        scale_min=0, scale_max=3, recall="son 1 hafta", scoring="sum", higher_is_better=False,
        license="permission_required", license_holder="Cardiff University (Finlay AY)",
        reference="Finlay AY, Khan GK. Clin Exp Dermatol 1994;19:210-6",
        interval_days=90, condition="atopic_dermatitis", domain="qol", eaaci_source="HOME (yaşam kalitesi)",
        turkish_validation="Öztürkcan S ve ark. Int J Dermatol 2006;45:1300-7",
        cutoffs={"bands": [(1, "Etkisi yok"), (5, "Hafif etki"), (10, "Orta etki"), (20, "Çok büyük etki"), (30, "Aşırı büyük etki")], "mcid": 4},
    ),
    "cdlqi": Instrument(
        code="cdlqi", name="Çocuk Dermatoloji Yaşam Kalitesi İndeksi", short_name="CDLQI", version="CDLQI",
        allergen_groups=("aero", "venom"), age_min=4, age_max=16, respondent="child_with_caregiver",
        n_items=10, scale_min=0, scale_max=3, recall="son 1 hafta", scoring="sum", higher_is_better=False,
        license="permission_required", license_holder="Cardiff University",
        reference="Lewis-Jones MS, Finlay AY. Br J Dermatol 1995;132:942-9",
        interval_days=90, condition="atopic_dermatitis", domain="qol", eaaci_source="HOME (yaşam kalitesi)",
        cutoffs={"bands": [(1, "Etkisi yok"), (6, "Hafif etki"), (12, "Orta etki"), (18, "Çok büyük etki"), (30, "Aşırı büyük etki")]},
    ),
    "idqol": Instrument(
        code="idqol", name="Bebek Dermatit Yaşam Kalitesi İndeksi", short_name="IDQOL", version="IDQOL",
        allergen_groups=("aero", "venom"), age_min=0, age_max=3, respondent="caregiver", n_items=10,
        scale_min=0, scale_max=3, recall="son 1 hafta", scoring="sum", higher_is_better=False,
        license="permission_required", license_holder="Cardiff University",
        reference="Lewis-Jones MS ve ark. Br J Dermatol 2001;144:104-10",
        interval_days=90, condition="atopic_dermatitis", domain="qol", eaaci_source="HOME (yaşam kalitesi)",
    ),
    # ── SLIT ev uyumu (haftalık öz bildirim) ─────────────────────────
    "slit_adherence": Instrument(
        code="slit_adherence", name="SLIT ilaç uyumu (son 7 gün)", short_name="SLIT uyumu",
        version="1", allergen_groups=("aero",), age_min=0, age_max=120, respondent="self",
        n_items=2, scale_min=0, scale_max=4, recall="son 7 gün", scoring="adherence",
        higher_is_better=True, license="free", license_holder="Tolera",
        reference="Öz bildirimli kaçırılan doz sayısı; SLIT'te uyumsuzluk sık ve tedavi başarısını etkiler (Kiel MA ve ark. JACI 2013;132:353-60)",
        first_offset_days=7, interval_days=7, condition="slit", domain="satisfaction",
        eaaci_source="EAACI AİT kılavuzları (uyumun izlenmesi önerisi)", builtin_text=True,
        required_ids=("missed",),
    ),
    # ── Tedavi memnuniyeti ve global değerlendirme (EAACI 2014, alan vii) ──
    "espia": Instrument(
        code="espia", name="İmmünoterapi Alan Hastalarda Memnuniyet Ölçeği",
        short_name="ESPIA", version="ESPIA-16", allergen_groups=("aero", "venom"),
        age_min=18, age_max=120, respondent="self", n_items=16, scale_min=1, scale_max=5,
        recall="tedavi süresince", scoring="mean", higher_is_better=True,
        license="permission_required", license_holder="Justicia JL ve ark.",
        reference="Justicia JL ve ark. J Allergy Clin Immunol 2013;131:1539-46",
        first_offset_days=90, interval_days=180, domain="satisfaction", eaaci_source=_EAACI_ARC,
    ),
    "tsqm9": Instrument(
        code="tsqm9", name="İlaç Tedavisinden Memnuniyet Anketi (9 madde)", short_name="TSQM-9",
        version="TSQM-9", allergen_groups=("aero", "venom"), age_min=18, age_max=120,
        respondent="self", n_items=9, scale_min=1, scale_max=7, recall="son 2–3 hafta",
        scoring="tsqm9", higher_is_better=True, license="licensed",
        license_holder="IQVIA",
        reference="Bharmal M ve ark. Health Qual Life Outcomes 2009;7:36",
        first_offset_days=90, interval_days=180, domain="satisfaction", eaaci_source=_EAACI_ARC,
        required_ids=tuple(f"q{i}" for i in range(1, 10)),
    ),
    "ait_global": Instrument(
        code="ait_global", name="Tedaviden genel fayda algısı (hasta global değerlendirmesi)",
        short_name="Genel fayda", version="1", allergen_groups=("aero", "venom"),
        age_min=6, age_max=120, respondent="self", n_items=2, scale_min=0, scale_max=10,
        recall="tedavi başından bu yana", scoring="ait_global", higher_is_better=True,
        license="free", license_holder="Tolera",
        reference="Sayısal derecelendirme (NRS); EAACI 2014 alan vii (global değerlendirme)",
        first_offset_days=90, interval_days=90, domain="satisfaction", eaaci_source=_EAACI_ARC,
        builtin_text=True,
    ),
}

YES_NO = [{"value": 0, "label": "Hayır"}, {"value": 1, "label": "Evet"}]

BUILTIN_ITEMS: dict[str, list[dict[str, Any]]] = {
    "ait_global": [
        {"id": "benefit", "text": "İmmünoterapiye başladığından bu yana alerji belirtilerinde ne kadar fayda gördün? (0 = hiç, 10 = tamamen düzeldi)", "min": 0, "max": 10},
        {"id": "burden", "text": "Tedavinin (doz, iğne/damla, kontrol ziyaretleri) günlük hayatına getirdiği yük ne kadar? (0 = hiç yük değil, 10 = çok ağır)", "min": 0, "max": 10, "reverse": True},
    ],
    "gina_control": [
        {"id": "day", "text": "Son 4 haftada gündüz astım belirtilerin (öksürük, hışıltı, nefes darlığı, göğüste sıkışma) haftada 2 kereden fazla oldu mu?", "options": YES_NO},
        {"id": "night", "text": "Son 4 haftada astım yüzünden gece uyandığın oldu mu?", "options": YES_NO},
        {"id": "reliever", "text": "Son 4 haftada belirtiler için kurtarıcı (hızlı etkili) ilacı haftada 2 kereden fazla kullandın mı? (Egzersiz öncesi koruyucu kullanım hariç)", "options": YES_NO},
        {"id": "activity", "text": "Son 4 haftada astım yüzünden herhangi bir etkinliğin (oyun, spor, iş, okul) kısıtlandı mı?", "options": YES_NO},
    ],
    "slit_adherence": [
        {"id": "missed", "text": "Son 7 günde dil altı (SLIT) ilacından kaç doz kaçırdın?",
         "options": [{"value": 0, "label": "0"}, {"value": 1, "label": "1"}, {"value": 2, "label": "2"},
                     {"value": 3, "label": "3"}, {"value": 4, "label": "4 ya da daha fazla"}]},
        {"id": "reasons", "type": "multi", "text": "Kaçırma nedenleri (birden fazla seçebilirsin)",
         "show_if_gt": {"missed": 0},
         "options": [{"value": k, "label": v} for k, v in SKIP_REASONS.items()]},
    ],
    "aai_readiness": [
        {"id": "carry", "text": "Son 1 ayda evden çıkarken adrenalin otoenjektörünü (kalemini) her seferinde yanında taşıdın mı?", "options": YES_NO},
        {"id": "two", "text": "Yanında hekiminin önerdiği sayıda (genellikle 2) otoenjektör var mı?", "options": YES_NO},
        {"id": "expiry", "text": "Otoenjektörünün son kullanma tarihini kontrol ettin mi ve tarih geçerli mi?", "options": YES_NO},
        {"id": "practice", "text": "Son 3 ayda eğitim kalemiyle ya da videoyla nasıl uygulanacağını tekrar ettin mi?", "options": YES_NO},
        {"id": "plan", "text": "Yazılı acil eylem planın var ve yakınların (aile, okul, iş) sokulma olursa ne yapacaklarını biliyor mu?", "options": YES_NO},
    ],
}

# Yorum etiketleri (hasta sonuç ekranı ve rapor)
DOMAIN_LABELS = {
    "control": "Hastalık kontrolü", "qol": "Yaşam kalitesi", "asthma": "Astım",
    "venom": "Arı alerjisi", "psych": "Ruhsal durum", "generic": "Genel sağlık ve iş",
    "satisfaction": "Tedavi memnuniyeti",
}


class ScoringError(ValueError):
    pass


def _ranges(inst: Instrument, items: list[dict[str, Any]] | None) -> dict[str, tuple[float, float]]:
    out: dict[str, tuple[float, float]] = {}
    for it in items or []:
        if it.get("type") == "multi":
            continue
        lo, hi = it.get("min"), it.get("max")
        if (lo is None or hi is None) and it.get("options"):
            vals = [float(o["value"]) for o in it["options"]]
            lo, hi = min(vals), max(vals)
        if lo is not None and hi is not None:
            out[it["id"]] = (float(lo), float(hi))
    return out


def score(
    code: str,
    answers: dict[str, int | float | None],
    items: list[dict[str, Any]] | None = None,
) -> dict[str, Any]:
    """Yanıtları doğrular ve puanlar. `items` verilirse madde bazlı aralık, alan (domain)
    ve ters puanlama (reverse) bilgisi buradan alınır."""
    inst = CATALOG[code]
    if items is None and inst.builtin_text:
        items = BUILTIN_ITEMS.get(code)
    ranges = _ranges(inst, items)
    reverse = {it["id"] for it in items or [] if it.get("reverse")}
    domains = {it["id"]: it["domain"] for it in items or [] if it.get("domain")}

    vals: dict[str, float] = {}
    lists: dict[str, list[str]] = {}
    for k, v in answers.items():
        if v is None:
            continue
        if isinstance(v, list):
            lists[k] = [str(x) for x in v]
            continue
        lo, hi = ranges.get(k, (float(inst.scale_min), float(inst.scale_max)))
        fv = float(v)
        if not (lo <= fv <= hi):
            raise ScoringError(f"{k}: {v} geçersiz ({lo:g}–{hi:g})")
        vals[k] = (hi + lo - fv) if k in reverse else fv

    missing = [r for r in inst.required_ids if r not in vals]
    if inst.scoring == "adherence":
        if missing:
            raise ScoringError("Kaçırılan doz sayısı yanıtlanmalı")
    elif inst.scoring == "wpai":
        employed = vals.get("q1") == 1
        need = ("q1", "q2", "q3", "q4", "q5", "q6") if employed else ("q1", "q6")
        missing = [r for r in need if r not in vals]
        if missing:
            raise ScoringError(f"{inst.short_name}: eksik madde {', '.join(missing)}")
    elif missing:
        raise ScoringError(f"{inst.short_name}: eksik madde {', '.join(missing)}")
    elif len(vals) < inst.n_items:
        raise ScoringError(f"{inst.short_name}: {inst.n_items} maddenin hepsi yanıtlanmalı")

    c = inst.cutoffs
    out: dict[str, Any] = {}
    s = inst.scoring
    if s == "mean":
        out["total"] = round(mean(vals.values()), 2)
    elif s == "sum":
        out["total"] = round(sum(vals.values()), 2)
    elif s == "carat":
        ordered = [vals[f"q{i}"] for i in range(1, 11)]
        upper, lower = sum(ordered[:4]), sum(ordered[4:])
        total = upper + lower
        out.update(
            total=total, upper=upper, lower=lower,
            controlled=total > c["total_controlled_gt"],
            upper_controlled=upper > c["upper_controlled_gt"],
            lower_controlled=lower > c["lower_controlled_gt"],
        )
    elif s == "caratkids":
        total = sum(vals.values())
        out.update(total=total, controlled=total <= c["uncontrolled_gt"])
    elif s == "adherence":
        missed = int(vals["missed"])
        reasons = [r for r in lists.get("reasons", []) if r in SKIP_REASONS] if missed else []
        out.update(total=round((7 - missed) / 7 * 100, 1), missed=missed, at_least=missed >= 4,
                   reasons=reasons)
    elif s == "gina":
        n = int(sum(vals.values()))
        out.update(total=n, level=("well" if n == 0 else "partly" if n <= 2 else "uncontrolled"))
    elif s == "ait_global":
        out.update(total=round(mean(vals.values()), 2), benefit=answers.get("benefit"), burden=answers.get("burden"))
    elif s == "hads":
        a = [v for k, v in vals.items() if domains.get(k) == "A"]
        d = [v for k, v in vals.items() if domains.get(k) == "D"]
        if len(a) != 7 or len(d) != 7:
            raise ScoringError("HADS: 7 anksiyete (A) ve 7 depresyon (D) maddesi gerekli")
        out.update(total=sum(a) + sum(d), anxiety=sum(a), depression=sum(d))
    elif s == "eq5d":
        dims = ["mo", "sc", "ua", "pd", "ad"]
        out.update(profile="".join(str(int(vals[d])) for d in dims), vas=vals["vas"], total=vals["vas"])
    elif s == "wpai":
        out["activity_impairment"] = round(vals["q6"] * 10, 1)
        if vals.get("q1") == 1:
            missed, worked, pres = vals["q2"], vals["q4"], vals["q5"] / 10
            absent = missed / (missed + worked) if (missed + worked) > 0 else 0.0
            out.update(
                absenteeism=round(absent * 100, 1),
                presenteeism=round(pres * 100, 1),
                work_impairment=round((absent + (1 - absent) * pres) * 100, 1),
            )
        out["total"] = out.get("work_impairment", out["activity_impairment"])
    elif s == "tsqm9":
        def tr(ids: list[str], lo: float, hi: float) -> float:
            return round((sum(vals[i] for i in ids) - lo) / (hi - lo) * 100, 1)
        out.update(
            effectiveness=tr(["q1", "q2", "q3"], 3, 21),
            convenience=tr(["q4", "q5", "q6"], 3, 21),
            global_satisfaction=tr(["q7", "q8", "q9"], 3, 17),
        )
        out["total"] = out["global_satisfaction"]
    else:  # pragma: no cover
        raise ScoringError(f"Bilinmeyen puanlama: {s}")

    if domains and s in ("mean", "sum"):
        by: dict[str, list[float]] = {}
        for k, v in vals.items():
            if domains.get(k):
                by.setdefault(domains[k], []).append(v)
        out["domains"] = {d: round(mean(vs), 2) for d, vs in by.items()}
    out["interpretation"] = interpret(code, out)
    return out


def interpret(code: str, sc: dict[str, Any]) -> str | None:
    """Kısa Türkçe yorum (geçerli kesme değerleri olan ölçekler için)."""
    inst = CATALOG[code]
    c, t = inst.cutoffs, sc.get("total")
    if inst.scoring == "carat":
        return "Kontrol altında" if sc["controlled"] else "Kontrol altında değil"
    if inst.scoring == "adherence":
        pct = f"%{sc['total']:.0f}" + (" veya altı" if sc.get("at_least") else "")
        return f"Uyum {pct}" + (" — iyi" if sc["missed"] == 0 else " — hekiminle konuş" if sc["missed"] >= 2 else "")
    if "bands" in c and t is not None:
        for hi, lab in c["bands"]:
            if t <= hi:
                return lab
    if code == "adct" and t is not None:
        return "Kontrol altında değil" if t >= c["uncontrolled_ge"] else "Kontrol altında"
    if inst.scoring == "caratkids":
        return "Kontrol altında" if sc["controlled"] else "Kontrol altında değil"
    if inst.scoring == "gina":
        return {"well": "İyi kontrollü", "partly": "Kısmen kontrollü", "uncontrolled": "Kontrolsüz"}[sc["level"]]
    if code in ("act", "cact") and t is not None:
        if code == "act" and t <= c["very_poor_le"]:
            return "Çok kötü kontrollü"
        return "Kontrol altında değil" if t <= c["uncontrolled_le"] else "Kontrol altında"
    if code == "acq5" and t is not None:
        return "İyi kontrollü" if t <= c["controlled_le"] else ("Kontrolsüz" if t >= c["uncontrolled_ge"] else "Sınırda")
    if code == "rcat" and t is not None:
        return "Kontrol altında değil" if t <= c["uncontrolled_le"] else "Kontrol altında"
    if code == "gad7" and t is not None:
        return ("Ağır" if t >= 15 else "Orta" if t >= 10 else "Hafif" if t >= 5 else "Minimal") + " anksiyete belirtisi"
    if code == "hads":
        parts = []
        parts.append("anksiyete " + ("risk sınırının üstünde" if sc["anxiety"] >= c["anxiety_ge"] else "sınırın altında"))
        parts.append("depresyon " + ("risk sınırının üstünde" if sc["depression"] >= c["depression_ge"] else "sınırın altında"))
        return "HADS: " + ", ".join(parts)
    if code == "aai_readiness" and t is not None:
        return "Hazırlık tam" if t == c["max"] else f"{int(c['max'] - t)} eksik nokta var — hekiminle konuş"
    return None


def catalog_for(age_years: int | None, groups: set[str]) -> list[Instrument]:
    res = []
    for inst in CATALOG.values():
        if groups and not (set(inst.allergen_groups) & groups):
            continue
        if age_years is not None and not (inst.age_min <= age_years <= inst.age_max):
            continue
        res.append(inst)
    return res
