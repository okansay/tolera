import '../../core/network/offline.dart';
import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/api_error.dart';
import '../../core/network/dio_client.dart';
import '../../core/network/remembered_accounts.dart';
import '../../core/network/token_storage.dart';
import '../../core/notifications/notification_service.dart';

/// E-posta karşılaştırması büyük/küçük harf duyarsız: telefon klavyesinin
/// ilk harfi büyütmesi ya da sondaki boşluk yüzünden giriş başarısız olmasın.
String normalizeEmail(String e) => e.trim().toLowerCase();

class AuthState {
  const AuthState({this.isAuthenticated = false, this.isLoading = false, this.error});
  final bool isAuthenticated;
  final bool isLoading;
  final String? error;

  AuthState copyWith({bool? isAuthenticated, bool? isLoading, String? error}) =>
      AuthState(
        isAuthenticated: isAuthenticated ?? this.isAuthenticated,
        isLoading: isLoading ?? this.isLoading,
        error: error,
      );
}

class AuthNotifier extends StateNotifier<AuthState> {
  AuthNotifier() : super(const AuthState());

  /// Force the loading flag off — used when the user manually navigates
  /// to /login after a hung auto-login attempt from Welcome. Without
  /// this the login button reads "Giriş yapılıyor…" the whole time and
  /// swallows the tap that would submit the manually-typed creds.
  void resetLoading() {
    if (state.isLoading) {
      state = state.copyWith(isLoading: false, error: null);
    }
  }

  Future<void> bootstrap() async {
    final access = await TokenStorage.readAccess();
    if (access == null) {
      state = state.copyWith(isAuthenticated: false);
      return;
    }
    // Probe the backend with the saved token. If access expired the dio
    // interceptor will silently swap in a fresh refresh→access pair; if
    // the refresh ALSO expired the interceptor wipes storage and we fall
    // through to "not authenticated" here. Doing this on splash means
    // returning users see a single stable state instead of "looks logged
    // in for 2s, then dashboard 401s and lurches back to welcome."
    var authed = true;
    try {
      await DioClient.instance.get(ApiConstants.profile);
    } on DioException catch (e) {
      if (e.response?.statusCode == 401 || (await TokenStorage.readAccess()) == null) {
        authed = false;
      }
      // Other failures (offline, 5xx) → keep authed=true; the dashboard
      // can show cached data and the user can still log out manually.
    } catch (_) {
      // Same: offline / unknown → trust local state.
    }
    state = state.copyWith(isAuthenticated: authed);
    if (authed) {
      // ignore: discarded_futures
      NotificationService.registerToken();
    }
  }

  Future<bool> login(String rawEmail, String password) async {
    final email = normalizeEmail(rawEmail);
    if (email.isEmpty || password.isEmpty) {
      state = state.copyWith(isLoading: false, error: 'E-posta ve şifreni gir.');
      return false;
    }
    state = state.copyWith(isLoading: true, error: null);
    try {
      final r = await DioClient.instance.post(
        '/api/v1/auth/login',
        data: {'email': email, 'password': password},
      );
      final access = r.data['access_token'] as String;
      final refresh = r.data['refresh_token'] as String;
      await TokenStorage.save(access, refresh);
      await TokenStorage.saveEmail(email);
      await _rememberAccount(email: email, refresh: refresh);
      state = state.copyWith(isAuthenticated: true, isLoading: false);
      // ignore: discarded_futures
      NotificationService.registerToken();
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Giriş başarısız'),
      );
      return false;
    }
  }

  /// Sign in using a previously-remembered account: trade the saved refresh
  /// token for a fresh access+refresh pair, with no password prompt.
  /// Falls back to false if the refresh token has expired (>30 days) — the
  /// caller should then route to the regular login form.
  Future<bool> loginWithRemembered(RememberedAccount acc) async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final r = await DioClient.instance
          .post(
            '/api/v1/auth/refresh',
            data: {'refresh_token': acc.refreshToken},
          )
          // Belt-and-braces timeout. Dio already sets a 10s connect
          // timeout but the refresh endpoint should be near-instant, so
          // fail fast at 8s and hand control back to the login form
          // before the user starts poking at a "Giriş yapılıyor…"
          // button that never comes back.
          .timeout(const Duration(seconds: 8));
      final access = r.data['access_token'] as String;
      final newRefresh = r.data['refresh_token'] as String;
      await TokenStorage.save(access, newRefresh);
      await TokenStorage.saveEmail(acc.email);
      // Refresh-rotation: persist the new refresh token in remembered list too.
      await RememberedAccounts.upsert(RememberedAccount(
        email: acc.email,
        firstName: acc.firstName,
        refreshToken: newRefresh,
        lastUsedAt: DateTime.now(),
      ));
      state = state.copyWith(isAuthenticated: true, isLoading: false);
      // ignore: discarded_futures
      NotificationService.registerToken();
      return true;
    } on DioException catch (e) {
      // Most common reason: refresh token expired/blacklisted on server.
      // Drop this account from the remembered list — user will re-login.
      if (e.response?.statusCode == 401) {
        await RememberedAccounts.remove(acc.email);
      }
      state = state.copyWith(
        isLoading: false,
        error: 'Otomatik giriş başarısız — şifrenle gir',
      );
      return false;
    } on TimeoutException {
      state = state.copyWith(
        isLoading: false,
        error: 'Bağlantı sağlanamadı — şifrenle gir',
      );
      return false;
    } catch (_) {
      state = state.copyWith(
        isLoading: false,
        error: 'Otomatik giriş başarısız — şifrenle gir',
      );
      return false;
    }
  }

  Future<void> _rememberAccount({required String email, required String refresh}) async {
    // Pull first name from the freshly-fetched profile so the welcome chip
    // is friendly. Falls back to the email's local-part if the call fails.
    String firstName = email.split('@').first;
    try {
      final p = await DioClient.instance.get(ApiConstants.profile);
      if (p.data is Map) {
        final fn = (p.data as Map)['first_name'];
        if (fn is String && fn.isNotEmpty) firstName = fn;
      }
    } catch (_) {}
    await RememberedAccounts.upsert(RememberedAccount(
      email: email,
      firstName: firstName,
      refreshToken: refresh,
      lastUsedAt: DateTime.now(),
    ));
  }

  Future<bool> register(Map<String, dynamic> input) async {
    final payload = {...input, 'email': normalizeEmail(input['email'] as String? ?? '')};
    state = state.copyWith(isLoading: true, error: null);
    try {
      final r = await DioClient.instance.post(ApiConstants.register, data: payload);
      await TokenStorage.save(
        r.data['access_token'] as String,
        r.data['refresh_token'] as String,
      );
      await TokenStorage.saveEmail(payload['email'] as String);
      state = state.copyWith(isAuthenticated: true, isLoading: false);
      // ignore: discarded_futures
      NotificationService.registerToken();
      // Remember the new account too so subsequent visits skip the form.
      // ignore: discarded_futures
      _rememberAccount(
        email: payload['email'] as String,
        refresh: r.data['refresh_token'] as String,
      );
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Kayıt başarısız'),
      );
      return false;
    }
  }

  /// Demo hesabı: kurgusal verilerle uygulamayı denemek için (her gece sıfırlanır).
  /// Hatırlanan hesaplara eklenmez.
  Future<bool> loginDemo() async {
    state = state.copyWith(isLoading: true, error: null);
    try {
      final r = await DioClient.instance.post(ApiConstants.authDemo);
      await TokenStorage.save(
        r.data['access_token'] as String,
        r.data['refresh_token'] as String,
      );
      await TokenStorage.saveEmail(ApiConstants.demoEmail);
      state = state.copyWith(isAuthenticated: true, isLoading: false);
      return true;
    } catch (e) {
      state = state.copyWith(
        isLoading: false,
        error: apiErrorMessage(e, fallback: 'Demo hesabı açılamadı'),
      );
      return false;
    }
  }

  /// Hesabı ve tüm verileri kalıcı olarak siler, sonra oturumu kapatır.
  /// Hata mesajını döndürür; başarılıysa null.
  Future<String?> deleteAccount() async {
    final email = await TokenStorage.readEmail();
    try {
      await DioClient.instance.delete(ApiConstants.authMe);
    } catch (e) {
      return apiErrorMessage(e, fallback: 'Hesap silinemedi. İnternet bağlantınızı kontrol edin.');
    }
    if (email != null) {
      try {
        await RememberedAccounts.remove(email);
      } catch (_) {}
    }
    await OfflineStore.clearAll();
    await TokenStorage.clear();
    await NotificationService.cancelAllReminders();
    state = const AuthState();
    return null;
  }

  /// Ekranlar arası geçişte eski hata mesajı kalmasın.
  void clearError() {
    if (state.error != null) state = state.copyWith(error: null);
  }

  Future<void> logout() async {
    // Bekleyen çevrimdışı kayıtları göndermeyi son kez dene, sonra temizle
    try {
      await OfflineStore.flush();
    } catch (_) {}
    await OfflineStore.clearAll();
    // Stop targeting this device before we lose the JWT
    await NotificationService.unregisterToken();
    await TokenStorage.clear();
    await NotificationService.cancelAllReminders();
    state = const AuthState();
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>(
  (ref) => AuthNotifier(),
);
