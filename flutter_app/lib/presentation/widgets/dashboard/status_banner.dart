import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/act_score.dart';
import '../common/app_pill.dart';

class StatusBanner extends StatelessWidget {
  const StatusBanner({super.key, required this.level, required this.actScore, this.trendDelta});

  final ControlLevel level;
  final num actScore;
  final num? trendDelta;

  @override
  Widget build(BuildContext context) {
    final (bg, accent, label, emoji) = switch (level) {
      ControlLevel.controlled =>
        (AppColors.greenSoft, AppColors.green, 'Kontrol altında ✓', '🌿'),
      ControlLevel.partial =>
        (AppColors.yellowSoft, AppColors.yellow, 'Kısmi kontrol', '🌤'),
      ControlLevel.uncontrolled =>
        (AppColors.redSoft, AppColors.red, 'Kontrolsüz — dikkat', '⚠'),
    };

    return Container(
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(24),
      ),
      padding: const EdgeInsets.all(18),
      child: Stack(
        children: [
          Positioned(
            right: -20,
            top: -20,
            child: Container(
              width: 120,
              height: 120,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [Color(0x99FFFFFF), Colors.transparent],
                ),
              ),
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      'DURUMUN',
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: accent,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                '$emoji  $label',
                style: AppTextStyles.title.copyWith(fontSize: 22),
              ),
              const SizedBox(height: 10),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    actScore.toString(),
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontSize: 44,
                      fontWeight: FontWeight.w800,
                      color: accent,
                      letterSpacing: -2,
                      height: 1,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Text(
                      '/ 25',
                      style: AppTextStyles.bodyBold.copyWith(color: AppColors.ink2),
                    ),
                  ),
                  const Spacer(),
                  if (trendDelta != null)
                    AppPill(
                      text: '${trendDelta! < 0 ? "↓" : "↑"} ${trendDelta!.abs()} puan',
                      background: Colors.white,
                      color: trendDelta! < 0 ? AppColors.red : AppColors.green,
                      size: PillSize.sm,
                    ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}
