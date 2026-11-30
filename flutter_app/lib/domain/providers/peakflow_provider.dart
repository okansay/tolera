import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/peak_flow.dart';

final peakFlowListProvider = FutureProvider.autoDispose<List<PeakFlow>>((ref) async {
  final r = await DioClient.instance.get(ApiConstants.peakflow);
  return (r.data as List).map((j) => PeakFlow.fromJson(j as Map<String, dynamic>)).toList();
});

final latestPeakFlowProvider = FutureProvider.autoDispose<PeakFlow?>((ref) async {
  try {
    final r = await DioClient.instance.get(ApiConstants.peakflowLatest);
    return PeakFlow.fromJson(r.data as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
});

class PeakFlowRepo {
  PeakFlowRepo._();

  static Future<PeakFlow> create({
    required int pefValue,
    String? session,
    int? personalBest,
    String? notes,
  }) async {
    final r = await DioClient.instance.post(
      ApiConstants.peakflow,
      data: {
        'pef_value': pefValue,
        if (session != null) 'session': session,
        if (personalBest != null) 'personal_best': personalBest,
        if (notes != null) 'notes': notes,
      },
    );
    return PeakFlow.fromJson(r.data as Map<String, dynamic>);
  }
}
