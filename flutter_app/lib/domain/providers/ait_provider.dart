import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../models/ait.dart';
import 'children_provider.dart';

final _dio = DioClient.instance;

/// Seçili profil değişince tüm AİT verisi yeniden çekilsin diye
/// sağlayıcılar selectedProfileProvider'ı izler.

final referenceProvider = FutureProvider<ReferenceData>((ref) async {
  final r = await _dio.get(ApiConstants.reference);
  return ReferenceData((r.data as Map).cast<String, dynamic>());
});

final coursesProvider = FutureProvider.autoDispose<List<AitCourse>>((ref) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.courses, queryParameters: {'include_inactive': true});
  return (r.data as List).map((e) => AitCourse((e as Map).cast<String, dynamic>())).toList();
});

final activeCoursesProvider = Provider.autoDispose<AsyncValue<List<AitCourse>>>((ref) {
  return ref.watch(coursesProvider).whenData((l) => l.where((c) => c.isActive).toList());
});

final dosesProvider =
    FutureProvider.autoDispose.family<List<AitDose>, String?>((ref, courseId) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.doses, queryParameters: {
    'days': 120,
    if (courseId != null) 'course_id': courseId,
  });
  return (r.data as List).map((e) => AitDose((e as Map).cast<String, dynamic>())).toList();
});

final diaryProvider = FutureProvider.autoDispose.family<List<DiaryEntry>, int>((ref, days) async {
  ref.watch(selectedProfileProvider);
  final to = DateTime.now();
  final from = to.subtract(Duration(days: days - 1));
  final r = await _dio.get(ApiConstants.diary,
      queryParameters: {'date_from': isoDate(from), 'date_to': isoDate(to)});
  return (r.data as List).map((e) => DiaryEntry((e as Map).cast<String, dynamic>())).toList();
});

final diarySummaryProvider =
    FutureProvider.autoDispose.family<DiarySummary, int>((ref, days) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.diarySummary, queryParameters: {'days': days});
  return DiarySummary((r.data as Map).cast<String, dynamic>());
});

final todayDiaryProvider = FutureProvider.autoDispose<DiaryEntry?>((ref) async {
  final list = await ref.watch(diaryProvider(1).future);
  final t = isoDate(DateTime.now());
  return list.where((e) => isoDate(e.date) == t).firstOrNull;
});

final reactionsProvider = FutureProvider.autoDispose<List<AitReaction>>((ref) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.reactions);
  return (r.data as List).map((e) => AitReaction((e as Map).cast<String, dynamic>())).toList();
});

final stingsProvider = FutureProvider.autoDispose<List<Sting>>((ref) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.stings);
  return (r.data as List).map((e) => Sting((e as Map).cast<String, dynamic>())).toList();
});

final catalogProvider = FutureProvider.autoDispose<List<Instrument>>((ref) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.qCatalog);
  return (r.data as List).map((e) => Instrument((e as Map).cast<String, dynamic>())).toList();
});

final questionnaireScheduleProvider = FutureProvider.autoDispose<List<ScheduleItem>>((ref) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.qSchedule);
  return (r.data as List).map((e) => ScheduleItem((e as Map).cast<String, dynamic>())).toList();
});

final clinicalProvider = FutureProvider.autoDispose<ClinicalProfile?>((ref) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.clinical);
  return ClinicalProfile((r.data as Map).cast<String, dynamic>());
});

final measurementsProvider = FutureProvider.autoDispose<List<Measurement>>((ref) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.measurements);
  return (r.data as List).map((e) => Measurement((e as Map).cast<String, dynamic>())).toList();
});

final timelineProvider = FutureProvider.autoDispose.family<List<TimelineMonth>, int>((ref, months) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.timeline, queryParameters: {'months': months});
  return ((r.data as Map)['monthly'] as List)
      .map((e) => TimelineMonth((e as Map).cast<String, dynamic>()))
      .toList();
});

final instrumentProvider =
    FutureProvider.autoDispose.family<Instrument, String>((ref, code) async {
  final r = await _dio.get('${ApiConstants.qCatalog}/$code');
  return Instrument((r.data as Map).cast<String, dynamic>());
});

final responsesProvider =
    FutureProvider.autoDispose.family<List<QResponse>, String?>((ref, code) async {
  ref.watch(selectedProfileProvider);
  final r = await _dio.get(ApiConstants.qResponses,
      queryParameters: {if (code != null) 'instrument': code});
  return (r.data as List).map((e) => QResponse((e as Map).cast<String, dynamic>())).toList();
});

class AitRepo {
  AitRepo._();

  static Future<AitCourse> saveCourse(Map<String, dynamic> body, {String? id}) async {
    final r = id == null
        ? await _dio.post(ApiConstants.courses, data: body)
        : await _dio.patch('${ApiConstants.courses}$id', data: body);
    return AitCourse((r.data as Map).cast<String, dynamic>());
  }

  static Future<void> deleteCourse(String id) => _dio.delete('${ApiConstants.courses}$id');

  static Future<AitDose> logDose(Map<String, dynamic> body) async {
    final r = await _dio.post(ApiConstants.doses, data: body);
    return AitDose((r.data as Map).cast<String, dynamic>());
  }

  static Future<void> deleteDose(String id) => _dio.delete('${ApiConstants.doses}$id');

  static Future<DiaryEntry> saveDiary(Map<String, dynamic> body) async {
    final r = await _dio.put(ApiConstants.diary, data: body);
    return DiaryEntry((r.data as Map).cast<String, dynamic>());
  }

  static Future<AitReaction> reportReaction(Map<String, dynamic> body) async {
    final r = await _dio.post(ApiConstants.reactions, data: body);
    return AitReaction((r.data as Map).cast<String, dynamic>());
  }

  static Future<Sting> logSting(Map<String, dynamic> body) async {
    final r = await _dio.post(ApiConstants.stings, data: body);
    return Sting((r.data as Map).cast<String, dynamic>());
  }

  static Future<ClinicalProfile> saveClinical(Map<String, dynamic> body) async {
    final r = await _dio.put(ApiConstants.clinical, data: body);
    return ClinicalProfile((r.data as Map).cast<String, dynamic>());
  }

  static Future<void> addMeasurement(Map<String, dynamic> body) => _dio.post(ApiConstants.measurements, data: body);
  static Future<void> deleteMeasurement(String id) => _dio.delete('${ApiConstants.measurements}$id');

  static Future<void> uploadReactionPhoto(String reactionId, List<int> bytes, String filename, String mime) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes, filename: filename, contentType: DioMediaType.parse(mime)),
    });
    await _dio.post('${ApiConstants.reactions}$reactionId/photos', data: form);
  }

  static Future<void> createPause(String courseId, Map<String, dynamic> body) =>
      _dio.post('${ApiConstants.courses}$courseId/pauses', data: body);
  static Future<void> endPause(String pauseId, Map<String, dynamic> body) =>
      _dio.patch('${ApiConstants.courses}pauses/$pauseId/end', data: body);
  static Future<void> deletePause(String pauseId) => _dio.delete('${ApiConstants.courses}pauses/$pauseId');

  static Future<QResponse> submitQuestionnaire(Map<String, dynamic> body) async {
    final r = await _dio.post(ApiConstants.qResponses, data: body);
    return QResponse((r.data as Map).cast<String, dynamic>());
  }
}
