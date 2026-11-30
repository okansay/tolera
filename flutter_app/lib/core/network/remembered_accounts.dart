import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

/// A locally-remembered account on this device.
///
/// We persist enough to re-auth without typing the password: a long-lived
/// refresh token (30 days, rotated on use) plus a friendly label (first name)
/// for the welcome-screen profile picker. The password itself is never stored.
class RememberedAccount {
  RememberedAccount({
    required this.email,
    required this.firstName,
    required this.refreshToken,
    required this.lastUsedAt,
  });

  final String email;
  final String firstName;
  final String refreshToken;
  final DateTime lastUsedAt;

  String get initials {
    final letters = firstName
        .trim()
        .split(RegExp(r'\s+'))
        .where((w) => w.isNotEmpty)
        .map((w) => w[0])
        .take(2)
        .join();
    return letters.isEmpty ? '?' : letters.toUpperCase();
  }

  Map<String, dynamic> toJson() => {
        'email': email,
        'first_name': firstName,
        'refresh_token': refreshToken,
        'last_used_at': lastUsedAt.toIso8601String(),
      };

  factory RememberedAccount.fromJson(Map<String, dynamic> j) => RememberedAccount(
        email: j['email'] as String,
        firstName: j['first_name'] as String? ?? '',
        refreshToken: j['refresh_token'] as String,
        lastUsedAt: DateTime.parse(j['last_used_at'] as String),
      );
}

class RememberedAccounts {
  RememberedAccounts._();
  static const _key = 'remembered_accounts';

  static Future<List<RememberedAccount>> list() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null) return [];
    try {
      final decoded = jsonDecode(raw) as List;
      return decoded
          .map((j) => RememberedAccount.fromJson(j as Map<String, dynamic>))
          .toList()
        ..sort((a, b) => b.lastUsedAt.compareTo(a.lastUsedAt));
    } catch (_) {
      return [];
    }
  }

  /// Add or refresh an account. Existing entry with the same email is replaced.
  static Future<void> upsert(RememberedAccount acc) async {
    final list = await RememberedAccounts.list();
    list.removeWhere((a) => a.email == acc.email);
    list.insert(0, acc);
    // Cap at 5 — UI only shows that many, and we don't want unbounded growth.
    final capped = list.take(5).toList();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(capped.map((a) => a.toJson()).toList()));
  }

  /// Forget a single account by email.
  static Future<void> remove(String email) async {
    final list = await RememberedAccounts.list();
    list.removeWhere((a) => a.email == email);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key, jsonEncode(list.map((a) => a.toJson()).toList()));
  }

  /// Wipe everything — only used by an explicit "Bu cihazı unut" action.
  static Future<void> clear() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_key);
  }
}
