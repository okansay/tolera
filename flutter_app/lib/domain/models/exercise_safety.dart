/// Egzersiz öncesi 3 kademeli güvenlik kapısı.
///
///  • SERT (hard)  → o gün egzersiz açılmaz, aksiyon planına yönlendirilir:
///      - bugün ölçülen PEF kırmızı bölgede, ya da
///      - seans öncesi 3 sorudan biri "evet" (şu an hışıltı/nefes darlığı,
///        son 4 saatte kurtarıcı ilaç, göğüs ağrısı)
///  • YUMUŞAK (soft) → uyarı + ebeveyn onayıyla devam:
///      - bugün ölçülen PEF sarı bölgede, ya da
///      - son 4 haftadaki ACT "kontrolsüz" (ACT ≤15)
///  • BİLGİ → engellemez: ACT hiç yok ya da 28 günden eski → "ACT doldur"
///
/// Bu sınıflandırma klinik karar değil, güvenlik uyarısıdır; eşikler
/// GINA aksiyon planı bölgeleri ve ACT kesme noktalarına dayanır.
library;

enum SafetyTier { ok, soft, hard }

class SafetyQuestion {
  const SafetyQuestion(this.key, this.text);
  final String key;
  final String text;
}

const safetyQuestions = <SafetyQuestion>[
  SafetyQuestion('wheeze', 'Şu an hışıltın, öksürük krizin ya da nefes darlığın var mı?'),
  SafetyQuestion('reliever', 'Son 4 saat içinde kurtarıcı (mavi) ilacını kullandın mı?'),
  SafetyQuestion('chest_pain', 'Göğsünde ağrı ya da sıkışma var mı?'),
];

const safetyReasonText = {
  'pef_red': 'Bugünkü peak flow ölçümün kırmızı bölgede.',
  'q_wheeze': 'Şu an hışıltı, öksürük krizi ya da nefes darlığın var.',
  'q_reliever': 'Son 4 saatte kurtarıcı ilaç kullandın.',
  'q_chest_pain': 'Göğüs ağrısı ya da sıkışman var.',
  'pef_yellow': 'Bugünkü peak flow ölçümün sarı bölgede.',
  'act_uncontrolled': 'Son astım kontrol testi (ACT) sonucun “kontrol altında değil”.',
  'act_stale': 'Son 4 haftada astım kontrol testi (ACT) doldurulmamış.',
};

class SafetyResult {
  const SafetyResult({
    required this.tier,
    required this.reasons,
    required this.answers,
    required this.at,
    this.parentConfirmed = false,
    this.actStale = false,
  });

  final SafetyTier tier;
  final List<String> reasons;
  final Map<String, bool> answers;
  final DateTime at;
  final bool parentConfirmed;

  /// Bilgi düzeyi: ACT eski/yok (engellemez).
  final bool actStale;

  SafetyResult copyWith({bool? parentConfirmed}) => SafetyResult(
        tier: tier,
        reasons: reasons,
        answers: answers,
        at: at,
        parentConfirmed: parentConfirmed ?? this.parentConfirmed,
        actStale: actStale,
      );

  /// Egzersize izin var mı (yumuşakta ebeveyn onayı şart).
  bool get allowsExercise =>
      tier == SafetyTier.ok || (tier == SafetyTier.soft && parentConfirmed);

  Map<String, dynamic> toJson() => {
        'tier': tier.name,
        'reasons': [...reasons, if (actStale) 'act_stale'],
        'answers': answers,
        'parent_confirmed': parentConfirmed,
        'at': at.toUtc().toIso8601String(),
      };

  factory SafetyResult.fromJson(Map<String, dynamic> j) {
    final reasons = ((j['reasons'] as List?) ?? const []).cast<String>();
    return SafetyResult(
      tier: SafetyTier.values.firstWhere((t) => t.name == j['tier'], orElse: () => SafetyTier.ok),
      reasons: reasons.where((r) => r != 'act_stale').toList(),
      answers: Map<String, bool>.from((j['answers'] as Map?) ?? const {}),
      at: DateTime.parse(j['at'] as String).toLocal(),
      parentConfirmed: j['parent_confirmed'] as bool? ?? false,
      actStale: reasons.contains('act_stale'),
    );
  }
}

bool _sameDay(DateTime a, DateTime b) =>
    a.year == b.year && a.month == b.month && a.day == b.day;

/// Saf değerlendirme fonksiyonu (birim test edilebilir).
SafetyResult evaluateSafety({
  required Map<String, bool> answers,
  String? pefZone,
  DateTime? pefAt,
  String? actControlLevel,
  DateTime? actAt,
  DateTime? now,
}) {
  final t = now ?? DateTime.now();
  final hard = <String>[];
  final soft = <String>[];

  final pefToday = pefAt != null && _sameDay(pefAt.toLocal(), t);
  if (pefToday && pefZone == 'red') hard.add('pef_red');
  for (final q in safetyQuestions) {
    if (answers[q.key] == true) hard.add('q_${q.key}');
  }
  if (pefToday && pefZone == 'yellow') soft.add('pef_yellow');

  final actRecent = actAt != null && t.difference(actAt.toLocal()).inDays < 28;
  if (actRecent && actControlLevel == 'uncontrolled') soft.add('act_uncontrolled');

  final tier = hard.isNotEmpty
      ? SafetyTier.hard
      : soft.isNotEmpty
          ? SafetyTier.soft
          : SafetyTier.ok;
  return SafetyResult(
    tier: tier,
    reasons: tier == SafetyTier.hard ? hard : soft,
    answers: answers,
    at: t,
    actStale: !actRecent,
  );
}
