import 'package:dio/dio.dart';

/// Sunucu/ağ hatasını kullanıcıya gösterilecek Türkçe bir cümleye çevirir.
///
/// Neden gerekli: FastAPI doğrulama hatalarında (422) `detail` bir LİSTE
/// döner; eskiden bu `as String?` ile okunuyordu ve TypeError fırlatıp
/// kayıt butonunu sonsuza dek "yükleniyor"da bırakıyordu. Ağ hatası, nginx
/// hız sınırı (429/503 HTML) gibi JSON olmayan yanıtlar da tek tip
/// "Kayıt başarısız"a düşüyor ve sebebi görünmüyordu.
String apiErrorMessage(Object error, {required String fallback}) {
  if (error is! DioException) return fallback;

  switch (error.type) {
    case DioExceptionType.connectionTimeout:
    case DioExceptionType.sendTimeout:
    case DioExceptionType.receiveTimeout:
      return 'Sunucu yanıt vermedi. İnternet bağlantını kontrol edip tekrar dene.';
    case DioExceptionType.connectionError:
      return 'Sunucuya bağlanılamadı. İnternet bağlantını kontrol edip tekrar dene.';
    case DioExceptionType.badCertificate:
      return 'Güvenli bağlantı kurulamadı (sertifika hatası).';
    case DioExceptionType.cancel:
      return fallback;
    case DioExceptionType.badResponse:
    case DioExceptionType.unknown:
      break;
  }

  final res = error.response;
  if (res == null) {
    return 'Sunucuya bağlanılamadı. İnternet bağlantını kontrol edip tekrar dene.';
  }
  final code = res.statusCode ?? 0;
  final data = res.data;
  final detail = data is Map ? data['detail'] : null;

  if (detail is String && detail.isNotEmpty) return detail;
  if (detail is List && detail.isNotEmpty) {
    return detail.map(_fieldMessage).toSet().join('\n');
  }
  if (code == 429 || code == 503) {
    return 'Çok fazla deneme yapıldı. Lütfen 1 dakika bekleyip tekrar dene.';
  }
  if (code == 413) return 'Gönderilen veri çok büyük.';
  if (code >= 500) {
    return 'Sunucuda geçici bir sorun var. Biraz sonra tekrar dene. (Hata $code)';
  }
  return '$fallback (Hata $code)';
}

const _fieldNames = {
  'email': 'E-posta',
  'password': 'Şifre',
  'first_name': 'Ad',
  'last_name': 'Soyad',
  'birth_date': 'Doğum tarihi',
  'gender': 'Cinsiyet',
  'city': 'Şehir',
  'asthma_type': 'Astım tipi',
  'doctor_name': 'Hekim adı',
  'doctor_email': 'Hekim e-postası',
  'doctor_clinic': 'Klinik / hastane',
  'scoring_tool': 'Değerlendirme aracı',
  'language': 'Dil',
  'role': 'Hesap türü',
};

String _fieldMessage(dynamic item) {
  if (item is! Map) return 'Girilen bilgiler geçersiz.';
  final loc = item['loc'];
  final field = loc is List && loc.isNotEmpty ? loc.last.toString() : '';
  final name = _fieldNames[field] ?? 'Bir alan';
  final type = item['type']?.toString() ?? '';
  final ctx = item['ctx'] is Map ? item['ctx'] as Map : const {};
  switch (type) {
    case 'string_too_short':
      return field == 'password'
          ? 'Şifre en az ${ctx['min_length'] ?? 8} karakter olmalı.'
          : '$name boş bırakılamaz.';
    case 'string_too_long':
      return '$name en fazla ${ctx['max_length']} karakter olabilir.';
    case 'missing':
      return '$name zorunlu.';
    case 'value_error':
      return field.contains('email')
          ? '$name geçerli bir e-posta adresi değil.'
          : '$name geçersiz.';
    case 'date_from_datetime_parsing':
    case 'date_parsing':
    case 'date_type':
      return '$name geçersiz.';
    default:
      return '$name geçersiz.';
  }
}
