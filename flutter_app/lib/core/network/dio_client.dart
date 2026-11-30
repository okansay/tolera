import 'package:dio/dio.dart';

import '../constants/api_constants.dart';
import 'offline.dart';
import 'token_storage.dart';

class DioClient {
  DioClient._();
  static final Dio _dio = _build();

  static Dio get instance => _dio;

  /// When set, every outgoing request adds an `X-Profile-Id` header so the
  /// backend operates on the selected child profile (parent proxy).
  /// Set to null to operate on the parent's own profile.
  static String? selectedProfileId;

  static Dio _build() {
    final dio = Dio(BaseOptions(
      baseUrl: ApiConstants.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ));

    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final access = await TokenStorage.readAccess();
        if (access != null) {
          options.headers['Authorization'] = 'Bearer $access';
        }
        if (selectedProfileId != null) {
          options.headers['X-Profile-Id'] = selectedProfileId;
        }
        handler.next(options);
      },
      onError: (e, handler) async {
        // Kimlik doğrulama uç noktalarında (login/register/refresh…) 401
        // "şifre hatalı" demektir — token yenilemeye çalışmak hem kayıtlı
        // oturumu siler hem de nginx'in auth hız sınırını boşuna tüketir.
        final isAuthCall = e.requestOptions.path.contains('/auth/');
        final alreadyRetried = e.requestOptions.extra['retried'] == true;
        if (e.response?.statusCode == 401 && !isAuthCall && !alreadyRetried) {
          final refresh = await TokenStorage.readRefresh();
          if (refresh != null) {
            String? access;
            try {
              final r = await Dio(BaseOptions(
                baseUrl: ApiConstants.baseUrl,
                connectTimeout: const Duration(seconds: 10),
                receiveTimeout: const Duration(seconds: 15),
              )).post(
                '/api/v1/auth/refresh',
                data: {'refresh_token': refresh},
              );
              access = r.data['access_token'] as String;
              await TokenStorage.save(access, r.data['refresh_token'] as String);
            } on DioException catch (re) {
              // Yalnızca sunucu refresh token'ı gerçekten reddettiyse oturumu
              // kapat; ağ hatasında kullanıcıyı dışarı atma.
              if (re.response?.statusCode == 401) await TokenStorage.clear();
              return handler.next(e);
            } catch (_) {
              return handler.next(e);
            }
            try {
              final opts = e.requestOptions
                ..headers['Authorization'] = 'Bearer $access'
                ..extra['retried'] = true;
              return handler.resolve(await _dio.fetch(opts));
            } on DioException catch (retryErr) {
              return handler.next(retryErr);
            }
          }
        }
        handler.next(e);
      },
    ));

    // Çevrimdışı: GET önbelleği + kayıt kuyruğu (yetki ara katmanından sonra)
    dio.interceptors.add(OfflineInterceptor());
    OfflineStore.start(dio);

    return dio;
  }
}
