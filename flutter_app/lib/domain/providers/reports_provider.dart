import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_error.dart';
import '../../core/network/dio_client.dart';

String _d(DateTime d) => d.toIso8601String().split('T').first;

/// Gönderim sonucu: sunucunun gerçek yanıtı (gönderildi ya da nedeni).
class ReportSendOutcome {
  const ReportSendOutcome(this.ok, this.message, {this.email});
  final bool ok;
  final String message;
  final String? email;
}

class ReportLogItem {
  ReportLogItem({
    required this.sentAt,
    required this.status,
    this.channel,
    this.email,
    this.from,
    this.to,
  });

  factory ReportLogItem.fromJson(Map<String, dynamic> j) => ReportLogItem(
        sentAt: DateTime.parse(j['sent_at'] as String).toLocal(),
        status: (j['status'] as String?) ?? '',
        channel: j['channel'] as String?,
        email: j['doctor_email'] as String?,
        from: j['date_from'] == null ? null : DateTime.parse(j['date_from'] as String),
        to: j['date_to'] == null ? null : DateTime.parse(j['date_to'] as String),
      );

  final DateTime sentAt;
  final String status;
  final String? channel;
  final String? email;
  final DateTime? from;
  final DateTime? to;
}

class ReportsRepo {
  ReportsRepo._();

  static Future<ReportSendOutcome> send({
    required DateTime dateFrom,
    required DateTime dateTo,
    required List<String> include,
    String? doctorEmail,
    String? doctorName,
    bool saveToProfile = false,
    String? note,
  }) async {
    try {
      final res = await DioClient.instance.post(
        ApiConstants.reportsSend,
        data: {
          'date_from': _d(dateFrom),
          'date_to': _d(dateTo),
          'include': include,
          if (doctorEmail != null && doctorEmail.isNotEmpty) 'doctor_email': doctorEmail,
          if (doctorName != null && doctorName.isNotEmpty) 'doctor_name': doctorName,
          'save_to_profile': saveToProfile,
          if (note != null && note.isNotEmpty) 'note': note,
        },
        // PDF oluşturma + e-posta birkaç saniye sürebilir.
        options: Options(receiveTimeout: const Duration(seconds: 60)),
      );
      final j = res.data as Map<String, dynamic>;
      return ReportSendOutcome(
        true,
        (j['message'] as String?) ?? 'Rapor gönderildi.',
        email: j['doctor_email'] as String?,
      );
    } catch (e) {
      return ReportSendOutcome(false, apiErrorMessage(e, fallback: 'Rapor gönderilemedi.'));
    }
  }

  /// PDF baytları — paylaşım/önizleme için. Hata olursa mesajlı istisna atar.
  static Future<Uint8List> pdf({
    required DateTime dateFrom,
    required DateTime dateTo,
    required List<String> include,
    bool share = false,
  }) async {
    try {
      final res = await DioClient.instance.get<List<int>>(
        ApiConstants.reportsPreview,
        queryParameters: {
          'date_from': _d(dateFrom),
          'date_to': _d(dateTo),
          'include': include,
          'share': share,
        },
        options: Options(
          responseType: ResponseType.bytes,
          receiveTimeout: const Duration(seconds: 60),
          listFormat: ListFormat.multi,
        ),
      );
      return Uint8List.fromList(res.data ?? const []);
    } catch (e) {
      throw Exception(apiErrorMessage(e, fallback: 'PDF hazırlanamadı.'));
    }
  }
}

final reportHistoryProvider = FutureProvider.autoDispose<List<ReportLogItem>>((ref) async {
  final res = await DioClient.instance.get(ApiConstants.reportsHistory);
  return (res.data as List)
      .map((e) => ReportLogItem.fromJson(e as Map<String, dynamic>))
      .where((e) => e.status != 'sending')
      .toList();
});
