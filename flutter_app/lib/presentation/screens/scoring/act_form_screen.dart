import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/act_questions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/providers/scores_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

class ActFormScreen extends ConsumerStatefulWidget {
  const ActFormScreen({super.key});

  @override
  ConsumerState<ActFormScreen> createState() => _ActFormScreenState();
}

class _ActFormScreenState extends ConsumerState<ActFormScreen> {
  int _qIndex = 0;
  final List<int?> _answers = List.filled(actQuestionsTr.length, null);
  bool _submitting = false;

  Future<void> _submit() async {
    if (_answers.any((a) => a == null)) return;
    setState(() => _submitting = true);
    try {
      final score = await ScoresRepo.submitAct(
        q1: _answers[0]!,
        q2: _answers[1]!,
        q3: _answers[2]!,
        q4: _answers[3]!,
        q5: _answers[4]!,
      );
      // Ana sayfadaki "Bugün dolduruldu ✓" ve trend hemen güncellensin
      ref.invalidate(latestScoreProvider);
      ref.invalidate(scoreTrendProvider);
      if (mounted) {
        context.replace('/act/result', extra: score);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Skor gönderilemedi: $e')),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final total = actQuestionsTr.length;
    final q = actQuestionsTr[_qIndex];
    final isLast = _qIndex == total - 1;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Astım Kontrol Testi',
              subtitle: 'Soru ${_qIndex + 1} / $total',
              onBack: () {
                if (_qIndex > 0) {
                  setState(() => _qIndex--);
                } else {
                  context.pop();
                }
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  for (var i = 0; i < total; i++)
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: i < total - 1 ? 4 : 0),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i <= _qIndex ? AppColors.brand : AppColors.line,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'SON 4 HAFTAYI DÜŞÜN',
                      style: TextStyle(
                        fontFamily: 'PlusJakartaSans',
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brand,
                        letterSpacing: 0.6,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(q.q, style: AppTextStyles.title),
                    const SizedBox(height: 24),
                    for (var i = 0; i < q.options.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _OptionRow(
                          index: i + 1,
                          label: q.options[i],
                          selected: _answers[_qIndex] == i + 1,
                          onTap: () => setState(() => _answers[_qIndex] = i + 1),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Row(
                children: [
                  if (_qIndex > 0) ...[
                    Expanded(
                      flex: 1,
                      child: AppButton(
                        label: 'Geri',
                        variant: AppButtonVariant.ghost,
                        size: AppButtonSize.lg,
                        onPressed: () => setState(() => _qIndex--),
                        full: true,
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      label: isLast
                          ? (_submitting ? 'Gönderiliyor…' : 'Tamamla')
                          : 'Devam Et',
                      size: AppButtonSize.lg,
                      full: true,
                      onPressed: _answers[_qIndex] == null || _submitting
                          ? null
                          : () {
                              if (isLast) {
                                _submit();
                              } else {
                                setState(() => _qIndex++);
                              }
                            },
                    ),
                  ),
                ],
              ),
            ),
            const CitationFooter(
              label: 'Nathan RA et al., JACI 2004 — ACT geliştirme çalışması',
              url: 'https://pubmed.ncbi.nlm.nih.gov/14713908/',
            ),
          ],
        ),
      ),
    );
  }
}

class _OptionRow extends StatelessWidget {
  const _OptionRow({
    required this.index,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final int index;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandSoft : AppColors.card,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.brand : AppColors.line,
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(
                color: selected ? AppColors.brand : AppColors.bgAlt,
                shape: BoxShape.circle,
              ),
              alignment: Alignment.center,
              child: Text(
                '$index',
                style: TextStyle(
                  fontFamily: 'PlusJakartaSans',
                  color: selected ? Colors.white : AppColors.ink3,
                  fontWeight: FontWeight.w800,
                  fontSize: 13,
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label, style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600)),
            ),
            if (selected) AppIcons.check(20, AppColors.brand),
          ],
        ),
      ),
    );
  }
}
