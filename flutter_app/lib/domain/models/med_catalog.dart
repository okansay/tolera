/// İlaç girişi için sözlük: cihaz formları, ilaç grupları, sıklıklar ve
/// Türkiye'de çocuk astımında sık kullanılan ilaçların kataloğu.
///
/// Amaç aileye teknik soru sormamak: "MDI/DPI" yerine cihazın günlük adı,
/// "tip" yerine ilaçtan (ya da sıklıktan) otomatik çıkarılan grup.
/// Anahtarlar backend `app/core/medication_labels.py` ile aynıdır.
library;

import 'medication.dart';

// ── Cihaz formları ────────────────────────────────────────────────────────

class MedDevice {
  const MedDevice({
    required this.key,
    required this.label,
    required this.hint,
    required this.unit,
    this.askSpacer = false,
    this.maxCount = 4,
  });

  final String key;
  final String label;
  final String hint;

  /// Bir seferde alınan miktarın birimi (puf, inhalasyon, ampul…).
  final String unit;

  /// Basınçlı sprey → "aracı hazne kullanıyor mu?" sorusu.
  final bool askSpacer;
  final int maxCount;
}

const medDevices = <MedDevice>[
  MedDevice(
    key: 'pmdi',
    label: 'Basınçlı sprey',
    hint: 'Üstüne basınca "fıs" diye sprey çıkan pompa inhaler',
    unit: 'puf',
    askSpacer: true,
    maxCount: 8,
  ),
  MedDevice(
    key: 'diskus',
    label: 'Diskus',
    hint: 'Yuvarlak, kolu itilerek açılan toz inhaler',
    unit: 'inhalasyon',
  ),
  MedDevice(
    key: 'turbuhaler',
    label: 'Turbuhaler',
    hint: 'Alt kısmı çevrilerek doldurulan uzun toz inhaler',
    unit: 'inhalasyon',
  ),
  MedDevice(
    key: 'capsule',
    label: 'Kapsüllü',
    hint: 'İçine kapsül takılıp delinen toz inhaler',
    unit: 'kapsül',
  ),
  MedDevice(
    key: 'ellipta',
    label: 'Ellipta',
    hint: 'Kapağı açılınca doz hazırlanan yassı toz inhaler',
    unit: 'inhalasyon',
  ),
  MedDevice(
    key: 'dpi',
    label: 'Diğer toz',
    hint: 'Easyhaler, Forspiro, NEXThaler gibi diğer toz inhalerler',
    unit: 'inhalasyon',
  ),
  MedDevice(
    key: 'respimat',
    label: 'Respimat',
    hint: 'Yavaş, buhar gibi sprey veren inhaler',
    unit: 'puf',
  ),
  MedDevice(
    key: 'nebulizer',
    label: 'Nebülizatör',
    hint: 'Makineyle buhar halinde verilen ilaç (nebül/ampul)',
    unit: 'ampul',
    maxCount: 3,
  ),
  MedDevice(
    key: 'tablet',
    label: 'Tablet',
    hint: 'Çiğneme tableti, tablet ya da granül',
    unit: 'tablet',
    maxCount: 3,
  ),
  MedDevice(
    key: 'syrup',
    label: 'Şurup',
    hint: 'Ölçekle içilen sıvı ilaç',
    unit: 'ml',
    maxCount: 20,
  ),
  MedDevice(
    key: 'injection',
    label: 'İğne',
    hint: 'Deri altı enjeksiyon (biyolojik ilaçlar)',
    unit: 'doz',
    maxCount: 2,
  ),
  MedDevice(
    key: 'nasal',
    label: 'Burun spreyi',
    hint: 'Burun deliklerine sıkılan sprey',
    unit: 'sıkım',
  ),
];

/// Eski kayıtlar (MDI/DPI/oral) yeni anahtarlara eşlenir.
String? normalizeDeviceKey(String? key) => switch (key) {
      'MDI' => 'pmdi',
      'DPI' => 'dpi',
      'oral' => 'tablet',
      _ => key,
    };

MedDevice? deviceFor(String? key) {
  final k = normalizeDeviceKey(key);
  for (final d in medDevices) {
    if (d.key == k) return d;
  }
  return null;
}

// ── Aracı hazne (spacer) ──────────────────────────────────────────────────

class SpacerOption {
  const SpacerOption(this.key, this.label, this.hint);
  final String key;
  final String label;
  final String hint;
}

const spacerOptions = <SpacerOption>[
  SpacerOption('mask', 'Maskeli hazne', 'Yüze oturan maskesi olan tüp'),
  SpacerOption('mouthpiece', 'Ağızlıklı hazne', 'Ağza alınan uçlu tüp'),
  SpacerOption('none', 'Hazne yok', 'Sprey doğrudan ağza'),
];

String spacerLabel(String? key) => switch (key) {
      'mask' => 'maskeli hazne',
      'mouthpiece' => 'ağızlıklı hazne',
      'none' => 'haznesiz',
      _ => '',
    };

/// Listelerde gösterilen kısa form metni: "Basınçlı sprey · maskeli hazne".
String deviceSummary(String? deviceKey, String? spacer) {
  final d = deviceFor(deviceKey);
  if (d == null) return '';
  final s = d.askSpacer ? spacerLabel(spacer) : '';
  return s.isEmpty ? d.label : '${d.label} · $s';
}

// ── Kullanım şekli ────────────────────────────────────────────────────────

class UsageOption {
  const UsageOption(this.key, this.label, this.hint);
  final String key;
  final String label;
  final String hint;
}

const usageOptions = <UsageOption>[
  UsageOption('regular', 'Her gün düzenli', 'Belirli saatlerde, iyi olsa da kullanılır (koruyucu)'),
  UsageOption('as_needed', 'Sadece gerektiğinde', 'Öksürük, hışıltı, nefes darlığında (kurtarıcı)'),
  UsageOption('both', 'Hem düzenli hem gerektiğinde',
      'Aynı inhaler her gün + atakta (MART) — yalnızca hekim önerdiyse'),
];

String usageLabel(String? key) => switch (key) {
      'regular' => 'Her gün düzenli',
      'as_needed' => 'Gerektiğinde',
      'both' => 'Düzenli + gerektiğinde',
      _ => '',
    };

/// Kullanım şeklinden ilaç grubu (sunucudaki `type`).
MedGroup groupForUsage(String usage, String? deviceKey) {
  if (deviceKey == 'injection') return MedGroup.biologic;
  return usage == 'as_needed' ? MedGroup.reliever : MedGroup.controller;
}

// ── Hatırlatma türü ───────────────────────────────────────────────────────

class ReminderStyle {
  const ReminderStyle(this.key, this.label, this.hint, this.icon);
  final String key;
  final String label;
  final String hint;
  final int icon; // Material ikon kod noktası (UI katmanında IconData'ya çevrilir)
}

const reminderStyles = <ReminderStyle>[
  ReminderStyle('sound', 'Bildirim', 'Sesli bildirim + titreşim', 0xe7f4),
  ReminderStyle('alarm', 'Alarm', 'Tam ekran, çalar saat gibi', 0xe855),
  ReminderStyle('quiet', 'Sessiz', 'Sessiz bildirim, ses/titreşim yok', 0xe7f6),
  ReminderStyle('off', 'Kapalı', 'Hatırlatma yok, sadece takip', 0xe7f5),
];

// ── Kutu / inhaler doz sayısı önerileri ───────────────────────────────────

/// Cihaza göre sık görülen kutu doz sayıları (kutunun üzerinde yazar).
List<int> packPresets(String? deviceKey) => switch (normalizeDeviceKey(deviceKey)) {
      'pmdi' => const [120, 200, 60],
      'diskus' => const [60, 28],
      'turbuhaler' => const [60, 120],
      'capsule' => const [30, 60],
      'ellipta' => const [30],
      'dpi' => const [60, 120, 200],
      'respimat' => const [60],
      'nebulizer' => const [20, 10],
      'tablet' => const [28, 30],
      'injection' => const [1, 2],
      'nasal' => const [120, 140, 60],
      _ => const [],
    };

// ── İlaç grubu (eski "tip") ───────────────────────────────────────────────

enum MedGroup { controller, reliever, biologic }

extension MedGroupX on MedGroup {
  String get apiKey => name;
  String get label => switch (this) {
        MedGroup.controller => 'Koruyucu',
        MedGroup.reliever => 'Rahatlatıcı',
        MedGroup.biologic => 'Biyolojik',
      };
  String get explain => switch (this) {
        MedGroup.controller => 'Her gün düzenli kullanılır, atakları önler',
        MedGroup.reliever => 'Nefes darlığında hızlı rahatlatır',
        MedGroup.biologic => 'Ağır astımda düzenli aralıklarla iğne',
      };
}

MedGroup groupFromApi(String? type) => switch (type) {
      'reliever' => MedGroup.reliever,
      'biologic' => MedGroup.biologic,
      _ => MedGroup.controller, // controller | preventer
    };

/// Katalogda olmayan ilaç için grup tahmini.
MedGroup inferGroup({required String? deviceKey, required String frequency}) {
  if (frequency == 'as_needed') return MedGroup.reliever;
  if (deviceKey == 'injection') return MedGroup.biologic;
  return MedGroup.controller;
}

// ── Sıklık ────────────────────────────────────────────────────────────────

class MedFrequency {
  const MedFrequency(this.key, this.label, {this.slots, this.intervalDays});
  final String key;
  final String label;

  /// Günlük hatırlatma sayısı; null → gerektiğinde (saat yok).
  final int? slots;

  /// Günlük değilse kaç günde bir (hafta/2 hafta/4 hafta).
  final int? intervalDays;

  bool get isInterval => intervalDays != null;
}

const medFrequencies = <MedFrequency>[
  MedFrequency('daily', 'Günde 1', slots: 1),
  MedFrequency('twice_daily', 'Günde 2', slots: 2),
  MedFrequency('three_times_daily', 'Günde 3', slots: 3),
  MedFrequency('as_needed', 'Gerektiğinde'),
  MedFrequency('weekly', 'Haftada 1', slots: 1, intervalDays: 7),
  MedFrequency('every_2_weeks', '2 haftada 1', slots: 1, intervalDays: 14),
  MedFrequency('every_4_weeks', '4 haftada 1', slots: 1, intervalDays: 28),
];

/// Eski anahtarlar da çözülür (four_times_daily, monthly).
MedFrequency frequencyFor(String? key) {
  for (final f in medFrequencies) {
    if (f.key == key) return f;
  }
  return switch (key) {
    'four_times_daily' => const MedFrequency('four_times_daily', 'Günde 4', slots: 4),
    'monthly' => const MedFrequency('monthly', 'Ayda 1', slots: 1, intervalDays: 28),
    _ => medFrequencies[1],
  };
}

String frequencyLabel(String? key) => key == null ? '—' : frequencyFor(key).label;

/// İlacın verilen gün dozu var mı? Günlük ilaçlarda her gün; haftalık /
/// 2-4 haftalık ilaçlarda başlangıç (sonraki doz) tarihinden itibaren
/// aralığın katı olan günlerde.
bool isDueOn(Medication m, DateTime day) {
  final f = frequencyFor(m.frequency);
  if (!f.isInterval) return true;
  final start = m.startDate;
  if (start == null) return true; // tarih yoksa her gün göster (eski kayıt)
  final d0 = DateTime(start.year, start.month, start.day);
  final d1 = DateTime(day.year, day.month, day.day);
  final diff = d1.difference(d0).inDays;
  return diff >= 0 && diff % f.intervalDays! == 0;
}

/// Aralıklı ilacın bugünden itibaren sonraki doz günleri.
List<DateTime> nextDueDates(Medication m, DateTime from, {int count = 4}) {
  final f = frequencyFor(m.frequency);
  final start = m.startDate;
  if (!f.isInterval || start == null) return const [];
  var d = DateTime(start.year, start.month, start.day);
  final today = DateTime(from.year, from.month, from.day);
  while (d.isBefore(today)) {
    d = d.add(Duration(days: f.intervalDays!));
  }
  return [for (var i = 0; i < count; i++) d.add(Duration(days: f.intervalDays! * i))];
}

// ── Doz metni ("2 puf · 125 mcg") ─────────────────────────────────────────

String composeDose(int count, String unit, String strength) {
  final s = strength.trim();
  return s.isEmpty ? '$count $unit' : '$count $unit · $s';
}

/// Kaydedilmiş doz metninden sayı ve güç bilgisini çıkarır.
({int? count, String strength}) parseDose(String? dose) {
  if (dose == null || dose.trim().isEmpty) return (count: null, strength: '');
  final parts = dose.split('·');
  final m = RegExp(r'^\s*(\d+)').firstMatch(parts.first);
  final count = m == null ? null : int.tryParse(m.group(1)!);
  final strength = parts.length > 1 ? parts.sublist(1).join('·').trim() : '';
  return (count: count, strength: strength);
}

// ── Katalog ───────────────────────────────────────────────────────────────

class CatalogDrug {
  const CatalogDrug({
    required this.name,
    required this.generic,
    required this.device,
    required this.group,
    required this.count,
    required this.frequency,
    this.aliases = const [],
    this.note,
    this.mart = false,
  });

  final String name;
  final String generic;
  final String device;
  final MedGroup group;

  /// Tipik tek seferlik miktar (aile değiştirebilir — doz hekimin önerisidir).
  final int count;
  final String frequency;
  final List<String> aliases;
  final String? note;

  /// Budesonid/beklometazon + formoterol: hem düzenli hem kurtarıcı (MART)
  /// olarak kullanılabilir.
  final bool mart;

  String get usage => frequency == 'as_needed' ? 'as_needed' : 'regular';
}

const _c = MedGroup.controller;
const _r = MedGroup.reliever;
const _b = MedGroup.biologic;

/// Türkiye'de çocuk astımında sık reçetelenen ürünler. Doz/sıklık yalnızca
/// başlangıç önerisidir; ekranda "hekiminizin önerdiği dozu girin" yazar.
const medCatalog = <CatalogDrug>[
  // Rahatlatıcılar
  CatalogDrug(name: 'Ventolin İnhaler', generic: 'salbutamol', device: 'pmdi',
      group: _r, count: 2, frequency: 'as_needed', aliases: ['salbutamol', 'ventolin']),
  CatalogDrug(name: 'Ventolin Nebül', generic: 'salbutamol', device: 'nebulizer',
      group: _r, count: 1, frequency: 'as_needed', aliases: ['salbutamol', 'ventolin']),
  CatalogDrug(name: 'Buventol Easyhaler', generic: 'salbutamol', device: 'dpi',
      group: _r, count: 1, frequency: 'as_needed', aliases: ['salbutamol']),
  CatalogDrug(name: 'Atrovent Nebül', generic: 'ipratropium', device: 'nebulizer',
      group: _r, count: 1, frequency: 'as_needed'),
  CatalogDrug(name: 'Combivent Nebül', generic: 'ipratropium + salbutamol',
      device: 'nebulizer', group: _r, count: 1, frequency: 'as_needed'),
  // İnhale steroidler
  CatalogDrug(name: 'Flixotide İnhaler', generic: 'flutikazon propiyonat', device: 'pmdi',
      group: _c, count: 2, frequency: 'twice_daily', aliases: ['flutikazon', 'evohaler']),
  CatalogDrug(name: 'Flixotide Diskus', generic: 'flutikazon propiyonat', device: 'diskus',
      group: _c, count: 1, frequency: 'twice_daily', aliases: ['flutikazon']),
  CatalogDrug(name: 'Pulmicort Nebül', generic: 'budesonid', device: 'nebulizer',
      group: _c, count: 1, frequency: 'twice_daily', aliases: ['budesonid', 'budecort']),
  CatalogDrug(name: 'Pulmicort Turbuhaler', generic: 'budesonid', device: 'turbuhaler',
      group: _c, count: 1, frequency: 'twice_daily', aliases: ['budesonid']),
  CatalogDrug(name: 'Inflacort İnhaler', generic: 'budesonid', device: 'pmdi',
      group: _c, count: 2, frequency: 'twice_daily', aliases: ['budesonid']),
  CatalogDrug(name: 'Miflonide Breezhaler', generic: 'budesonid', device: 'capsule',
      group: _c, count: 1, frequency: 'twice_daily', aliases: ['budesonid']),
  CatalogDrug(name: 'Alvesco İnhaler', generic: 'siklesonid', device: 'pmdi',
      group: _c, count: 1, frequency: 'daily', aliases: ['siklesonid']),
  // Steroid + uzun etkili
  CatalogDrug(name: 'Seretide İnhaler', generic: 'salmeterol + flutikazon', device: 'pmdi',
      group: _c, count: 2, frequency: 'twice_daily', aliases: ['evohaler', 'salmeterol']),
  CatalogDrug(name: 'Seretide Diskus', generic: 'salmeterol + flutikazon', device: 'diskus',
      group: _c, count: 1, frequency: 'twice_daily', aliases: ['salmeterol']),
  CatalogDrug(name: 'Airflusal Forspiro', generic: 'salmeterol + flutikazon', device: 'dpi',
      group: _c, count: 1, frequency: 'twice_daily', aliases: ['salmeterol']),
  CatalogDrug(name: 'Symbicort Turbuhaler', generic: 'budesonid + formoterol',
      device: 'turbuhaler', group: _c, count: 1, frequency: 'twice_daily',
      aliases: ['formoterol', 'budesonid'], mart: true,
      note: 'Hekiminiz önerdiyse hem düzenli hem atakta (MART) kullanılır.'),
  CatalogDrug(name: 'Rilast Turbuhaler', generic: 'budesonid + formoterol',
      device: 'turbuhaler', group: _c, count: 1, frequency: 'twice_daily',
      aliases: ['formoterol', 'budesonid'], mart: true),
  CatalogDrug(name: 'Foster İnhaler', generic: 'beklometazon + formoterol', device: 'pmdi',
      group: _c, count: 1, frequency: 'twice_daily', aliases: ['beklometazon', 'formoterol'],
      mart: true),
  CatalogDrug(name: 'Relvar Ellipta', generic: 'flutikazon furoat + vilanterol',
      device: 'ellipta', group: _c, count: 1, frequency: 'daily', aliases: ['vilanterol']),
  CatalogDrug(name: 'Spiriva Respimat', generic: 'tiotropium', device: 'respimat',
      group: _c, count: 2, frequency: 'daily', aliases: ['tiotropium']),
  // Lökotrien reseptör antagonistleri
  CatalogDrug(name: 'Singulair', generic: 'montelukast', device: 'tablet',
      group: _c, count: 1, frequency: 'daily', aliases: ['montelukast']),
  CatalogDrug(name: 'Montelukast (eşdeğer)', generic: 'montelukast', device: 'tablet',
      group: _c, count: 1, frequency: 'daily',
      aliases: ['montelukast', 'notta', 'montiget', 'montelo', 'romilast', 'airlukast']),
  // Biyolojikler
  CatalogDrug(name: 'Xolair', generic: 'omalizumab', device: 'injection',
      group: _b, count: 1, frequency: 'every_4_weeks', aliases: ['omalizumab']),
  CatalogDrug(name: 'Nucala', generic: 'mepolizumab', device: 'injection',
      group: _b, count: 1, frequency: 'every_4_weeks', aliases: ['mepolizumab']),
  CatalogDrug(name: 'Dupixent', generic: 'dupilumab', device: 'injection',
      group: _b, count: 1, frequency: 'every_2_weeks', aliases: ['dupilumab']),
  // Burun spreyleri (alerjik rinit eşlik ediyorsa)
  CatalogDrug(name: 'Avamys', generic: 'flutikazon furoat', device: 'nasal',
      group: _c, count: 1, frequency: 'daily'),
  CatalogDrug(name: 'Nasonex', generic: 'mometazon', device: 'nasal',
      group: _c, count: 1, frequency: 'daily', aliases: ['mometazon']),
];

String _fold(String s) {
  const map = {
    'ç': 'c', 'ğ': 'g', 'ı': 'i', 'İ': 'i', 'ö': 'o', 'ş': 's', 'ü': 'u',
    'â': 'a', 'î': 'i', 'û': 'u',
  };
  final lower = s.replaceAll('İ', 'i').replaceAll('I', 'ı').toLowerCase();
  final b = StringBuffer();
  for (final ch in lower.split('')) {
    b.write(map[ch] ?? ch);
  }
  return b.toString();
}

/// Ad, etken madde ve diğer adlarda arar; ad başı eşleşmeler önce gelir.
List<CatalogDrug> searchCatalog(String query, {int limit = 6}) {
  final q = _fold(query.trim());
  if (q.length < 2) return const [];
  final starts = <CatalogDrug>[];
  final contains = <CatalogDrug>[];
  for (final d in medCatalog) {
    final name = _fold(d.name);
    final hay = [name, _fold(d.generic), ...d.aliases.map(_fold)];
    if (name.startsWith(q) || name.split(' ').any((w) => w.startsWith(q))) {
      starts.add(d);
    } else if (hay.any((h) => h.contains(q))) {
      contains.add(d);
    }
  }
  return [...starts, ...contains].take(limit).toList();
}

CatalogDrug? catalogByName(String name) {
  final n = _fold(name.trim());
  for (final d in medCatalog) {
    if (_fold(d.name) == n) return d;
  }
  return null;
}
