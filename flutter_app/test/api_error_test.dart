import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nefestal/core/network/api_error.dart';
import 'package:nefestal/domain/providers/auth_provider.dart';

DioException _resp(int code, dynamic data) {
  final req = RequestOptions(path: '/api/v1/auth/register');
  return DioException(
    requestOptions: req,
    type: DioExceptionType.badResponse,
    response: Response(requestOptions: req, statusCode: code, data: data),
  );
}

void main() {
  test('422 doğrulama listesi Türkçe cümleye çevrilir (eskiden TypeError)', () {
    final msg = apiErrorMessage(
      _resp(422, {
        'detail': [
          {'type': 'string_too_short', 'loc': ['body', 'password'], 'ctx': {'min_length': 8}},
          {'type': 'value_error', 'loc': ['body', 'doctor_email']},
        ],
      }),
      fallback: 'Kayıt başarısız',
    );
    expect(msg, contains('Şifre en az 8 karakter'));
    expect(msg, contains('Hekim e-postası geçerli bir e-posta adresi değil'));
  });

  test('409 metin detayı aynen gösterilir', () {
    expect(
      apiErrorMessage(_resp(409, {'detail': 'Bu e-posta zaten kayıtlı'}), fallback: 'x'),
      'Bu e-posta zaten kayıtlı',
    );
  });

  test('nginx hız sınırı (HTML gövde) anlaşılır mesaj verir', () {
    expect(
      apiErrorMessage(_resp(429, '<html>429 Too Many Requests</html>'), fallback: 'x'),
      contains('1 dakika'),
    );
    expect(apiErrorMessage(_resp(503, '<html></html>'), fallback: 'x'), contains('1 dakika'));
  });

  test('bağlantı hatası ağ mesajı verir', () {
    final e = DioException(
      requestOptions: RequestOptions(path: '/x'),
      type: DioExceptionType.connectionError,
    );
    expect(apiErrorMessage(e, fallback: 'x'), contains('bağlanılamadı'));
  });

  test('500 düz metin yanıtı', () {
    expect(apiErrorMessage(_resp(502, 'Bad Gateway'), fallback: 'x'), contains('Hata 502'));
  });

  test('e-posta normalizasyonu', () {
    expect(normalizeEmail('  Okan@Gmail.COM '), 'okan@gmail.com');
  });
}
