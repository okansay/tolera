/// Defensive num parser — accepts num, num-like string ("5.50"), or null.
/// The backend now returns float, but older payloads might be Decimal-as-string.
num? _toNum(dynamic v) {
  if (v == null) return null;
  if (v is num) return v;
  if (v is String) return num.tryParse(v);
  return null;
}

class AqlqScore {
  AqlqScore({
    required this.id,
    required this.scoredAt,
    this.symptomScore,
    this.activityScore,
    this.emotionalScore,
    this.environmentalScore,
    this.totalScore,
    this.notes,
  });

  final String id;
  final DateTime scoredAt;
  final num? symptomScore;
  final num? activityScore;
  final num? emotionalScore;
  final num? environmentalScore;
  final num? totalScore;
  final String? notes;

  factory AqlqScore.fromJson(Map<String, dynamic> j) => AqlqScore(
        id: j['id'] as String,
        scoredAt: DateTime.parse(j['scored_at'] as String),
        symptomScore: _toNum(j['symptom_score']),
        activityScore: _toNum(j['activity_score']),
        emotionalScore: _toNum(j['emotional_score']),
        environmentalScore: _toNum(j['environmental_score']),
        totalScore: _toNum(j['total_score']),
        notes: j['notes'] as String?,
      );
}
