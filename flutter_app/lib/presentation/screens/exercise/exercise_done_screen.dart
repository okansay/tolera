import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/exercise_program.dart';
import '../../../domain/providers/exercise_provider.dart';
import '../../widgets/common/app_button.dart';

/// 7 adımın hepsi bitince gösterilen kutlama ekranı.
class ExerciseDoneScreen extends ConsumerWidget {
  const ExerciseDoneScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(exerciseTodayProvider);
    final stats = ref.watch(exerciseStatsProvider(30));
    final minutes = (today.totalSeconds / 60).round();
    final streak = stats.maybeWhen(data: (s) => s?.currentStreak, orElse: () => null);

    return Scaffold(
      backgroundColor: AppColors.greenTint,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              const Spacer(),
              const Text('🏆', style: TextStyle(fontSize: 72)),
              const SizedBox(height: 16),
              Text(
                'Bugünkü programı tamamladın!',
                textAlign: TextAlign.center,
                style: AppTextStyles.headline.copyWith(fontSize: 26),
              ),
              const SizedBox(height: 10),
              Text(
                '${ExerciseProgram.total} egzersizin hepsini sırayla yaptın'
                '${minutes > 0 ? ' · $minutes dakika' : ''}.',
                textAlign: TextAlign.center,
                style: AppTextStyles.body.copyWith(color: AppColors.ink2),
              ),
              if (streak != null && streak > 0) ...[
                const SizedBox(height: 20),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: AppColors.greenSoft, width: 2),
                  ),
                  child: Text(
                    '⭐ $streak günlük seri',
                    style: AppTextStyles.subtitle.copyWith(color: AppColors.green),
                  ),
                ),
              ],
              const Spacer(),
              AppButton(
                label: 'Raporumu gör',
                variant: AppButtonVariant.ghost,
                full: true,
                size: AppButtonSize.lg,
                onPressed: () => context.pushReplacement('/exercise/history'),
              ),
              const SizedBox(height: 10),
              AppButton(
                label: 'Ana sayfaya dön',
                full: true,
                size: AppButtonSize.lg,
                onPressed: () => context.go('/home/dashboard'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
