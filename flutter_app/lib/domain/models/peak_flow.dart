class PeakFlow {
  PeakFlow({
    required this.id,
    required this.measuredAt,
    required this.pefValue,
    this.session,
    this.personalBest,
    this.zone,
    this.notes,
  });

  final String id;
  final DateTime measuredAt;
  final int pefValue;
  final String? session; // morning|evening
  final int? personalBest;
  final String? zone; // green|yellow|red
  final String? notes;

  double? get percentOfBest =>
      personalBest != null && personalBest! > 0 ? pefValue / personalBest! : null;

  factory PeakFlow.fromJson(Map<String, dynamic> j) => PeakFlow(
        id: j['id'] as String,
        measuredAt: DateTime.parse(j['measured_at'] as String),
        pefValue: j['pef_value'] as int,
        session: j['session'] as String?,
        personalBest: j['personal_best'] as int?,
        zone: j['zone'] as String?,
        notes: j['notes'] as String?,
      );
}
