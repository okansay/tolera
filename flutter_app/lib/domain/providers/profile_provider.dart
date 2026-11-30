import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';

class UserProfile {
  UserProfile({
    required this.firstName,
    required this.lastName,
    this.city,
    this.provinceCode,
    this.district,
    this.exerciseConsentAt,
    this.doctorName,
    this.doctorEmail,
    this.gender,
    this.consentVersion,
  });

  final String firstName;
  final String lastName;
  final String? city;
  final int? provinceCode;
  final String? district;
  final DateTime? exerciseConsentAt;
  final String? doctorName;
  final String? doctorEmail;

  /// 'female' | 'male' | 'other' | null
  final String? gender;

  bool get isGirl => gender == 'female';

  /// Onaylanan KVKK/tıbbi bilgilendirme metninin sürümü (null: hiç onaylanmamış).
  final String? consentVersion;

  String get fullName => '$firstName $lastName'.trim();

  factory UserProfile.fromJson(Map<String, dynamic> j) => UserProfile(
        firstName: (j['first_name'] ?? '') as String,
        lastName: (j['last_name'] ?? '') as String,
        city: j['city'] as String?,
        provinceCode: (j['province_code'] as num?)?.toInt(),
        district: j['district'] as String?,
        exerciseConsentAt: j['exercise_consent_at'] == null
            ? null
            : DateTime.tryParse(j['exercise_consent_at'] as String),
        doctorName: j['doctor_name'] as String?,
        doctorEmail: j['doctor_email'] as String?,
        gender: j['gender'] as String?,
        consentVersion: j['consent_version'] as String?,
      );
}

/// Cached profile of the currently logged-in user.
/// Refreshed on login + manual ref.invalidate after profile updates.
final profileProvider = FutureProvider<UserProfile?>((ref) async {
  try {
    final r = await DioClient.instance.get(ApiConstants.profile);
    return UserProfile.fromJson(r.data as Map<String, dynamic>);
  } on DioException {
    return null;
  }
});
