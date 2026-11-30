import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/exercise_safety.dart';
import '../../../domain/providers/exercise_provider.dart';
import '../../../domain/providers/peakflow_provider.dart';
import '../../../domain/providers/scores_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_top_bar.dart';

/// Günlük seans öncesi güvenlik kontrolü (3 kademeli kapı).
/// Geçerse sıradaki egzersize gider; sert durdurmada program ekranına döner.
class ExerciseSafetyScreen extends ConsumerStatefulWidget {
  const ExerciseSafetyScreen({super.key});

  @override
  ConsumerState<ExerciseSafetyScreen> createState() => _ExerciseSafetyScreenState();
}

class _ExerciseSafetyScreenState extends ConsumerState<ExerciseSafetyScreen> {
  final Map<String, bool> _answers = {};
  SafetyResult? _result;
  bool _parentOk = false;

  bool get _allAnswered => safetyQuestions.every((q) => _answers.containsKey(q.key));

  void _evaluate() {
    final pef = ref.read(latestPeakFlowProvider).valueOrNull;
    final act = ref.read(latestScoreProvider).valueOrNull;
    final r = evaluateSafety(
      answers: Map.of(_answers),
      pefZone: pef?.zone,
      pefAt: pef?.measuredAt,
      actControlLevel: act?.controlLevel,
      actAt: act?.scoredAt,
    );
    setState(() => _result = r);
    if (r.tier == SafetyTier.hard) {
      // Sert durdurma hemen kaydedilir (rapor: "güvenlik nedeniyle yapılmadı")
      ref.read(exerciseTodayProvider.notifier).recordSafety(r);
    }
  }

  Future<void> _continue() async {
    final r = _result!.copyWith(parentConfirmed: _result!.tier == SafetyTier.soft && _parentOk);
    await ref.read(exerciseTodayProvider.notifier).recordSafety(r);
    if (!mounted) return;
    final next = ref.read(exerciseTodayProvider).nextStep ?? 1;
    context.pushReplacement('/exercise/step/$next');
  }

  @override
  Widget build(BuildContext context) {
    final pef = ref.watch(latestPeakFlowProvider).valueOrNull;
    final act = ref.watch(latestScoreProvider).valueOrNull;
    final now = DateTime.now();
    final pefToday = pef != null &&
        pef.measuredAt.toLocal().year == now.year &&
        pef.measuredAt.toLocal().month == now.month &&
        pef.measuredAt.toLocal().day == now.day;
    final r = _result;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Bugün egzersize hazır mısın?', onBack: () => context.pop()),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  Text(
                    'Her gün başlamadan önce 3 kısa soru. Dürüst cevap ver — '
                    'amacımız egzersizi güvenli yapmak.',
                    style: AppTextStyles.small.copyWith(color: AppColors.ink2),
                  ),
                  const SizedBox(height: 12),
                  for (final q in safetyQuestions)
                    _YesNo(
                      question: q.text,
                      value: _answers[q.key],
                      enabled: r == null,
                      onChanged: (v) => setState(() => _answers[q.key] = v),
                    ),
                  const SizedBox(height: 8),
                  AppCard(
                    padding: 12,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Uygulamadaki son kayıtların', style: AppTextStyles.bodyBold),
                        const SizedBox(height: 6),
                        _InfoRow(
                          label: 'Bugünkü peak flow',
                          value: !pefToday
                              ? 'Ölçüm yok'
                              : switch (pef.zone) {
                                  'red' => 'Kırmızı bölge',
                                  'yellow' => 'Sarı bölge',
                                  'green' => 'Yeşil bölge',
                                  _ => '${pef.pefValue} L/dk',
                                },
                          color: pefToday && pef.zone == 'red'
                              ? AppColors.red
                              : pefToday && pef.zone == 'yellow'
                                  ? AppColors.yellow
                                  : AppColors.ink2,
                        ),
                        _InfoRow(
                          label: 'Son ACT',
                          value: act == null
                              ? 'Henüz doldurulmadı'
                              : '${act.totalScore} puan · '
                                  '${now.difference(act.scoredAt.toLocal()).inDays} gün önce',
                          color: act?.controlLevel == 'uncontrolled' ? AppColors.yellow : AppColors.ink2,
                        ),
                      ],
                    ),
                  ),
                  if (r != null) ...[
                    const SizedBox(height: 16),
                    _ResultCard(result: r),
                    if (r.tier == SafetyTier.soft) ...[
                      const SizedBox(height: 10),
                      InkWell(
                        onTap: () => setState(() => _parentOk = !_parentOk),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Checkbox(
                              value: _parentOk,
                              onChanged: (v) => setState(() => _parentOk = v ?? false),
                            ),
                            Expanded(
                              child: Padding(
                                padding: const EdgeInsets.only(top: 12),
                                child: Text(
                                  'Ebeveyn olarak: çocuğumun bugün egzersiz yapmasında '
                                  'sakınca görmüyorum ve hekimimizin önerisi doğrultusunda '
                                  'devam ediyoruz.',
                                  style: AppTextStyles.small,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    if (r.actStale) ...[
                      const SizedBox(height: 10),
                      AppCard(
                        padding: 12,
                        onTap: () => context.push('/act'),
                        child: Row(
                          children: [
                            const Text('📝', style: TextStyle(fontSize: 18)),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Son 4 haftada astım kontrol testi (ACT) doldurulmamış. '
                                'Doldurmak için dokun — egzersizi engellemez.',
                                style: AppTextStyles.small,
                              ),
                            ),
                            const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: _buttons(r),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buttons(SafetyResult? r) {
    if (r == null) {
      return AppButton(
        label: 'Değerlendir',
        full: true,
        size: AppButtonSize.lg,
        // Son PEF/ACT yüklenmeden değerlendirme yapma (kırmızı bölge kaçmasın)
        onPressed: _allAnswered &&
                !ref.watch(latestPeakFlowProvider).isLoading &&
                !ref.watch(latestScoreProvider).isLoading
            ? _evaluate
            : null,
      );
    }
    if (r.tier == SafetyTier.hard) {
      return Row(
        children: [
          Expanded(
            child: AppButton(
              label: 'Programa dön',
              variant: AppButtonVariant.ghost,
              full: true,
              size: AppButtonSize.lg,
              onPressed: () => context.pop(),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: AppButton(
              label: 'Aksiyon planı',
              variant: AppButtonVariant.danger,
              full: true,
              size: AppButtonSize.lg,
              onPressed: () => context.pushReplacement('/action-plan'),
            ),
          ),
        ],
      );
    }
    return AppButton(
      label: 'Egzersize başla',
      full: true,
      size: AppButtonSize.lg,
      onPressed: r.tier == SafetyTier.ok || _parentOk ? _continue : null,
    );
  }
}

class _YesNo extends StatelessWidget {
  const _YesNo({
    required this.question,
    required this.value,
    required this.onChanged,
    required this.enabled,
  });
  final String question;
  final bool? value;
  final ValueChanged<bool> onChanged;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    Widget choice(String label, bool v) {
      final selected = value == v;
      final color = v ? AppColors.red : AppColors.green;
      return Expanded(
        child: InkWell(
          onTap: enabled ? () => onChanged(v) : null,
          borderRadius: BorderRadius.circular(10),
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(
              color: selected ? color.withValues(alpha: 0.15) : AppColors.bgAlt,
              border: Border.all(color: selected ? color : Colors.transparent, width: 1.5),
              borderRadius: BorderRadius.circular(10),
            ),
            alignment: Alignment.center,
            child: Text(
              label,
              style: AppTextStyles.bodyBold.copyWith(color: selected ? color : AppColors.ink2),
            ),
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        padding: 12,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(question, style: AppTextStyles.body),
            const SizedBox(height: 10),
            Row(
              children: [
                choice('Hayır', false),
                const SizedBox(width: 10),
                choice('Evet', true),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTextStyles.small)),
          Text(value, style: AppTextStyles.small.copyWith(color: color, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _ResultCard extends StatelessWidget {
  const _ResultCard({required this.result});
  final SafetyResult result;

  @override
  Widget build(BuildContext context) {
    final (bg, fg, title, body) = switch (result.tier) {
      SafetyTier.hard => (
          AppColors.redTint,
          AppColors.red,
          '⛔ Bugün egzersiz yapma',
          'Belirtilerin varken egzersiz uygun değil. Kurtarıcı ilacını kullan, '
              'aksiyon planındaki adımları uygula. Belirtiler geçmezse ya da '
              'kötüleşirse hekimine başvur.',
        ),
      SafetyTier.soft => (
          AppColors.yellowTint,
          AppColors.yellow,
          '⚠️ Dikkatli ol',
          'Astımın şu sıralar tam kontrol altında görünmüyor. Egzersize devam '
              'etmeden önce durumu hekiminle konuşmanı öneririz. Devam edersen '
              'yavaş yap ve belirti olursa hemen dur.',
        ),
      SafetyTier.ok => (
          AppColors.greenTint,
          AppColors.green,
          '✅ Hazırsın',
          'Bugün egzersiz için bir engel görünmüyor. Belirti olursa hemen dur.',
        ),
    };
    return AppCard(
      background: bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: AppTextStyles.subtitle.copyWith(color: fg, fontSize: 17)),
          const SizedBox(height: 6),
          Text(body, style: AppTextStyles.small.copyWith(color: AppColors.ink)),
          if (result.reasons.isNotEmpty) ...[
            const SizedBox(height: 8),
            for (final reason in result.reasons)
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Text('• ${safetyReasonText[reason] ?? reason}',
                    style: AppTextStyles.small.copyWith(color: AppColors.ink2)),
              ),
          ],
        ],
      ),
    );
  }
}
