class Medication {
  Medication({
    required this.id,
    required this.name,
    required this.type,
    this.deviceType,
    this.spacer,
    this.usage,
    this.dose,
    this.doseCount,
    this.packSize,
    this.dosesRemaining,
    this.reminderStyle,
    this.frequency,
    this.times,
    this.startDate,
    this.endDate,
    this.notes,
    this.isActive = true,
    this.dailyUse,
    this.daysLeft,
    this.lowStock = false,
  });

  final String id;
  final String name;
  final String type; // controller|reliever|preventer|biologic
  final String? deviceType;
  final String? spacer; // mask | mouthpiece | none (basınçlı sprey)

  /// regular (her gün) | as_needed (kurtarıcı) | both (düzenli + kurtarıcı, MART)
  final String? usage;
  final String? dose;

  /// Bir seferde alınan miktar (puf, inhalasyon, tablet…).
  final int? doseCount;

  /// Kutu/inhaler doz sayısı ve kalan doz; null → stok takibi yok.
  final int? packSize;
  final int? dosesRemaining;

  /// sound | alarm | quiet | off
  final String? reminderStyle;
  final String? frequency;
  final List<String>? times;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? notes;
  final bool isActive;

  // Sunucunun hesapladığı stok tahmini
  final double? dailyUse;
  final double? daysLeft;
  final bool lowStock;

  /// Kullanım şekli; eski kayıtlarda gruptan çıkarılır.
  String get effectiveUsage => usage ?? (type == 'reliever' ? 'as_needed' : 'regular');
  bool get isReliever => effectiveUsage == 'as_needed' || effectiveUsage == 'both';
  bool get isRegular => effectiveUsage == 'regular' || effectiveUsage == 'both';
  bool get tracksStock => packSize != null && dosesRemaining != null;

  factory Medication.fromJson(Map<String, dynamic> json) => Medication(
        id: json['id'] as String,
        name: json['name'] as String,
        type: json['type'] as String,
        deviceType: json['device_type'] as String?,
        spacer: json['spacer'] as String?,
        usage: json['usage'] as String?,
        dose: json['dose'] as String?,
        doseCount: json['dose_count'] as int?,
        packSize: json['pack_size'] as int?,
        dosesRemaining: json['doses_remaining'] as int?,
        reminderStyle: json['reminder_style'] as String?,
        frequency: json['frequency'] as String?,
        times: (json['times'] as List?)?.cast<String>(),
        startDate: json['start_date'] == null ? null : DateTime.parse(json['start_date'] as String),
        endDate: json['end_date'] == null ? null : DateTime.parse(json['end_date'] as String),
        notes: json['notes'] as String?,
        isActive: json['is_active'] as bool? ?? true,
        dailyUse: (json['daily_use'] as num?)?.toDouble(),
        daysLeft: (json['days_left'] as num?)?.toDouble(),
        lowStock: json['low_stock'] as bool? ?? false,
      );

  Map<String, dynamic> toJson() => {
        'name': name,
        'type': type,
        if (deviceType != null) 'device_type': deviceType,
        if (spacer != null) 'spacer': spacer,
        if (usage != null) 'usage': usage,
        if (dose != null) 'dose': dose,
        if (doseCount != null) 'dose_count': doseCount,
        if (packSize != null) 'pack_size': packSize,
        if (dosesRemaining != null) 'doses_remaining': dosesRemaining,
        if (reminderStyle != null) 'reminder_style': reminderStyle,
        if (frequency != null) 'frequency': frequency,
        if (times != null) 'times': times,
        if (startDate != null) 'start_date': startDate!.toIso8601String().split('T').first,
        if (endDate != null) 'end_date': endDate!.toIso8601String().split('T').first,
        if (notes != null) 'notes': notes,
      };
}
