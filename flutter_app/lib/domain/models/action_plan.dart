/// Astım eylem planı.
///
/// Yapı: Her gün (yeşil) / Kötüleşince (sarı) / Atakta (kırmızı). Alanlar
/// GINA 2024 yazılı eylem planı önerileri, Asthma + Lung UK çocuk eylem
/// planı ve Avustralya Astım El Kitabı (6–11 yaş) ile uyumludur.
/// Yapılandırılmış veri `details` içinde; `*_instructions` metinleri
/// bölge kartında gösterilmek üzere bundan üretilir.
class ActionPlan {
  ActionPlan({
    this.greenInstructions,
    this.greenMedications,
    this.yellowPefThreshold,
    this.yellowInstructions,
    this.yellowMedications,
    this.redPefThreshold,
    this.redInstructions,
    this.redMedications,
    this.emergencyContact,
    this.details,
  });

  final String? greenInstructions;
  final List? greenMedications;
  final int? yellowPefThreshold;
  final String? yellowInstructions;
  final List? yellowMedications;
  final int? redPefThreshold;
  final String? redInstructions;
  final List? redMedications;
  final String? emergencyContact;
  final PlanDetails? details;

  factory ActionPlan.fromJson(Map<String, dynamic> j) => ActionPlan(
        greenInstructions: j['green_instructions'] as String?,
        greenMedications: j['green_medications'] as List?,
        yellowPefThreshold: j['yellow_pef_threshold'] as int?,
        yellowInstructions: j['yellow_instructions'] as String?,
        yellowMedications: j['yellow_medications'] as List?,
        redPefThreshold: j['red_pef_threshold'] as int?,
        redInstructions: j['red_instructions'] as String?,
        redMedications: j['red_medications'] as List?,
        emergencyContact: j['emergency_contact'] as String?,
        details: j['details'] is Map<String, dynamic>
            ? PlanDetails.fromJson(j['details'] as Map<String, dynamic>)
            : null,
      );

  Map<String, dynamic> toJson() => {
        if (greenInstructions != null) 'green_instructions': greenInstructions,
        if (greenMedications != null) 'green_medications': greenMedications,
        'yellow_pef_threshold': yellowPefThreshold,
        if (yellowInstructions != null) 'yellow_instructions': yellowInstructions,
        'red_pef_threshold': redPefThreshold,
        if (redInstructions != null) 'red_instructions': redInstructions,
        if (emergencyContact != null) 'emergency_contact': emergencyContact,
        if (details != null) 'details': details!.toJson(),
      };
}

class PlanMed {
  PlanMed({this.medId, this.name});
  String? medId;
  String? name;

  bool get isEmpty => (name ?? '').trim().isEmpty;

  factory PlanMed.fromJson(Map<String, dynamic>? j) =>
      PlanMed(medId: j?['med_id'] as String?, name: j?['name'] as String?);
  Map<String, dynamic>? toJson() =>
      isEmpty ? null : {if (medId != null) 'med_id': medId, 'name': name!.trim()};
}

class PlanDetails {
  PlanDetails({
    this.personalBest,
    this.mart = false,
    PlanMed? preventer,
    this.preventerMorning,
    this.preventerEvening,
    PlanMed? reliever,
    this.relieverPuffs,
    this.beforeExercise = false,
    this.greenOther,
    this.yellowPefBelow,
    this.yellowPreventerPuffs,
    this.yellowPreventerTimes,
    this.yellowPreventerDays,
    this.yellowRelieverPuffs,
    this.martMaxPerDay,
    this.yellowOther,
    this.redPefBelow,
    this.attackInstructions,
    this.redOther,
    this.reviewedWithDoctor = false,
  })  : preventer = preventer ?? PlanMed(),
        reliever = reliever ?? PlanMed();

  int? personalBest;
  bool mart;
  PlanMed preventer;
  int? preventerMorning;
  int? preventerEvening;
  PlanMed reliever;
  int? relieverPuffs;
  bool beforeExercise;
  String? greenOther;

  int? yellowPefBelow;
  int? yellowPreventerPuffs;
  int? yellowPreventerTimes;
  int? yellowPreventerDays;
  int? yellowRelieverPuffs;
  int? martMaxPerDay;
  String? yellowOther;

  int? redPefBelow;
  String? attackInstructions;
  String? redOther;
  bool reviewedWithDoctor;

  factory PlanDetails.fromJson(Map<String, dynamic> j) {
    final g = (j['green'] as Map<String, dynamic>?) ?? const {};
    final y = (j['yellow'] as Map<String, dynamic>?) ?? const {};
    final r = (j['red'] as Map<String, dynamic>?) ?? const {};
    return PlanDetails(
      personalBest: j['personal_best'] as int?,
      mart: j['mart'] as bool? ?? false,
      reviewedWithDoctor: j['reviewed_with_doctor'] as bool? ?? false,
      preventer: PlanMed.fromJson(g['preventer'] as Map<String, dynamic>?),
      preventerMorning: g['preventer_morning'] as int?,
      preventerEvening: g['preventer_evening'] as int?,
      reliever: PlanMed.fromJson(g['reliever'] as Map<String, dynamic>?),
      relieverPuffs: g['reliever_puffs'] as int?,
      beforeExercise: g['before_exercise'] as bool? ?? false,
      greenOther: g['other'] as String?,
      yellowPefBelow: y['pef_below'] as int?,
      yellowPreventerPuffs: y['preventer_puffs'] as int?,
      yellowPreventerTimes: y['preventer_times'] as int?,
      yellowPreventerDays: y['preventer_days'] as int?,
      yellowRelieverPuffs: y['reliever_puffs'] as int?,
      martMaxPerDay: y['mart_max_per_day'] as int?,
      yellowOther: y['other'] as String?,
      redPefBelow: r['pef_below'] as int?,
      attackInstructions: r['attack_instructions'] as String?,
      redOther: r['other'] as String?,
    );
  }

  static String? _t(String? s) => (s == null || s.trim().isEmpty) ? null : s.trim();

  Map<String, dynamic> toJson() => {
        'personal_best': personalBest,
        'mart': mart,
        'reviewed_with_doctor': reviewedWithDoctor,
        'green': {
          'preventer': preventer.toJson(),
          'preventer_morning': preventerMorning,
          'preventer_evening': preventerEvening,
          'reliever': reliever.toJson(),
          'reliever_puffs': relieverPuffs,
          'before_exercise': beforeExercise,
          'other': _t(greenOther),
        },
        'yellow': {
          'pef_below': yellowPefBelow,
          'preventer_puffs': yellowPreventerPuffs,
          'preventer_times': yellowPreventerTimes,
          'preventer_days': yellowPreventerDays,
          'reliever_puffs': yellowRelieverPuffs,
          'mart_max_per_day': martMaxPerDay,
          'other': _t(yellowOther),
        },
        'red': {
          'pef_below': redPefBelow,
          'attack_instructions': _t(attackInstructions),
          'other': _t(redOther),
        },
      };

  // ── Bölge kartı metinleri ────────────────────────────────────────────

  String greenText() {
    final l = <String>[];
    if (!preventer.isEmpty) {
      l.add('Koruyucu: ${preventer.name} — sabah ${preventerMorning ?? '—'}, akşam ${preventerEvening ?? '—'}. '
          'İyi olsan bile her gün kullan.');
    }
    if (!reliever.isEmpty) {
      l.add('Kurtarıcı: ${reliever.name}${relieverPuffs != null ? ' — $relieverPuffs puf' : ''}, '
          'hışıltı, öksürük, göğüs sıkışması ya da nefes darlığında.');
    }
    if (beforeExercise) l.add('Egzersizden önce kurtarıcı kullan.');
    if (_t(greenOther) != null) l.add(greenOther!.trim());
    return l.isEmpty ? 'Her gün koruyucu ilacını kullan, kurtarıcın yanında olsun.' : l.join('\n');
  }

  String yellowText() {
    final l = <String>[];
    if (mart) {
      l.add('${reliever.isEmpty ? 'MART inhaleri' : reliever.name}: belirti oldukça 1 ek inhalasyon'
          '${martMaxPerDay != null ? ', günde toplam en fazla $martMaxPerDay' : ''}.');
    } else {
      l.add('Kurtarıcı: ${yellowRelieverPuffs ?? relieverPuffs ?? 2}–4 puf, gerekirse 4 saatte bir.');
      if ((yellowPreventerPuffs ?? 0) > 0) {
        l.add('Koruyucuyu artır: $yellowPreventerPuffs puf, günde ${yellowPreventerTimes ?? 2} kez'
            '${yellowPreventerDays != null ? ', $yellowPreventerDays gün' : ''}.');
      }
    }
    if (_t(yellowOther) != null) l.add(yellowOther!.trim());
    l.add('24–48 saatte düzelmezse ya da kurtarıcı 4 saatten sık gerekiyorsa aynı gün hekimine ulaş.');
    return l.join('\n');
  }

  String redText() {
    final custom = _t(attackInstructions);
    final base = custom ??
        (mart
            ? 'Dik oturt, sakin ol. MART inhalerinden 1–3 dakikada 1 inhalasyon, en fazla 6. '
                'Düzelmezse 112\'yi ara.'
            : 'Dik oturt, sakin ol. Kurtarıcıyı hazneyle 30–60 saniyede 1 puf, en fazla 10 puf. '
                'Düzelmezse 112\'yi ara; 10 dk içinde ambulans gelmezse tekrarla.');
    return [base, if (_t(redOther) != null) redOther!.trim()].join('\n');
  }
}

class CurrentZone {
  CurrentZone({required this.zone, this.pefValue, this.personalBest, this.pct, this.instructions});
  final String zone;
  final int? pefValue;
  final int? personalBest;
  final double? pct;
  final String? instructions;

  factory CurrentZone.fromJson(Map<String, dynamic> j) => CurrentZone(
        zone: j['zone'] as String,
        pefValue: j['pef_value'] as int?,
        personalBest: j['personal_best'] as int?,
        pct: (j['pct'] as num?)?.toDouble(),
        instructions: j['instructions'] as String?,
      );
}
