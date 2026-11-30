import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../../domain/providers/peakflow_provider.dart';
import '../../../domain/providers/scores_provider.dart';
import '../../../domain/providers/symptoms_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

class TrendsScreen extends ConsumerWidget {
  const TrendsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actTrend = ref.watch(scoreTrendProvider);
    final pef = ref.watch(peakFlowListProvider);
    final adherence = ref.watch(adherenceProvider);
    final triggers = ref.watch(triggersProvider);

    return SafeArea(
      child: Column(
        children: [
          const AppTopBar(title: 'Trendler'),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppSectionHeader(title: 'ACT/ACQ Trendi'),
                  AppCard(
                    padding: 16,
                    radius: 20,
                    child: SizedBox(
                      height: 200,
                      child: actTrend.when(
                        data: (list) {
                          if (list.isEmpty) {
                            return Center(
                              child: Text('Henüz değerlendirme yok', style: AppTextStyles.small),
                            );
                          }
                          final spots = [
                            for (var i = 0; i < list.length; i++)
                              FlSpot(i.toDouble(), list[i].totalScore.toDouble()),
                          ];
                          return LineChart(LineChartData(
                            minY: 5,
                            maxY: 25,
                            extraLinesData: ExtraLinesData(horizontalLines: [
                              HorizontalLine(y: 20, color: AppColors.green, strokeWidth: 1, dashArray: [3, 3]),
                              HorizontalLine(y: 16, color: AppColors.red, strokeWidth: 1, dashArray: [3, 3]),
                            ]),
                            gridData: const FlGridData(show: false),
                            titlesData: const FlTitlesData(show: false),
                            borderData: FlBorderData(show: false),
                            lineBarsData: [
                              LineChartBarData(
                                spots: spots,
                                color: AppColors.brand,
                                barWidth: 2.5,
                                isCurved: true,
                                belowBarData: BarAreaData(show: true, color: AppColors.brandSoft),
                                dotData: const FlDotData(show: true),
                              ),
                            ],
                          ));
                        },
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (_, __) => Text('Veri yok', style: AppTextStyles.small),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const AppSectionHeader(title: 'İlaç Uyumu'),
                  AppCard(
                    padding: 16,
                    radius: 20,
                    child: adherence.when(
                      data: (pct) => Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '%${pct.round()}',
                                style: const TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 36,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.green,
                                  letterSpacing: -1,
                                  height: 1,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text('Son 30 gün', style: AppTextStyles.small),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(4),
                            child: LinearProgressIndicator(
                              value: (pct / 100).clamp(0, 1),
                              minHeight: 8,
                              backgroundColor: AppColors.line,
                              valueColor: AlwaysStoppedAnimation(
                                pct >= 85 ? AppColors.green : AppColors.yellow,
                              ),
                            ),
                          ),
                        ],
                      ),
                      loading: () => const Center(child: CircularProgressIndicator()),
                      error: (_, __) => Text('Veri yok', style: AppTextStyles.small),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const AppSectionHeader(title: 'Peak Flow'),
                  AppCard(
                    padding: 16,
                    radius: 20,
                    child: SizedBox(
                      height: 180,
                      child: pef.when(
                        data: (list) {
                          if (list.isEmpty) {
                            return Center(child: Text('Veri yok', style: AppTextStyles.small));
                          }
                          final sorted = [...list]..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
                          final spots = [
                            for (var i = 0; i < sorted.length; i++)
                              FlSpot(i.toDouble(), sorted[i].pefValue.toDouble()),
                          ];
                          return LineChart(LineChartData(
                            gridData: const FlGridData(show: false),
                            titlesData: const FlTitlesData(show: false),
                            borderData: FlBorderData(show: false),
                            lineBarsData: [
                              LineChartBarData(
                                spots: spots,
                                color: AppColors.green,
                                barWidth: 2.5,
                                isCurved: true,
                                dotData: const FlDotData(show: true),
                              ),
                            ],
                          ));
                        },
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (_, __) => Text('Veri yok', style: AppTextStyles.small),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const AppSectionHeader(title: 'Tetikleyiciler'),
                  AppCard(
                    padding: 14,
                    child: triggers.when(
                      data: (list) {
                        if (list.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.all(16),
                            child: Text('Veri yok', style: AppTextStyles.small),
                          );
                        }
                        return Column(
                          children: [
                            for (final (i, t) in list.take(5).indexed)
                              Padding(
                                padding: const EdgeInsets.symmetric(vertical: 6),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        const {
                                              'cold_air': 'Soğuk hava',
                                              'allergen': 'Alerjen',
                                              'exercise': 'Egzersiz',
                                              'stress': 'Stres',
                                              'smoke': 'Sigara dumanı',
                                              'dust': 'Toz',
                                              'perfume': 'Parfüm',
                                              'food': 'Besin',
                                              'infection': 'Enfeksiyon',
                                              'other': 'Diğer',
                                            }[t.trigger] ??
                                            t.trigger,
                                        style: AppTextStyles.bodyBold.copyWith(fontSize: 14),
                                      ),
                                    ),
                                    Text(
                                      '%${t.pct.toStringAsFixed(0)}',
                                      style: TextStyle(
                                        fontFamily: 'PlusJakartaSans',
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800,
                                        color: const [
                                          AppColors.sky,
                                          AppColors.peach,
                                          AppColors.mint,
                                          AppColors.lavender,
                                          AppColors.rose,
                                        ][i % 5],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        );
                      },
                      loading: () => const Padding(
                        padding: EdgeInsets.all(16),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (_, __) => Text('Veri yok', style: AppTextStyles.small),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
            child: AppButton(
              label: 'Hekime rapor gönder',
              variant: AppButtonVariant.ghost,
              full: true,
              icon: AppIcons.send(16, AppColors.brand),
              onPressed: () => context.push('/reports/send'),
            ),
          ),
          const CitationFooter(
            label: 'GINA 2026 Strategy Report + Nathan 2004 (ACT), '
                'Nunn & Gregg 1989 (PEF)',
            url: 'https://ginasthma.org/reports/',
          ),
        ],
      ),
    );
  }
}
