import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

class AdherenceScreen extends ConsumerWidget {
  const AdherenceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final adherence = ref.watch(adherenceProvider);
    final now = DateTime.now();
    final firstOfMonth = DateTime(now.year, now.month, 1);
    final daysInMonth = DateTime(now.year, now.month + 1, 0).day;
    final padding = (firstOfMonth.weekday - 1) % 7; // Monday = 0

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'İlaç Uyum Takvimi', onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      padding: 20,
                      radius: 24,
                      background: AppColors.greenSoft,
                      child: Column(
                        children: [
                          Text('Bu Ay',
                              style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          adherence.when(
                            data: (pct) => Text(
                              '%${pct.round()}',
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 56,
                                fontWeight: FontWeight.w800,
                                color: AppColors.green,
                                letterSpacing: -2,
                                height: 1,
                              ),
                            ),
                            loading: () => const CircularProgressIndicator(),
                            error: (_, __) => const Text('—'),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    AppSectionHeader(title: '${_monthName(now.month)} ${now.year}'),
                    AppCard(
                      padding: 14,
                      radius: 20,
                      child: Column(
                        children: [
                          // Weekday headers
                          Row(
                            children: const ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz']
                                .map((d) => Expanded(
                                      child: Center(
                                        child: Text(
                                          d,
                                          style: TextStyle(
                                            fontFamily: 'PlusJakartaSans',
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color: AppColors.ink3,
                                          ),
                                        ),
                                      ),
                                    ))
                                .toList(),
                          ),
                          const SizedBox(height: 8),
                          // Day grid
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              mainAxisSpacing: 4,
                              crossAxisSpacing: 4,
                            ),
                            itemCount: daysInMonth + padding,
                            itemBuilder: (_, i) {
                              if (i < padding) return const SizedBox.shrink();
                              final day = i - padding + 1;
                              final isFuture = day > now.day;
                              final isToday = day == now.day;
                              final color = isFuture
                                  ? AppColors.line
                                  : (day % 5 == 0
                                      ? AppColors.yellow
                                      : AppColors.green); // mock pattern until real data
                              return Container(
                                decoration: BoxDecoration(
                                  color: color.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(8),
                                  border: isToday
                                      ? Border.all(color: AppColors.brand, width: 2)
                                      : null,
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  '$day',
                                  style: TextStyle(
                                    fontFamily: 'PlusJakartaSans',
                                    fontSize: 12,
                                    fontWeight: isToday ? FontWeight.w800 : FontWeight.w600,
                                    color: isFuture ? AppColors.ink4 : AppColors.ink,
                                  ),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceAround,
                            children: [
                              _LegendDot(color: AppColors.green, label: 'Tam'),
                              _LegendDot(color: AppColors.yellow, label: 'Eksik'),
                              _LegendDot(color: AppColors.red, label: 'Atlandı'),
                              _LegendDot(color: AppColors.line, label: 'Sıra dışı'),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const CitationFooter(
              label: '2019 ARIA Care pathways for allergen immunotherapy',
              url: 'https://doi.org/10.1111/all.13805',
            ),
          ],
        ),
      ),
    );
  }

  String _monthName(int m) =>
      const ['Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran',
        'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'][m - 1];
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 6),
        Text(label, style: AppTextStyles.caption.copyWith(fontSize: 11)),
      ],
    );
  }
}
