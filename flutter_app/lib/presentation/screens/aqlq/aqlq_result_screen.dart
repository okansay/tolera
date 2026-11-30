import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/aqlq_score.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

class AqlqResultScreen extends StatelessWidget {
  const AqlqResultScreen({super.key, required this.score});
  final AqlqScore score;

  @override
  Widget build(BuildContext context) {
    final values = [
      score.symptomScore?.toDouble() ?? 0,
      score.activityScore?.toDouble() ?? 0,
      score.emotionalScore?.toDouble() ?? 0,
      score.environmentalScore?.toDouble() ?? 0,
    ];
    final labels = ['Semptom', 'Aktivite', 'Duygusal', 'Çevre'];

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'AQLQ Sonucu', onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      padding: 24,
                      radius: 24,
                      background: AppColors.brandSoft,
                      child: Column(
                        children: [
                          Text('Genel Yaşam Kalitesi', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
                          const SizedBox(height: 8),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                score.totalScore?.toStringAsFixed(1) ?? '—',
                                style: const TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 60,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.brand,
                                  letterSpacing: -2,
                                  height: 1,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 10, left: 6),
                                child: Text('/ 7',
                                    style: AppTextStyles.bodyBold.copyWith(color: AppColors.ink2)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: SizedBox(
                        height: 240,
                        child: RadarChart(
                          RadarChartData(
                            radarBackgroundColor: Colors.transparent,
                            tickCount: 7,
                            ticksTextStyle: const TextStyle(color: Colors.transparent, fontSize: 0),
                            tickBorderData: const BorderSide(color: AppColors.line),
                            radarBorderData: const BorderSide(color: AppColors.line),
                            gridBorderData: const BorderSide(color: AppColors.lineSoft),
                            titleTextStyle: AppTextStyles.bodyBold,
                            getTitle: (i, _) => RadarChartTitle(text: labels[i]),
                            dataSets: [
                              RadarDataSet(
                                fillColor: AppColors.brand.withValues(alpha: 0.18),
                                borderColor: AppColors.brand,
                                entryRadius: 4,
                                dataEntries: values.map((v) => RadarEntry(value: v)).toList(),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      child: Column(
                        children: [
                          for (var i = 0; i < 4; i++)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: Row(
                                children: [
                                  Expanded(child: Text(labels[i], style: AppTextStyles.body)),
                                  Text(
                                    values[i].toStringAsFixed(1),
                                    style: AppTextStyles.bodyBold.copyWith(
                                      color: values[i] >= 5
                                          ? AppColors.green
                                          : values[i] >= 3
                                              ? AppColors.yellow
                                              : AppColors.red,
                                    ),
                                  ),
                                ],
                              ),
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
              child: AppButton(
                label: 'Ana Sayfaya Dön',
                full: true,
                size: AppButtonSize.lg,
                onPressed: () => context.go('/home'),
              ),
            ),
            const MedicalDisclaimer(),
            const CitationFooter(
              label: 'Juniper EF et al., Thorax 1992 — AQLQ değerlendirme',
              url: 'https://pubmed.ncbi.nlm.nih.gov/1549827/',
            ),
          ],
        ),
      ),
    );
  }
}
