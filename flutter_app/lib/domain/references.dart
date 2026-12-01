/// Uygulamadaki tüm tıbbi bilgi, skor, eşik ve eylem planlarının kaynakları.
///
/// Apple 1.4.1: tıbbi bilgi sunan her ekranda kaynağa tıklanabilir bağlantı
/// bulunmalı. Ekranlar [Citations] widget'ına buradaki anahtarları verir;
/// "Bilimsel Kaynaklar" sayfası da bu listeden üretilir.
class MedRef {
  const MedRef({
    required this.key,
    required this.short,
    required this.title,
    required this.detail,
    required this.url,
    required this.section,
  });

  final String key;
  final String short; // ekran altı kısa etiket: "Roberts 2018 (EAACI)"
  final String title;
  final String detail;
  final String url;
  final String section;
}

const _pm = 'https://pubmed.ncbi.nlm.nih.gov/';

const kRefSections = <String>[
  'İmmünoterapi kılavuzları',
  'Belirti–ilaç skorları ve takip',
  'Yan etki ve anafilaksi',
  'Astım ve solunum ölçümleri',
  'Ölçekler (kontrol ve hayat kalitesi)',
  'Türkçe geçerlilik çalışmaları',
];

const kMedRefs = <MedRef>[
  // ── İmmünoterapi kılavuzları ──
  MedRef(
    key: 'eaaci_arc',
    short: 'EAACI AİT kılavuzu – rinokonjonktivit (2018)',
    title: 'EAACI Guidelines on Allergen Immunotherapy: Allergic rhinoconjunctivitis',
    detail: 'Roberts G ve ark. Allergy 2018;73:765-98. Endikasyon, SCIT/SLIT uygulaması, süre ve takip.',
    url: 'https://doi.org/10.1111/all.13317',
    section: 'İmmünoterapi kılavuzları',
  ),
  MedRef(
    key: 'eaaci_vit',
    short: 'EAACI venom immünoterapisi kılavuzu (2018)',
    title: 'EAACI Guidelines on Allergen Immunotherapy: Hymenoptera venom allergy',
    detail: 'Sturm GJ ve ark. Allergy 2018;73:744-64. Venom AİT protokolleri, süre, otoenjektör.',
    url: 'https://doi.org/10.1111/all.13262',
    section: 'İmmünoterapi kılavuzları',
  ),
  MedRef(
    key: 'eaaci_asthma',
    short: 'EAACI AİT kılavuzu – astım (2019)',
    title: 'EAACI Guidelines on Allergen Immunotherapy: House dust mite-driven allergic asthma',
    detail: 'Agache I ve ark. Allergy 2019;74:855-73. Astımlı hastada AİT güvenliği ve astım kontrolü.',
    url: '${_pm}31095767/',
    section: 'İmmünoterapi kılavuzları',
  ),
  MedRef(
    key: 'aria_ait',
    short: 'ARIA AİT bakım yolları (2019)',
    title: '2019 ARIA Care pathways for allergen immunotherapy',
    detail: 'Bousquet J ve ark. Allergy 2019;74:2087-102. Tedavi uyumu ve izlem yolları.',
    url: 'https://doi.org/10.1111/all.13805',
    section: 'İmmünoterapi kılavuzları',
  ),
  MedRef(
    key: 'kiel_adherence',
    short: 'Kiel 2013 – AİT uyumu',
    title: 'Real-life compliance and persistence among users of subcutaneous and sublingual allergen immunotherapy',
    detail: 'Kiel MA ve ark. J Allergy Clin Immunol 2013;132:353-60. SLIT/SCIT uyumu ve bırakma nedenleri.',
    url: '${_pm}23651609/',
    section: 'İmmünoterapi kılavuzları',
  ),
  MedRef(
    key: 'durham_ait',
    short: 'Durham 2006 – SLIT etkinliği',
    title: 'Sublingual immunotherapy with once-daily grass allergen tablets: a randomized controlled trial',
    detail: 'Durham SR ve ark. J Allergy Clin Immunol 2006;117:802-9. Günlük dil altı tedavide doz düzeni.',
    url: '${_pm}16630937/',
    section: 'İmmünoterapi kılavuzları',
  ),

  // ── Skorlar ve takip ──
  MedRef(
    key: 'pfaar_csms',
    short: 'EAACI 2014 – AİT sonlanım noktaları (CSMS)',
    title: 'Recommendations for the standardization of clinical outcomes used in allergen immunotherapy trials',
    detail: 'Pfaar O ve ark. Allergy 2014;69:854-67. Günlük belirti (dSS) ve ilaç (dMS) skorları, birleşik skor.',
    url: 'https://doi.org/10.1111/all.12383',
    section: 'Belirti–ilaç skorları ve takip',
  ),
  MedRef(
    key: 'maskair_vas',
    short: 'MASK-air – VAS ve birleşik skorlar',
    title: 'Development and validation of combined symptom-medication scores (MASK-air)',
    detail: 'Sousa-Pinto B ve ark. Allergy 2022;77:2147-62. Görsel analog ölçekler (VAS 0–100).',
    url: 'https://doi.org/10.1111/all.15199',
    section: 'Belirti–ilaç skorları ve takip',
  ),
  MedRef(
    key: 'espia',
    short: 'ESPIA – AİT memnuniyeti',
    title: 'ESPIA: satisfaction with allergen immunotherapy questionnaire',
    detail: 'Justicia JL ve ark. J Allergy Clin Immunol 2013;131:1539-46.',
    url: 'https://doi.org/10.1016/j.jaci.2012.11.049',
    section: 'Belirti–ilaç skorları ve takip',
  ),

  // ── Yan etki ve anafilaksi ──
  MedRef(
    key: 'wao_slit_local',
    short: 'WAO – SLIT lokal yan etki derecelendirmesi',
    title: 'Grading local side effects of sublingual immunotherapy for respiratory allergy',
    detail: 'Passalacqua G ve ark. J Allergy Clin Immunol 2013;132:93-8.',
    url: 'https://doi.org/10.1016/j.jaci.2013.03.039',
    section: 'Yan etki ve anafilaksi',
  ),
  MedRef(
    key: 'wao_systemic',
    short: 'WAO 2024 – sistemik reaksiyon derecelendirmesi',
    title: 'WAO 2024 grading system for systemic allergic reactions',
    detail: 'Turner PJ ve ark. World Allergy Organ J 2024;17:100876.',
    url: 'https://doi.org/10.1016/j.waojou.2024.100876',
    section: 'Yan etki ve anafilaksi',
  ),
  MedRef(
    key: 'eaaci_anaphylaxis',
    short: 'EAACI anafilaksi kılavuzu (2022)',
    title: 'EAACI guidelines: Anaphylaxis (2021 update)',
    detail: 'Muraro A ve ark. Allergy 2022;77:357-77. Adrenalin otoenjektörü, acil eylem planı.',
    url: '${_pm}34343358/',
    section: 'Yan etki ve anafilaksi',
  ),
  MedRef(
    key: 'wao_anaphylaxis',
    short: 'WAO anafilaksi kılavuzu (2020)',
    title: 'World Allergy Organization Anaphylaxis Guidance 2020',
    detail: 'Cardona V ve ark. World Allergy Organ J 2020;13:100472.',
    url: '${_pm}33204386/',
    section: 'Yan etki ve anafilaksi',
  ),

  // ── Astım ve solunum ──
  MedRef(
    key: 'gina',
    short: 'GINA – astım kontrolü',
    title: 'Global Strategy for Asthma Management and Prevention (GINA, güncel rapor)',
    detail: 'Global Initiative for Asthma. Astım belirti kontrolü değerlendirmesi ve eylem planı.',
    url: 'https://ginasthma.org/reports/',
    section: 'Astım ve solunum ölçümleri',
  ),
  MedRef(
    key: 'eaaci_asthma_outcomes',
    short: 'EAACI 2023 – astımda AİT sonlanımları',
    title: 'Standardization of clinical outcomes used in allergen immunotherapy in allergic asthma: An EAACI position paper',
    detail: 'Kappen J ve ark. Allergy 2023;78:2835-50. Atak, akciğer fonksiyonu, kurtarıcı ilaç, biyobelirteçler (FeNO).',
    url: 'https://doi.org/10.1111/all.15817',
    section: 'Astım ve solunum ölçümleri',
  ),
  MedRef(
    key: 'ats_feno',
    short: 'ATS 2011 – FeNO yorumlanması',
    title: 'An official ATS clinical practice guideline: interpretation of exhaled nitric oxide levels (FeNO)',
    detail: 'Dweik RA ve ark. Am J Respir Crit Care Med 2011;184:602-15.',
    url: '${_pm}21885636/',
    section: 'Astım ve solunum ölçümleri',
  ),

  // ── Ölçekler ──
  MedRef(key: 'carat', short: 'CARAT – Fonseca 2010', title: 'CARAT: Control of Allergic Rhinitis and Asthma Test', detail: 'Fonseca JA ve ark. Allergy 2010;65:1042-8.', url: '${_pm}20121755/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'caratkids', short: 'CARATKids – Borrego 2014', title: 'CARATKids: rinit ve astım kontrol testi (çocuk)', detail: 'Borrego LM ve ark. BMC Pediatr 2014;14:34.', url: '${_pm}24502226/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'act', short: 'ACT – Nathan 2004', title: 'Asthma Control Test (ACT)', detail: 'Nathan RA ve ark. J Allergy Clin Immunol 2004;113:59-65.', url: '${_pm}14713908/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'cact', short: 'c-ACT – Liu 2007', title: 'Childhood Asthma Control Test (c-ACT)', detail: 'Liu AH ve ark. J Allergy Clin Immunol 2007;119:817-25.', url: '${_pm}17353040/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'mini_rqlq', short: 'mini-RQLQ – Juniper 2000', title: 'Mini Rhinoconjunctivitis Quality of Life Questionnaire', detail: 'Juniper EF ve ark. Clin Exp Allergy 2000;30:132-40.', url: '${_pm}10606940/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'adol_rqlq', short: 'Adolescent RQLQ – Juniper 1994', title: 'Adolescent Rhinoconjunctivitis Quality of Life Questionnaire', detail: 'Juniper EF ve ark. J Allergy Clin Immunol 1994;93:413-23.', url: '${_pm}8120268/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'prqlq', short: 'PRQLQ – Juniper 1998', title: 'Paediatric Rhinoconjunctivitis Quality of Life Questionnaire', detail: 'Juniper EF ve ark. J Allergy Clin Immunol 1998;101:163-70.', url: '${_pm}9500748/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'mini_aqlq', short: 'mini-AQLQ – Juniper 1999', title: 'Mini Asthma Quality of Life Questionnaire', detail: 'Juniper EF ve ark. Eur Respir J 1999;14:32-8.', url: '${_pm}10489826/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'paqlq', short: 'PAQLQ – Juniper 1996', title: 'Paediatric Asthma Quality of Life Questionnaire', detail: 'Juniper EF ve ark. Qual Life Res 1996;5:35-46.', url: '${_pm}8901365/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'vqlq', short: 'VQLQ – Oude Elberink 2002', title: 'Vespid Allergy Quality of Life Questionnaire (VQLQ) ve EoO', detail: 'Oude Elberink JNG ve ark. J Allergy Clin Immunol 2002;109:162-8.', url: '${_pm}11799384/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'poem', short: 'POEM – Charman 2004', title: 'Patient-Oriented Eczema Measure (POEM)', detail: 'Charman CR ve ark. Arch Dermatol 2004;140:1513-9.', url: '${_pm}15611432/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'dlqi', short: 'DLQI – Finlay 1994', title: 'Dermatology Life Quality Index (DLQI)', detail: 'Finlay AY, Khan GK. Clin Exp Dermatol 1994;19:210-6.', url: '${_pm}8033378/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),
  MedRef(key: 'cdlqi', short: 'CDLQI – Lewis-Jones 1995', title: "Children's Dermatology Life Quality Index (CDLQI)", detail: 'Lewis-Jones MS, Finlay AY. Br J Dermatol 1995;132:942-9.', url: '${_pm}7662573/', section: 'Ölçekler (kontrol ve hayat kalitesi)'),

  // ── Türkçe geçerlilik ──
  MedRef(key: 'tr_carat', short: 'CARAT Türkçe geçerlilik', title: 'CARAT — Türkçe geçerlilik ve güvenilirlik', detail: 'Clin Respir J 2021.', url: 'https://doi.org/10.1111/crj.13428', section: 'Türkçe geçerlilik çalışmaları'),
  MedRef(key: 'tr_caratkids', short: 'CARATKids Türkçe geçerlilik', title: 'CARATKids — Türkçe geçerlilik ve güvenilirlik', detail: 'J Asthma 2019.', url: 'https://doi.org/10.1080/02770903.2018.1534969', section: 'Türkçe geçerlilik çalışmaları'),
  MedRef(key: 'tr_rqlq', short: 'RQLQ Türkçe geçerlilik', title: 'RQLQ ve mini-RQLQ — Türkçe geçerlilik', detail: 'Allergol Immunopathol 2009.', url: 'https://doi.org/10.1016/j.aller.2009.04.006', section: 'Türkçe geçerlilik çalışmaları'),
  MedRef(key: 'tr_act', short: 'ACT Türkçe geçerlilik', title: 'Astım Kontrol Testi — Türkçe geçerlilik', detail: 'Uysal MA ve ark. Qual Life Res 2013;22:1773-9.', url: '${_pm}23143589/', section: 'Türkçe geçerlilik çalışmaları'),
  MedRef(key: 'tr_cact', short: 'c-ACT Türkçe geçerlilik', title: 'Çocukluk Çağı Astım Kontrol Testi — Türkçe geçerlilik', detail: 'Sekerel BE ve ark. Qual Life Res 2012;21:685-90.', url: '${_pm}21792732/', section: 'Türkçe geçerlilik çalışmaları'),
  MedRef(key: 'tr_vqlq', short: 'VQLQ-T Türkçe sürüm', title: 'VQLQ-T — Vespid Alerjisi Yaşam Kalitesi Anketi Türkçe sürümü', detail: 'Sin BA ve ark. SpringerPlus 2016;5:583.', url: 'https://doi.org/10.1186/s40064-016-2246-x', section: 'Türkçe geçerlilik çalışmaları'),
  MedRef(key: 'tr_dlqi', short: 'DLQI Türkçe geçerlilik', title: 'DLQI — Türkçe geçerlilik', detail: 'Öztürkcan S ve ark. Int J Dermatol 2006;45:1300-7.', url: '${_pm}17076710/', section: 'Türkçe geçerlilik çalışmaları'),
];

final Map<String, MedRef> kMedRefByKey = {for (final r in kMedRefs) r.key: r};

/// Ekran → kaynak anahtarları. Yeni tıbbi ekran eklenirse buraya da eklenir.
class ScreenRefs {
  ScreenRefs._();
  static const dashboard = ['eaaci_arc', 'eaaci_vit', 'pfaar_csms'];
  static const diary = ['pfaar_csms', 'maskair_vas', 'gina'];
  static const trends = ['pfaar_csms', 'maskair_vas', 'eaaci_asthma_outcomes', 'gina', 'ats_feno'];
  static const timeline = ['pfaar_csms', 'eaaci_asthma_outcomes', 'gina', 'ats_feno', 'wao_systemic'];
  static const courseForm = ['eaaci_arc', 'eaaci_vit', 'eaaci_asthma'];
  static const courseSlit = ['eaaci_arc', 'aria_ait', 'kiel_adherence', 'wao_slit_local'];
  static const courseScit = ['eaaci_arc', 'eaaci_vit', 'eaaci_asthma', 'wao_systemic'];
  static const dose = ['eaaci_arc', 'eaaci_vit', 'kiel_adherence'];
  static const reaction = ['wao_systemic', 'wao_slit_local', 'eaaci_arc', 'eaaci_vit', 'eaaci_anaphylaxis'];
  static const sting = ['eaaci_vit', 'eaaci_anaphylaxis', 'wao_systemic'];
  static const questionnaires = ['pfaar_csms', 'eaaci_arc', 'eaaci_asthma', 'eaaci_vit'];
  static const clinical = ['eaaci_asthma_outcomes', 'gina', 'ats_feno'];
  static const education = ['eaaci_arc', 'eaaci_vit', 'eaaci_anaphylaxis', 'wao_anaphylaxis', 'gina'];
  static const planAnaphylaxis = ['eaaci_anaphylaxis', 'wao_anaphylaxis'];
  static const planAsthma = ['gina'];
  static const meds = ['aria_ait', 'gina'];
  static const pause = ['eaaci_arc', 'eaaci_vit'];
  static const environment = ['eaaci_arc'];
}
