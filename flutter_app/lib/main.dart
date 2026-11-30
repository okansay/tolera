import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/notifications/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Initialize Firebase + FCM. Silently no-ops if Firebase isn't configured yet
  // (run `flutterfire configure` to generate firebase_options.dart, then add
  // google-services.json + GoogleService-Info.plist — see docs/notifications-setup.md).
  await NotificationService.init();
  runApp(const ProviderScope(child: NefesAlApp()));
}
