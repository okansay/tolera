import 'package:flutter/foundation.dart' show kIsWeb;

/// Centralized platform checks. Avoid `dart:io` directly so web builds compile.
class PlatformInfo {
  PlatformInfo._();
  static bool get isWeb => kIsWeb;
}
