import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../domain/references.dart';
import '../../widgets/common/citation_footer.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/ait.dart';
import '../../../domain/providers/ait_provider.dart';
import '../../widgets/ait/timeline_chart.dart';
import '../../widgets/ait/ait_widgets.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_segmented.dart';
import '../../widgets/common/app_top_bar.dart';

final _rangeProvider = StateProvider<int>((_) => 30);

/// Grafikler: günlük CSMS ve VAS trendi, özet göstergeler, yan etki sayısı.
class TrendsScreen extends ConsumerWidget {
  const TrendsScreen({super.key});

  static const _ranges = [30, 90, 365];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final days = ref.watch(_rangeProvider);
    final diary = ref.watch(diaryProvider(days));
    final summary = ref.watch(diarySummaryProvider(days));
    final reactions = ref.watch(reactionsProvider);
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: () async {
            ref.invalidate(diaryProvider);
            ref.invalidate(diarySummaryProvider);
            ref.invalidate(reactionsProvider);
          },
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
            children: [
              const AppTopBar(title: 'Grafikler', subtitle: 'Belirti ve ilaç skorunun seyri'),
              AppSegmented(
                options: const ['30 gün', '90 gün', '1 yıl'],
                selected: _ranges.indexOf(days),
                onChanged: (i) => ref.read(_rangeProvider.notifier).state = _ranges[i],
              ),
              const SizedBox(height: 12),
              summary.when(
                loading: () => const LoadingBox(),
                error: (e, _) => ErrorBox(e),
                data: (s) => Column(children: [
                  Row(children: [
                    _Stat('Ort. CSMS', s.meanCsms?.toStringAsFixed(2) ?? '—', '0–6'),
                    _Stat('Kayıt günü', '${s.entries}', '/ ${s.days}'),
                    _Stat('Belirtisiz', '${s.symptomFreeDays}', 'gün'),
                    _Stat('İlaçsız', '${s.rescueFreeDays}', 'gün'),
                  ]),
                  const SizedBox(height: 8),
                  Row(children: [
                    _Stat('Ort. TNSS', s.meanTnss?.toStringAsFixed(1) ?? '—', 'burun 0–12'),
                    _Stat('Ort. TOSS', s.meanToss?.toStringAsFixed(1) ?? '—', 'göz 0–6'),
                    _Stat('İyi gün', '${s.wellDays}', 'gün'),
                    _Stat('VAS ≥50', '${s.vasUncontrolledDays}', '/ ${s.vasDays} gün'),
                  ]),
                ]),
              ),
              const SectionLabel('Birleşik seyir (aylık)'),
              AppCard(
                child: Consumer(builder: (context, ref, _) {
                  final tl = ref.watch(timelineProvider(days >= 365 ? 12 : (days >= 90 ? 6 : 3)));
                  return tl.when(
                    loading: () => const SizedBox(height: 120, child: LoadingBox()),
                    error: (e, _) => ErrorBox(e),
                    data: (m) => TimelinePanels(months: m),
                  );
                }),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Üstte immünoterapi dozları; altında rinit skoru, ilaç skoru, astım kontrolü, kurtarıcı kullanımı, '
                    'FEV1, FeNO ve sistemik reaksiyonlar aynı zaman ekseninde. Ölçümleri Daha › Tanılar ve ölçümler bölümünden ekleyebilirsin.',
                    style: AppTextStyles.caption),
              ),
              const SectionLabel('Günlük CSMS (0–6)'),
              AppCard(
                child: SizedBox(
                  height: 220,
                  child: diary.when(
                    loading: () => const LoadingBox(),
                    error: (e, _) => ErrorBox(e),
                    data: (list) => list.where((e) => e.csms != null).isEmpty
                        ? Center(child: Text('Grafik için günlük kaydı gerekli.', style: AppTextStyles.small))
                        : _Chart(entries: list, days: days),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  'CSMS: altı burun-göz belirtisinin ortalaması (0–3) + kullanılan ilacın basamağı (0–3). '
                  'Düşük değer daha iyi. Mavi çizgi CSMS, turuncu çizgi genel VAS/100×6.',
                  style: AppTextStyles.caption,
                ),
              ),
              const SectionLabel('Yan etkiler'),
              reactions.when(
                loading: () => const LoadingBox(),
                error: (e, _) => ErrorBox(e),
                data: (list) {
                  final since = DateTime.now().subtract(Duration(days: days));
                  final inRange = list.where((r) => r.occurredAt.isAfter(since)).toList();
                  final sys = inRange.where((r) => r.category == 'systemic').length;
                  final loc = inRange.where((r) => r.category == 'local_scit' || r.category == 'local_slit').length;
                  final big = inRange.where((r) => r.category == 'large_local').length;
                  final rd = ref.watch(referenceProvider).valueOrNull;
                  const sizes = {'none': '', 'lt_2_5': '<2,5 cm', '2_5_to_10': '2,5–10 cm', 'gt_10': '>10 cm'};
                  return AppCard(
                    child: inRange.isEmpty
                        ? Text('Bu dönemde yan etki kaydı yok.', style: AppTextStyles.small)
                        : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text('${inRange.length} kayıt · $loc lokal${big > 0 ? ' · $big büyük lokal' : ''} · $sys sistemik',
                                style: AppTextStyles.bodyBold),
                            const SizedBox(height: 6),
                            for (final r in inRange.take(10))
                              Padding(
                                padding: const EdgeInsets.only(top: 4),
                                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                  Text('${trDate(r.occurredAt)} · ${r.categoryLabel}${r.gradeLabel.isNotEmpty ? ' · ${r.gradeLabel}' : ''}'
                                      '${(sizes[r.localSizeClass] ?? '').isNotEmpty ? ' · ${sizes[r.localSizeClass]}' : ''}',
                                      style: AppTextStyles.small.copyWith(
                                          fontWeight: FontWeight.w700,
                                          color: r.category == 'systemic' ? AppColors.red : AppColors.ink2)),
                                  if (r.symptoms.isNotEmpty && rd != null)
                                    Text(r.symptoms.map(rd.symptomLabel).join(', '), style: AppTextStyles.caption),
                                ]),
                              ),
                          ]),
                  );
                },
              ),
              const Citations(ScreenRefs.trends),
            ],
          ),
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat(this.label, this.value, this.unit);
  final String label, value, unit;
  @override
  Widget build(BuildContext context) => Expanded(
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 3),
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 6),
          decoration: BoxDecoration(color: AppColors.card, borderRadius: BorderRadius.circular(14), border: Border.all(color: AppColors.line)),
          child: Column(children: [
            Text(value, style: AppTextStyles.subtitle.copyWith(color: AppColors.brand)),
            Text(unit, style: AppTextStyles.caption),
            const SizedBox(height: 2),
            Text(label, textAlign: TextAlign.center, style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w600)),
          ]),
        ),
      );
}

class _Chart extends StatelessWidget {
  const _Chart({required this.entries, required this.days});
  final List<DiaryEntry> entries;
  final int days;

  @override
  Widget build(BuildContext context) {
    final start = DateTime.now().subtract(Duration(days: days - 1));
    double x(DateTime d) => DateTime(d.year, d.month, d.day).difference(DateTime(start.year, start.month, start.day)).inDays.toDouble();
    final csms = [for (final e in entries) if (e.csms != null) FlSpot(x(e.date), e.csms!)];
    final vas = [for (final e in entries) if (e.vasGlobal != null) FlSpot(x(e.date), e.vasGlobal! / 100 * 6)];
    return LineChart(LineChartData(
      minX: 0,
      maxX: (days - 1).toDouble(),
      minY: 0,
      maxY: 6,
      gridData: FlGridData(show: true, drawVerticalLine: false, horizontalInterval: 1,
          getDrawingHorizontalLine: (_) => const FlLine(color: AppColors.lineSoft, strokeWidth: 1)),
      borderData: FlBorderData(show: false),
      titlesData: FlTitlesData(
        topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
        leftTitles: AxisTitles(
          sideTitles: SideTitles(showTitles: true, interval: 1, reservedSize: 22,
              getTitlesWidget: (v, _) => Text(v.toInt().toString(), style: AppTextStyles.caption)),
        ),
        bottomTitles: AxisTitles(
          sideTitles: SideTitles(
            showTitles: true,
            interval: (days / 4).ceilToDouble(),
            reservedSize: 22,
            getTitlesWidget: (v, _) {
              final d = start.add(Duration(days: v.toInt()));
              return Text('${d.day}.${d.month}', style: AppTextStyles.caption);
            },
          ),
        ),
      ),
      lineBarsData: [
        LineChartBarData(spots: csms, color: AppColors.brand, barWidth: 2.5, isCurved: false,
            dotData: FlDotData(show: days <= 30)),
        if (vas.isNotEmpty)
          LineChartBarData(spots: vas, color: const Color(0xFFE08A3C), barWidth: 1.5, dashArray: [4, 3],
              dotData: const FlDotData(show: false)),
      ],
    ));
  }
}
