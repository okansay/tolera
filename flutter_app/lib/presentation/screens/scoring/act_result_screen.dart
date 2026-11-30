import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/act_score.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

class ActResultScreen extends StatelessWidget {
  const ActResultScreen({super.key, required this.score});
  final ActScore score;

  @override
  Widget build(BuildContext context) {
    final level = parseControlLevel(score.controlLevel);
    final (color, soft, label, emoji) = switch (level) {
      ControlLevel.controlled => (AppColors.green, AppColors.greenSoft, 'Kontrol Altında', '🌿'),
      ControlLevel.partial => (AppColors.yellow, AppColors.yellowSoft, 'Kısmi Kontrol', '🌤'),
      ControlLevel.uncontrolled => (AppColors.red, AppColors.redSoft, 'Kontrolsüz', '⚠'),
    };

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Sonucun', onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 32),
                      decoration: BoxDecoration(
                        color: soft,
                        borderRadius: BorderRadius.circular(28),
                      ),
                      child: Column(
                        children: [
                          SizedBox(
                            width: 180,
                            height: 180,
                            child: CustomPaint(
                              painter: _ScoreRingPainter(
                                score: score.totalScore.toInt(),
                                color: color,
                              ),
                              child: Center(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      '${score.totalScore}',
                                      style: TextStyle(
                                        fontFamily: 'PlusJakartaSans',
                                        fontSize: 60,
                                        fontWeight: FontWeight.w800,
                                        color: color,
                                        letterSpacing: -2,
                                        height: 1,
                                      ),
                                    ),
                                    Text(
                                      '/ 25',
                                      style: AppTextStyles.bodyBold.copyWith(color: AppColors.ink2),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 16),
                          AppPill(
                            text: '$emoji  $label',
                            background: Colors.white,
                            color: color,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Tamam',
                      variant: AppButtonVariant.ghost,
                      size: AppButtonSize.lg,
                      full: true,
                      onPressed: () => context.go('/home'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      label: 'Hekime Rapor',
                      size: AppButtonSize.lg,
                      full: true,
                      icon: AppIcons.send(18, Colors.white),
                      onPressed: () => context.push('/reports/send'),
                    ),
                  ),
                ],
              ),
            ),
            const MedicalDisclaimer(),
            const CitationFooter(
              label: 'Nathan RA et al., JACI 2004 — ACT skor bantları',
              url: 'https://pubmed.ncbi.nlm.nih.gov/14713908/',
            ),
          ],
        ),
      ),
    );
  }
}

class _ScoreRingPainter extends CustomPainter {
  _ScoreRingPainter({required this.score, required this.color});
  final int score;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 12;

    final bgPaint = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14;
    canvas.drawCircle(center, radius, bgPaint);

    final fgPaint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    final sweep = (score / 25) * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweep,
      false,
      fgPaint,
    );
  }

  @override
  bool shouldRepaint(covariant _ScoreRingPainter old) =>
      old.score != score || old.color != color;
}
