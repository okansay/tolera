import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart';

/// Web-safe haptic feedback wrapper. No-op on web (no Vibration API in Flutter).
class Haptics {
  Haptics._();

  static Future<void> light() async {
    if (kIsWeb) return;
    await HapticFeedback.lightImpact();
  }

  static Future<void> medium() async {
    if (kIsWeb) return;
    await HapticFeedback.mediumImpact();
  }

  static Future<void> heavy() async {
    if (kIsWeb) return;
    await HapticFeedback.heavyImpact();
  }
}
