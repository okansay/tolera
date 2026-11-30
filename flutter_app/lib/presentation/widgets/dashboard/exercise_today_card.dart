import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/exercise_program.dart';
import '../../../domain/providers/exercise_provider.dart';
import '../common/app_card.dart';
import '../common/app_icons.dart';

/// Ana sayfadaki "Günlük egzersiz" kartı — bugünkü sıralı ilerleme.
class ExerciseTodayCard extends ConsumerWidget {
  const ExerciseTodayCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final p = ref.watch(exerciseTodayProvider);
    final done = p.isComplete;
    final color = done ? AppColors.green : AppColors.lavender;
    final sub = p.blockedToday && !done
        ? 'Bugün güvenlik nedeniyle ara verildi'
        : done
        ? 'Bugün tamamlandı ✓'
        : p.completed == 0
            ? '7 egzersiz · ~${ExerciseProgram.approxMinutes} dk · henüz başlanmadı'
            : '${p.nextStep}. egzersizden devam et';
    return AppCard(
      padding: 14,
      radius: 18,
      onTap: () => context.push('/exercise'),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(12),
            ),
            alignment: Alignment.center,
            child: AppIcons.wind(22, done ? AppColors.green : AppColors.brand),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Nefes ve Göğüs Egzersizleri',
                    style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
                const SizedBox(height: 2),
                Text(sub, style: AppTextStyles.caption),
                const SizedBox(height: 8),
                Row(
                  children: [
                    for (var i = 1; i <= ExerciseProgram.total; i++) ...[
                      Expanded(
                        child: Container(
                          height: 5,
                          decoration: BoxDecoration(
                            color: i <= p.completed ? AppColors.green : AppColors.lineSoft,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                      ),
                      if (i < ExerciseProgram.total) const SizedBox(width: 3),
                    ],
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${p.completed}/${ExerciseProgram.total}',
            style: AppTextStyles.bodyBold.copyWith(color: done ? AppColors.green : AppColors.brand),
          ),
        ],
      ),
    );
  }
}
