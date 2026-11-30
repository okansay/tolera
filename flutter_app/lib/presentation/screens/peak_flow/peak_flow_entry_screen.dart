import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/peakflow_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_segmented.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

class PeakFlowEntryScreen extends ConsumerStatefulWidget {
  const PeakFlowEntryScreen({super.key});

  @override
  ConsumerState<PeakFlowEntryScreen> createState() => _PeakFlowEntryScreenState();
}

class _PeakFlowEntryScreenState extends ConsumerState<PeakFlowEntryScreen> {
  int _value = 380;
  int _sessionIdx = 0;
  bool _saving = false;

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await PeakFlowRepo.create(
        pefValue: _value,
        session: _sessionIdx == 0 ? 'morning' : 'evening',
      );
      ref.invalidate(peakFlowListProvider);
      ref.invalidate(latestPeakFlowProvider);
      if (mounted) context.pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Kaydedilemedi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    // Reactive: read latest to compute personal best & zone preview.
    final latest = ref.watch(latestPeakFlowProvider);
    final pb = latest.maybeWhen(data: (p) => p?.personalBest, orElse: () => null) ?? 450;
    final pct = (_value / pb * 100).clamp(0, 100).round();
    final (zoneColor, zoneLabel) = pct >= 80
        ? (AppColors.green, 'Yeşil bölge')
        : pct >= 60
            ? (AppColors.yellow, 'Sarı bölge')
            : (AppColors.red, 'Kırmızı bölge');

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Peak Flow Ölçümü', onBack: () => context.pop()),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Oturum',
                      style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700),
                    ),
                    const SizedBox(height: 8),
                    AppSegmented(
                      options: const ['Sabah', 'Akşam'],
                      selected: _sessionIdx,
                      onChanged: (i) => setState(() => _sessionIdx = i),
                    ),
                    const SizedBox(height: 24),
                    AppCard(
                      padding: 24,
                      radius: 24,
                      child: Column(
                        children: [
                          Text(
                            'PEF Değeri',
                            style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                '$_value',
                                style: const TextStyle(
                                  fontFamily: 'PlusJakartaSans',
                                  fontSize: 72,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.ink,
                                  letterSpacing: -3,
                                  height: 1,
                                ),
                              ),
                              Padding(
                                padding: const EdgeInsets.only(bottom: 12, left: 8),
                                child: Text('L/min',
                                    style: AppTextStyles.bodyBold.copyWith(color: AppColors.ink3)),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Slider(
                            value: _value.toDouble(),
                            min: 50,
                            max: 800,
                            divisions: 75,
                            activeColor: zoneColor,
                            inactiveColor: AppColors.line,
                            onChanged: (v) => setState(() => _value = v.round()),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Kişisel best: $pb', style: AppTextStyles.small),
                              AppPill(
                                text: '%$pct  ·  $zoneLabel',
                                background: zoneColor.withValues(alpha: 0.18),
                                color: zoneColor,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    AppCard(
                      padding: 16,
                      radius: 20,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Bölgeler', style: AppTextStyles.bodyBold),
                          const SizedBox(height: 10),
                          _ZoneRow(
                            color: AppColors.green,
                            label: 'Yeşil — ≥%80',
                            desc: 'Astım kontrol altında.',
                          ),
                          _ZoneRow(
                            color: AppColors.yellow,
                            label: 'Sarı — %60-79',
                            desc: 'Aksiyon planını kontrol et.',
                          ),
                          _ZoneRow(
                            color: AppColors.red,
                            label: 'Kırmızı — <%60',
                            desc: 'Acil — kurtarıcı + hekime başvur.',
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
                label: _saving ? 'Kaydediliyor…' : 'Kaydet',
                full: true,
                size: AppButtonSize.lg,
                onPressed: _saving ? null : _save,
              ),
            ),
            const CitationFooter(
              label: 'Nunn & Gregg, BMJ 1989 — PEF regresyon denklemleri',
              url: 'https://pubmed.ncbi.nlm.nih.gov/2497892/',
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoneRow extends StatelessWidget {
  const _ZoneRow({required this.color, required this.label, required this.desc});
  final Color color;
  final String label;
  final String desc;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 14,
            height: 14,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
                Text(desc, style: AppTextStyles.caption),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
