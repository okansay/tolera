import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app.dart';
import 'core/notifications/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Yerel bildirim katmanı (hatırlatmalar telefonda zamanlanır)
  await NotificationService.init();
  runApp(const ProviderScope(child: ToleraApp()));
}
