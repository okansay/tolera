import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/auth_provider.dart';
import '../../widgets/common/brand_mark.dart';

/// Splash → reproduces the design-handoff "01 Splash" screen.
///
/// Behaviour: bootstrap auth in the background, hold on the splash for at
/// least [_minSplashMs] so the logo is actually visible (not a flash), then
/// auto-route — `/home` for authenticated sessions, `/welcome` otherwise.
/// No "Başla" CTA: returning users with a saved session shouldn't have to
/// tap anything; the splash is purely a brand intro / loading veil.
class SplashScreen extends ConsumerStatefulWidget {
  const SplashScreen({super.key});

  @override
  ConsumerState<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends ConsumerState<SplashScreen> {
  // Minimum on-screen time. Anything below ~900ms looks like a bug
  // (logo appears and instantly disappears); much above 2000ms feels slow.
  static const _minSplashMs = 1200;

  @override
  void initState() {
    super.initState();
    Future.microtask(_run);
  }

  Future<void> _run() async {
    final started = DateTime.now();
    await ref.read(authProvider.notifier).bootstrap();
    // Pad up to the minimum splash duration so the logo always gets its
    // moment, even if bootstrap was instant (cached token, no network).
    final elapsed = DateTime.now().difference(started).inMilliseconds;
    if (elapsed < _minSplashMs) {
      await Future.delayed(Duration(milliseconds: _minSplashMs - elapsed));
    }
    if (!mounted) return;
    final authed = ref.read(authProvider).isAuthenticated;
    context.go(authed ? '/home' : '/welcome');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: Stack(
        children: [
          // 1. Concentric ripple rings centred on the logo.
          const Positioned.fill(child: _RippleBackdrop()),

          // 2. Logo + wordmark + caption, centred vertically.
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(size: 116),
                const SizedBox(height: 28),
                const BrandWordmark(size: 36),
                const SizedBox(height: 10),
                Text(
                  'NEFES ALANIN YANINDA',
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 2.2,
                    color: AppColors.ink3,
                  ),
                ),
              ],
            ),
          ),

          // 3. A subtle progress nub at the bottom — not a CTA. Pure visual
          // feedback so a slow network doesn't look like the app froze.
          const Positioned(
            left: 0,
            right: 0,
            bottom: 40,
            child: Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.2,
                  color: BrandWordmark.aqua,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RippleBackdrop extends StatelessWidget {
  const _RippleBackdrop();

  @override
  Widget build(BuildContext context) {
    return CustomPaint(painter: _RipplePainter());
  }
}

class _RipplePainter extends CustomPainter {
  static const _opacities = [0.18, 0.13, 0.09, 0.06];
  static const _radiusRatios = [0.20, 0.30, 0.40, 0.50];

  @override
  void paint(Canvas canvas, Size size) {
    final centre = Offset(size.width / 2, size.height * 0.46);
    final span = size.shortestSide;
    for (var i = 0; i < _opacities.length; i++) {
      final paint = Paint()
        ..color = const Color(0xFF22AFC0).withValues(alpha: _opacities[i])
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      canvas.drawCircle(centre, span * _radiusRatios[i], paint);
    }
  }

  @override
  bool shouldRepaint(covariant _RipplePainter oldDelegate) => false;
}
