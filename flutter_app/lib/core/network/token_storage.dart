import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// JWT storage with platform-aware backend.
/// - Mobile (iOS/Android): flutter_secure_storage (Keychain / EncryptedSharedPreferences)
/// - Web: SharedPreferences (localStorage). Not "secure" in the OS sense, but JWT
///   tokens with 15-min expiry are acceptable for web — server-side rotation
///   limits the blast radius.
class TokenStorage {
  TokenStorage._();

  static const _accessKey = 'access_token';
  static const _refreshKey = 'refresh_token';
  // Stored alongside the tokens so settings screens (e.g. the account
  // deletion link) can pre-fill the user's email without needing a
  // round-trip to the backend.
  static const _emailKey = 'session_email';

  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  static Future<void> save(String access, String refresh) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_accessKey, access);
      await prefs.setString(_refreshKey, refresh);
    } else {
      await _secure.write(key: _accessKey, value: access);
      await _secure.write(key: _refreshKey, value: refresh);
    }
  }

  static Future<void> saveEmail(String email) async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(_emailKey, email);
    } else {
      await _secure.write(key: _emailKey, value: email);
    }
  }

  static Future<String?> readEmail() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_emailKey);
    }
    return _secure.read(key: _emailKey);
  }

  static Future<String?> readAccess() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_accessKey);
    }
    return _secure.read(key: _accessKey);
  }

  static Future<String?> readRefresh() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getString(_refreshKey);
    }
    return _secure.read(key: _refreshKey);
  }

  static Future<void> clear() async {
    if (kIsWeb) {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_accessKey);
      await prefs.remove(_refreshKey);
      await prefs.remove(_emailKey);
    } else {
      await _secure.delete(key: _accessKey);
      await _secure.delete(key: _refreshKey);
      await _secure.delete(key: _emailKey);
    }
  }
}
