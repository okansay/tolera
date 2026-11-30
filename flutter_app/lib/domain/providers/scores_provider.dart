import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/act_score.dart';

final latestScoreProvider = FutureProvider.autoDispose<ActScore?>((ref) async {
  try {
    final r = await DioClient.instance.get(ApiConstants.scoresLatest);
    return ActScore.fromJson(r.data as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
});

final scoreTrendProvider = FutureProvider.autoDispose<List<ActScore>>((ref) async {
  final r = await DioClient.instance.get(ApiConstants.scoresTrend, queryParameters: {'weeks': 8});
  return (r.data as List).map((j) {
    return ActScore(
      id: '',
      scoredAt: DateTime.parse(j['scored_at'] as String),
      tool: '',
      totalScore: j['total_score'] as num,
      controlLevel: j['control_level'] as String?,
    );
  }).toList();
});

class ScoresRepo {
  ScoresRepo._();

  static Future<ActScore> submitAct({
    required int q1,
    required int q2,
    required int q3,
    required int q4,
    required int q5,
    String? notes,
  }) async {
    final r = await DioClient.instance.post(
      ApiConstants.submitAct,
      data: {'q1': q1, 'q2': q2, 'q3': q3, 'q4': q4, 'q5': q5, 'notes': notes},
    );
    return ActScore.fromJson(r.data as Map<String, dynamic>);
  }
}
