import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/router/app_router.dart';
import 'core/theme/app_theme.dart';

class NefesAlApp extends ConsumerWidget {
  const NefesAlApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final router = ref.watch(appRouterProvider);
    // Light-only lock. Widget-level styling still hard-codes AppColors
    // for backgrounds and text, so a system-dark iPhone rendered the
    // scaffold black with light beige cards floating on top. Until we
    // audit every screen and read theme-aware colors, we force light
    // so the app always looks the way it was designed.
    return MaterialApp.router(
      title: 'NefesAl',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      themeMode: ThemeMode.light,
      routerConfig: router,
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ],
      supportedLocales: const [Locale('tr'), Locale('en')],
      locale: const Locale('tr'),
    );
  }
}
