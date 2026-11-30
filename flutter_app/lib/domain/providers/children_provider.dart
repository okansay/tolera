import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/child_profile.dart';

/// List of child profiles for the currently logged-in parent.
/// Returns empty for non-parent users (403 swallowed).
final childrenProvider = FutureProvider.autoDispose<List<ChildProfile>>((ref) async {
  try {
    final r = await DioClient.instance.get(ApiConstants.children);
    return (r.data as List)
        .map((j) => ChildProfile.fromJson(j as Map<String, dynamic>))
        .toList();
  } on DioException {
    return const [];
  }
});

/// Currently selected profile id. `null` = parent's own profile.
class SelectedProfile extends StateNotifier<String?> {
  SelectedProfile() : super(null);
  void select(String? id) => state = id;
}

final selectedProfileProvider =
    StateNotifierProvider<SelectedProfile, String?>((ref) => SelectedProfile());

class ChildrenRepo {
  ChildrenRepo._();

  static Future<ChildProfile> create({
    required String firstName,
    required String lastName,
    required DateTime birthDate,
    String? gender,
    String? asthmaType,
  }) async {
    final r = await DioClient.instance.post(ApiConstants.children, data: {
      'first_name': firstName,
      'last_name': lastName,
      'birth_date': birthDate.toIso8601String().split('T').first,
      if (gender != null) 'gender': gender,
      if (asthmaType != null) 'asthma_type': asthmaType,
    });
    return ChildProfile.fromJson(r.data as Map<String, dynamic>);
  }

  static Future<void> delete(String childId) async {
    await DioClient.instance.delete('${ApiConstants.children}$childId');
  }
}
