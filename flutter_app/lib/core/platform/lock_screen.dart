import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// İlaç alarmı için Android köprüsü: kilit ekranı üstünde gösterim, tam ekran
/// bildirim izni ve ekrandaki bildirimi (zamanlamayı bozmadan) kaldırma.
class LockScreen {
  LockScreen._();
  static const _ch = MethodChannel('nefesal/lockscreen');

  static Future<void> enable() => _call('enable');
  static Future<void> disable() => _call('disable');

  /// Android 14+: "Tam ekran bildirimler" izni açık mı? (diğer sürümlerde true)
  // Tam ekran bildirim izni kullanılmıyor (Play politikası); her zaman "sorun yok".
  static Future<bool> canFullScreen() async {
    return true;
    // ignore: dead_code
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      return await _ch.invokeMethod<bool>('canFullScreen') ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> openFullScreenSettings() => _call('openFullScreenSettings');

  /// Pil optimizasyonundan muaf mı? (muaf değilse bazı telefonlar alarmı engeller)
  static Future<bool> isIgnoringBattery() async {
    if (kIsWeb || !Platform.isAndroid) return true;
    try {
      return await _ch.invokeMethod<bool>('isIgnoringBattery') ?? true;
    } catch (_) {
      return true;
    }
  }

  static Future<void> requestIgnoreBattery() => _call('requestIgnoreBattery');

  /// Ekrandaki bildirimi kaldırır; aynı id'li günlük alarm zamanlaması kalır.
  static Future<bool> dismiss(int id) async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      await _ch.invokeMethod('dismiss', {'id': id});
      return true;
    } catch (_) {
      return false;
    }
  }

  static Future<void> _call(String m) async {
    if (kIsWeb || !Platform.isAndroid) return;
    try {
      await _ch.invokeMethod(m);
    } catch (_) {}
  }
}
