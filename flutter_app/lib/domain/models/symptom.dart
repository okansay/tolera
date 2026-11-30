class Symptom {
  Symptom({
    required this.id,
    required this.recordedAt,
    this.cough = 0,
    this.wheeze = 0,
    this.dyspnea = 0,
    this.chestTightness = 0,
    this.nocturnal = false,
    this.nocturnalCount = 0,
    this.triggers,
    this.relieverUsed = false,
    this.relieverPuffs,
    this.overallFeeling,
    this.notes,
  });

  final String id;
  final DateTime recordedAt;
  final int cough;
  final int wheeze;
  final int dyspnea;
  final int chestTightness;
  final bool nocturnal;
  final int nocturnalCount;
  final List<String>? triggers;
  final bool relievedUsed = false;
  final bool relieverUsed;
  final int? relieverPuffs;
  final int? overallFeeling;
  final String? notes;

  int get severity {
    final values = [cough, wheeze, dyspnea, chestTightness];
    return values.fold<int>(0, (a, b) => a > b ? a : b);
  }

  factory Symptom.fromJson(Map<String, dynamic> j) => Symptom(
        id: j['id'] as String,
        recordedAt: DateTime.parse(j['recorded_at'] as String),
        cough: j['cough'] as int? ?? 0,
        wheeze: j['wheeze'] as int? ?? 0,
        dyspnea: j['dyspnea'] as int? ?? 0,
        chestTightness: j['chest_tightness'] as int? ?? 0,
        nocturnal: j['nocturnal'] as bool? ?? false,
        nocturnalCount: j['nocturnal_count'] as int? ?? 0,
        triggers: (j['triggers'] as List?)?.cast<String>(),
        relieverUsed: j['reliever_used'] as bool? ?? false,
        relieverPuffs: j['reliever_puffs'] as int?,
        overallFeeling: j['overall_feeling'] as int?,
        notes: j['notes'] as String?,
      );
}

class TriggerCount {
  TriggerCount({required this.trigger, required this.count, required this.pct});
  final String trigger;
  final int count;
  final double pct;

  factory TriggerCount.fromJson(Map<String, dynamic> j) => TriggerCount(
        trigger: j['trigger'] as String,
        count: j['count'] as int,
        pct: (j['pct'] as num).toDouble(),
      );
}
