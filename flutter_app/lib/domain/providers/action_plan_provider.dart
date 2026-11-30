import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/action_plan.dart';

final actionPlanProvider = FutureProvider.autoDispose<ActionPlan?>((ref) async {
  try {
    final r = await DioClient.instance.get(ApiConstants.actionPlan);
    return ActionPlan.fromJson(r.data as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
});

final currentZoneProvider = FutureProvider.autoDispose<CurrentZone?>((ref) async {
  try {
    final r = await DioClient.instance.get(ApiConstants.currentZone);
    return CurrentZone.fromJson(r.data as Map<String, dynamic>);
  } catch (_) {
    return null;
  }
});

class ActionPlanRepo {
  ActionPlanRepo._();

  static Future<ActionPlan> upsert(ActionPlan plan) async {
    final r = await DioClient.instance.post(ApiConstants.actionPlan, data: plan.toJson());
    return ActionPlan.fromJson(r.data as Map<String, dynamic>);
  }
}
