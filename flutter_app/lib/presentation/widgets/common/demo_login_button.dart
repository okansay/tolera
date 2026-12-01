import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../domain/providers/auth_provider.dart';

/// "Demo hesabıyla dene" — kayıt olmadan, kurgusal verilerle uygulamayı açar.
class DemoLoginButton extends ConsumerStatefulWidget {
  const DemoLoginButton({super.key});

  @override
  ConsumerState<DemoLoginButton> createState() => _DemoLoginButtonState();
}

class _DemoLoginButtonState extends ConsumerState<DemoLoginButton> {
  bool _busy = false;

  Future<void> _go() async {
    setState(() => _busy = true);
    final ok = await ref.read(authProvider.notifier).loginDemo();
    if (!mounted) return;
    setState(() => _busy = false);
    if (ok) {
      context.go('/home');
    } else {
      final err = ref.read(authProvider).error ?? 'Demo hesabı açılamadı';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
    }
  }

  @override
  Widget build(BuildContext context) {
    return TextButton.icon(
      key: const Key('demo-login'),
      onPressed: _busy ? null : _go,
      icon: _busy
          ? const SizedBox(
              width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2))
          : const Icon(Icons.play_circle_outline, color: AppColors.brand),
      label: const Text(
        'Demo hesabıyla dene (kayıt gerekmez)',
        style: TextStyle(
          fontFamily: 'PlusJakartaSans',
          color: AppColors.brand,
          fontWeight: FontWeight.w700,
          fontSize: 14,
        ),
      ),
    );
  }
}
