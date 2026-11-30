import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/aqlq_score.dart';

final latestAqlqProvider = FutureProvider.autoDispose<AqlqScore?>((ref) async {
  try {
    final r = await DioClient.instance.get(ApiConstants.aqlqLatest);
    return AqlqScore.fromJson(r.data as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
});

class AqlqRepo {
  AqlqRepo._();

  static Future<AqlqScore> submit(List<int> answers, {String? notes}) async {
    assert(answers.length == 15);
    final body = <String, dynamic>{};
    for (var i = 0; i < 15; i++) {
      body['q${i + 1}'] = answers[i];
    }
    if (notes != null) body['notes'] = notes;
    final r = await DioClient.instance.post(ApiConstants.aqlq, data: body);
    return AqlqScore.fromJson(r.data as Map<String, dynamic>);
  }
}
