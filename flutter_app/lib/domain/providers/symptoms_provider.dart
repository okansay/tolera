import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/symptom.dart';

final symptomsProvider = FutureProvider.autoDispose<List<Symptom>>((ref) async {
  final r = await DioClient.instance.get(
    ApiConstants.symptoms,
    queryParameters: {'days': 30},
  );
  return (r.data as List).map((j) => Symptom.fromJson(j as Map<String, dynamic>)).toList();
});

final triggersProvider = FutureProvider.autoDispose<List<TriggerCount>>((ref) async {
  final r = await DioClient.instance.get(ApiConstants.symptomsTriggers);
  return (r.data as List)
      .map((j) => TriggerCount.fromJson(j as Map<String, dynamic>))
      .toList();
});

/// Today's symptom entry, if any. Returns null when nothing was logged today.
/// Used by the dashboard to show "Bugün kaydedildi ✓" instead of the prompt.
final todaySymptomProvider = FutureProvider.autoDispose<Symptom?>((ref) async {
  try {
    final r = await DioClient.instance.get(ApiConstants.symptomsToday);
    if (r.data == null) return null;
    return Symptom.fromJson(r.data as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
});

class SymptomsRepo {
  SymptomsRepo._();

  static Future<Symptom> create({
    required int cough,
    required int wheeze,
    required int dyspnea,
    required int chestTightness,
    bool nocturnal = false,
    int nocturnalCount = 0,
    List<String>? triggers,
    bool relieverUsed = false,
    int? relieverPuffs,
    int? overallFeeling,
    String? notes,
  }) async {
    final r = await DioClient.instance.post(
      ApiConstants.symptoms,
      data: {
        'cough': cough,
        'wheeze': wheeze,
        'dyspnea': dyspnea,
        'chest_tightness': chestTightness,
        'nocturnal': nocturnal,
        'nocturnal_count': nocturnalCount,
        if (triggers != null) 'triggers': triggers,
        'reliever_used': relieverUsed,
        if (relieverPuffs != null) 'reliever_puffs': relieverPuffs,
        if (overallFeeling != null) 'overall_feeling': overallFeeling,
        if (notes != null) 'notes': notes,
      },
    );
    return Symptom.fromJson(r.data as Map<String, dynamic>);
  }
}
