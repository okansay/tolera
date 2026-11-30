num _toNum(dynamic v) {
  if (v is num) return v;
  if (v is String) {
    final p = num.tryParse(v);
    if (p != null) return p;
  }
  return 0;
}

class ActScore {
  ActScore({
    required this.id,
    required this.scoredAt,
    required this.tool,
    required this.totalScore,
    this.controlLevel,
    this.notes,
  });

  final String id;
  final DateTime scoredAt;
  final String tool; // ACT|ACQ
  final num totalScore;
  final String? controlLevel; // controlled|partial|uncontrolled
  final String? notes;

  factory ActScore.fromJson(Map<String, dynamic> json) => ActScore(
        id: (json['id'] ?? '') as String,
        scoredAt: DateTime.parse(json['scored_at'] as String),
        tool: (json['tool'] ?? '') as String,
        totalScore: _toNum(json['total_score']),
        controlLevel: json['control_level'] as String?,
        notes: json['notes'] as String?,
      );
}

enum ControlLevel { controlled, partial, uncontrolled }

ControlLevel parseControlLevel(String? s) {
  switch (s) {
    case 'controlled':
      return ControlLevel.controlled;
    case 'partial':
      return ControlLevel.partial;
    default:
      return ControlLevel.uncontrolled;
  }
}
