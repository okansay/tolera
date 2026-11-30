import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/peak_flow.dart';
import '../../../domain/providers/peakflow_provider.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

class PeakFlowHistoryScreen extends ConsumerWidget {
  const PeakFlowHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(peakFlowListProvider);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Peak Flow',
              onBack: () => context.pop(),
              trailing: GestureDetector(
                onTap: () => context.push('/peakflow/entry'),
                child: Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.brand,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: AppIcons.plus(20, Colors.white),
                ),
              ),
            ),
            Expanded(
              child: list.when(
                data: (items) {
                  if (items.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(32),
                        child: Text(
                          'Henüz Peak Flow ölçümü yok.\nİlk ölçümü ekle.',
                          textAlign: TextAlign.center,
                          style: AppTextStyles.small,
                        ),
                      ),
                    );
                  }
                  return SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const AppSectionHeader(title: 'Son 14 Gün'),
                        AppCard(
                          padding: 16,
                          radius: 20,
                          child: SizedBox(
                            height: 220,
                            child: _PefChart(items: items),
                          ),
                        ),
                        const SizedBox(height: 20),
                        const AppSectionHeader(title: 'Tüm Ölçümler'),
                        for (final p in items)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _PefRow(p: p),
                          ),
                      ],
                    ),
                  );
                },
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (e, _) => Center(child: Text('Hata: $e')),
              ),
            ),
            const CitationFooter(
              label: 'Nunn & Gregg, BMJ 1989 — PEF referans denklemleri',
              url: 'https://pubmed.ncbi.nlm.nih.gov/2497892/',
            ),
          ],
        ),
      ),
    );
  }
}

class _PefChart extends StatelessWidget {
  const _PefChart({required this.items});
  final List<PeakFlow> items;

  @override
  Widget build(BuildContext context) {
    final morning = <FlSpot>[];
    final evening = <FlSpot>[];

    final sorted = [...items]..sort((a, b) => a.measuredAt.compareTo(b.measuredAt));
    final earliest = sorted.first.measuredAt;
    for (final p in sorted) {
      final x = p.measuredAt.difference(earliest).inHours / 24.0;
      if (p.session == 'evening') {
        evening.add(FlSpot(x, p.pefValue.toDouble()));
      } else {
        morning.add(FlSpot(x, p.pefValue.toDouble()));
      }
    }

    return LineChart(LineChartData(
      lineBarsData: [
        if (morning.isNotEmpty)
          LineChartBarData(
            spots: morning,
            color: AppColors.brand,
            barWidth: 2.5,
            isCurved: true,
            dotData: const FlDotData(show: true),
          ),
        if (evening.isNotEmpty)
          LineChartBarData(
            spots: evening,
            color: AppColors.peach,
            barWidth: 2.5,
            isCurved: true,
            dotData: const FlDotData(show: true),
          ),
      ],
      gridData: const FlGridData(show: false),
      titlesData: const FlTitlesData(show: false),
      borderData: FlBorderData(show: false),
    ));
  }
}

class _PefRow extends StatelessWidget {
  const _PefRow({required this.p});
  final PeakFlow p;

  @override
  Widget build(BuildContext context) {
    final (zoneColor, zoneLabel) = switch (p.zone) {
      'green' => (AppColors.green, 'Yeşil'),
      'yellow' => (AppColors.yellow, 'Sarı'),
      'red' => (AppColors.red, 'Kırmızı'),
      _ => (AppColors.ink3, '—'),
    };
    return AppCard(
      padding: 14,
      radius: 16,
      child: Row(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${p.pefValue}',
                style: const TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  color: AppColors.ink,
                ),
              ),
              Text('L/min', style: AppTextStyles.caption),
            ],
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${p.measuredAt.day}/${p.measuredAt.month} ${p.measuredAt.hour.toString().padLeft(2, '0')}:${p.measuredAt.minute.toString().padLeft(2, '0')}',
                  style: AppTextStyles.bodyBold.copyWith(fontSize: 14),
                ),
                Text(
                  p.session == 'morning' ? 'Sabah' : (p.session == 'evening' ? 'Akşam' : '—'),
                  style: AppTextStyles.caption,
                ),
              ],
            ),
          ),
          AppPill(
            text: zoneLabel,
            background: zoneColor.withValues(alpha: 0.18),
            color: zoneColor,
            size: PillSize.sm,
          ),
        ],
      ),
    );
  }
}
