import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/notifications/notification_service.dart';
import '../../widgets/common/app_bottom_nav.dart';

/// Home shell with bottom nav. Wraps the 5 root tabs.
///
/// Oturum açıkken bildirime dokunma yönlendirmelerini de burası karşılar:
/// uygulama çalışırken gelen dokunuşlar anında, soğuk açılışta bekleyen
/// rota ise ilk karede açılır (ör. egzersiz hatırlatması → /exercise).
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.child, required this.location});

  final Widget child;
  final String location;

  static const _routes = [
    '/home/dashboard',
    '/home/meds',
    '/home/symptoms',
    '/home/trends',
    '/home/more',
  ];

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final router = GoRouter.of(context);
      NotificationService.onNavigate = (route) => router.push(route);
      final pending = NotificationService.consumePendingRoute();
      if (pending != null) router.push(pending);
    });
  }

  int get _activeIndex {
    for (var i = 0; i < HomeShell._routes.length; i++) {
      if (widget.location.startsWith(HomeShell._routes[i])) return i;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.child,
      bottomNavigationBar: AppBottomNav(
        activeIndex: _activeIndex,
        onTap: (i) => context.go(HomeShell._routes[i]),
      ),
    );
  }
}
