import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/act_score.dart';
import '../common/app_card.dart';
import '../common/app_icons.dart';

class ActMini extends StatelessWidget {
  const ActMini({super.key, required this.score, this.onTap});
  final ActScore? score;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = score == null
        ? AppColors.ink3
        : switch (parseControlLevel(score!.controlLevel)) {
            ControlLevel.controlled => AppColors.green,
            ControlLevel.partial => AppColors.yellow,
            ControlLevel.uncontrolled => AppColors.red,
          };
    return AppCard(
      padding: 14,
      radius: 18,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              AppIcons.spark(16, AppColors.yellow),
              const SizedBox(width: 6),
              Text(
                'ACT',
                style: AppTextStyles.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                score == null ? '—' : '${score!.totalScore}',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: color,
                  letterSpacing: -1,
                  height: 1,
                ),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('/25', style: AppTextStyles.caption),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class PefMini extends StatelessWidget {
  const PefMini({super.key, required this.value, required this.zone, this.onTap});
  final int? value;
  final String? zone;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final color = switch (zone) {
      'green' => AppColors.green,
      'yellow' => AppColors.yellow,
      'red' => AppColors.red,
      _ => AppColors.ink3,
    };
    return AppCard(
      padding: 14,
      radius: 18,
      onTap: onTap,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              AppIcons.lung(16, AppColors.green),
              const SizedBox(width: 6),
              Text(
                'PEAK FLOW',
                style: AppTextStyles.caption.copyWith(
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                value == null ? '—' : '$value',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 32,
                  fontWeight: FontWeight.w800,
                  color: color,
                  letterSpacing: -1,
                  height: 1,
                ),
              ),
              const SizedBox(width: 4),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text('L/min', style: AppTextStyles.caption),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
