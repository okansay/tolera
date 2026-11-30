import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/symptom.dart';
import '../../../domain/providers/symptoms_provider.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

class SymptomHistoryScreen extends ConsumerWidget {
  const SymptomHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final symptoms = ref.watch(symptomsProvider);
    final triggers = ref.watch(triggersProvider);

    return SafeArea(
      child: Column(
        children: [
          AppTopBar(
            title: 'Semptomlar',
            trailing: GestureDetector(
              onTap: () => context.push('/symptoms/entry'),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(color: Color(0x4D0B5FFF), blurRadius: 12, offset: Offset(0, 4)),
                  ],
                ),
                child: AppIcons.plus(20, Colors.white),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const AppSectionHeader(title: '30 Günlük Isı Haritası'),
                  AppCard(
                    padding: 14,
                    child: SizedBox(
                      height: 180,
                      child: symptoms.when(
                        data: (list) => _Heatmap(symptoms: list),
                        loading: () => const Center(child: CircularProgressIndicator()),
                        error: (_, __) => Center(
                          child: Text('Veri yok', style: AppTextStyles.small),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const AppSectionHeader(title: 'Top Tetikleyiciler'),
                  AppCard(
                    padding: 14,
                    child: triggers.when(
                      data: (list) {
                        if (list.isEmpty) {
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 20),
                            child: Text(
                              'Henüz tetikleyici verisi yok',
                              textAlign: TextAlign.center,
                              style: AppTextStyles.small,
                            ),
                          );
                        }
                        return Column(
                          children: [
                            for (final (i, t) in list.take(5).indexed)
                              _TriggerBar(
                                label: _humanTrigger(t.trigger),
                                pct: t.pct,
                                color: _triggerColor(i),
                                last: i == list.take(5).length - 1,
                              ),
                          ],
                        );
                      },
                      loading: () => const Padding(
                        padding: EdgeInsets.all(20),
                        child: Center(child: CircularProgressIndicator()),
                      ),
                      error: (_, __) => Text('Veri yok', style: AppTextStyles.small),
                    ),
                  ),
                  const SizedBox(height: 20),
                  const AppSectionHeader(title: 'Son Girişler'),
                  symptoms.when(
                    data: (list) => Column(
                      children: [
                        for (final s in list.take(10))
                          Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _SymptomEntry(symptom: s),
                          ),
                      ],
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ],
              ),
            ),
          ),
          const CitationFooter(
            label: 'GINA 2026 Strategy Report — semptom takip önerileri',
            url: 'https://ginasthma.org/reports/',
          ),
        ],
      ),
    );
  }

  String _humanTrigger(String id) {
    return const {
      'cold_air': 'Soğuk hava',
      'exercise': 'Egzersiz',
      'allergen': 'Alerjen',
      'smoke': 'Sigara dumanı',
      'perfume': 'Parfüm',
      'stress': 'Stres',
      'infection': 'Enfeksiyon',
      'food': 'Besin',
      'dust': 'Toz',
      'other': 'Diğer',
    }[id] ?? id;
  }

  Color _triggerColor(int i) {
    return const [
      AppColors.sky,
      AppColors.peach,
      AppColors.mint,
      AppColors.lavender,
      AppColors.rose,
    ][i % 5];
  }
}

class _Heatmap extends StatelessWidget {
  const _Heatmap({required this.symptoms});
  final List<Symptom> symptoms;

  @override
  Widget build(BuildContext context) {
    final today = DateTime.now();
    final byDate = <String, int>{};
    for (final s in symptoms) {
      final key = '${s.recordedAt.year}-${s.recordedAt.month}-${s.recordedAt.day}';
      byDate[key] = (byDate[key] ?? 0) > s.severity ? byDate[key]! : s.severity;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        const cols = 5;
        const rows = 7;
        final cellW = (constraints.maxWidth - 4 * 5) / cols;
        return Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var r = 0; r < rows; r++)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    for (var c = 0; c < cols; c++) ...[
                      Builder(
                        builder: (_) {
                          final daysAgo = (cols - c - 1) * rows + (rows - r - 1);
                          final date = today.subtract(Duration(days: daysAgo));
                          final key = '${date.year}-${date.month}-${date.day}';
                          final sev = byDate[key] ?? 0;
                          return Container(
                            width: cellW,
                            height: 18,
                            decoration: BoxDecoration(
                              color: _cellColor(sev),
                              borderRadius: BorderRadius.circular(6),
                            ),
                          );
                        },
                      ),
                      if (c < cols - 1) const SizedBox(width: 5),
                    ],
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Az', style: AppTextStyles.caption.copyWith(fontSize: 11)),
                Row(
                  children: [
                    for (final s in [0, 1, 2, 3])
                      Container(
                        width: 14,
                        height: 8,
                        margin: const EdgeInsets.symmetric(horizontal: 1.5),
                        decoration: BoxDecoration(
                          color: _cellColor(s),
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                  ],
                ),
                Text('Şiddetli', style: AppTextStyles.caption.copyWith(fontSize: 11)),
              ],
            ),
          ],
        );
      },
    );
  }

  Color _cellColor(int s) {
    switch (s) {
      case 0:
        return AppColors.greenSoft;
      case 1:
        return AppColors.greenSoft;
      case 2:
        return AppColors.yellow.withValues(alpha: 0.5);
      default:
        return AppColors.red.withValues(alpha: 0.6);
    }
  }
}

class _TriggerBar extends StatelessWidget {
  const _TriggerBar({
    required this.label,
    required this.pct,
    required this.color,
    required this.last,
  });

  final String label;
  final double pct;
  final Color color;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
      decoration: BoxDecoration(
        border: Border(
          bottom: last ? BorderSide.none : const BorderSide(color: AppColors.lineSoft),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(label, style: AppTextStyles.bodyBold.copyWith(fontSize: 14))),
              Text('%${pct.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontFamily: 'PlusJakartaSans',
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: color,
                  )),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: (pct / 100).clamp(0, 1),
              minHeight: 8,
              backgroundColor: AppColors.line,
              valueColor: AlwaysStoppedAnimation(color),
            ),
          ),
        ],
      ),
    );
  }
}

class _SymptomEntry extends StatelessWidget {
  const _SymptomEntry({required this.symptom});
  final Symptom symptom;

  @override
  Widget build(BuildContext context) {
    final sev = symptom.severity;
    final (color, label) = sev <= 1
        ? (AppColors.green, 'Hafif')
        : sev == 2
            ? (AppColors.yellow, 'Orta')
            : (AppColors.red, 'Şiddetli');

    return AppCard(
      padding: 14,
      radius: 16,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
              const SizedBox(width: 8),
              Text(
                _dayLabel(symptom.recordedAt),
                style: AppTextStyles.bodyBold,
              ),
              const SizedBox(width: 6),
              Text(
                _hm(symptom.recordedAt),
                style: AppTextStyles.caption,
              ),
              const Spacer(),
              AppPill(
                text: label,
                background: color.withValues(alpha: 0.16),
                color: color,
                size: PillSize.sm,
              ),
            ],
          ),
          if (symptom.triggers != null && symptom.triggers!.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final t in symptom.triggers!.take(4))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.bgAlt,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      _human(t),
                      style: const TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.ink2,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (symptom.notes != null && symptom.notes!.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(symptom.notes!, style: AppTextStyles.small),
          ],
        ],
      ),
    );
  }

  String _human(String t) =>
      const {
        'cold_air': 'Soğuk hava',
        'exercise': 'Egzersiz',
        'allergen': 'Alerjen',
        'smoke': 'Sigara dumanı',
        'perfume': 'Parfüm',
        'stress': 'Stres',
        'infection': 'Enfeksiyon',
        'food': 'Besin',
        'dust': 'Toz',
        'other': 'Diğer',
      }[t] ?? t;

  String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final entry = DateTime(d.year, d.month, d.day);
    final diff = today.difference(entry).inDays;
    if (diff == 0) return 'Bugün';
    if (diff == 1) return 'Dün';
    return '${d.day}/${d.month}';
  }

  String _hm(DateTime d) =>
      '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
}
