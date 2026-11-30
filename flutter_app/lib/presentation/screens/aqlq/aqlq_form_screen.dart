import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/constants/aqlq_questions.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/aqlq_score.dart';
import '../../../domain/providers/aqlq_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/common/citation_footer.dart';

class AqlqFormScreen extends ConsumerStatefulWidget {
  const AqlqFormScreen({super.key});

  @override
  ConsumerState<AqlqFormScreen> createState() => _AqlqFormScreenState();
}

class _AqlqFormScreenState extends ConsumerState<AqlqFormScreen> {
  int _idx = 0;
  final List<int?> _answers = List.filled(15, null);
  bool _saving = false;

  Future<void> _submit() async {
    if (_answers.any((a) => a == null)) return;
    setState(() => _saving = true);
    try {
      final score = await AqlqRepo.submit(_answers.cast<int>());
      ref.invalidate(latestAqlqProvider);
      if (mounted) context.replace('/aqlq/result', extra: score);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Hata: $e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final q = aqlqQuestionsTr[_idx];
    final isLast = _idx == aqlqQuestionsTr.length - 1;
    final domainNo = q.domain == 'symptom'
        ? '$_idx/5'
        : q.domain == 'activity'
            ? '${_idx - 4}/3'
            : q.domain == 'emotional'
                ? '${_idx - 7}/3'
                : '${_idx - 10}/4';

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(
              title: 'Yaşam Kalitesi',
              subtitle: 'Mini-AQLQ · ${_idx + 1}/15',
              // Top-bar back button always exits the questionnaire — it's the
              // navigation back. Use the bottom "Geri" button to step back
              // one question at a time.
              onBack: () async {
                if (_idx > 0 && mounted) {
                  final exit = await showDialog<bool>(
                    context: context,
                    builder: (ctx) => AlertDialog(
                      title: const Text('Anketten çık?'),
                      content: const Text(
                          'Cevapların kaydedilmedi. Ankete daha sonra devam edebilirsin.'),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Vazgeç')),
                        TextButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Çık')),
                      ],
                    ),
                  );
                  if (exit == true && mounted) context.pop();
                } else {
                  context.pop();
                }
              },
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Row(
                children: [
                  for (var i = 0; i < 15; i++)
                    Expanded(
                      child: Container(
                        margin: EdgeInsets.only(right: i < 14 ? 3 : 0),
                        height: 4,
                        decoration: BoxDecoration(
                          color: i < _idx + 1 ? AppColors.brand : AppColors.line,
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
                    AppPill(
                      text: '${(domainLabelsTr[q.domain] ?? q.domain).toUpperCase()} · Soru $domainNo',
                      background: AppColors.brandSoft,
                      color: AppColors.brand,
                    ),
                    const SizedBox(height: 12),
                    Text(q.text, style: AppTextStyles.title),
                    const SizedBox(height: 24),
                    AppCard(
                      padding: 20,
                      radius: 20,
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Her zaman', style: AppTextStyles.caption),
                              Text('Hiç', style: AppTextStyles.caption),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              for (var i = 1; i <= 7; i++)
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => setState(() => _answers[_idx] = i),
                                    child: Container(
                                      margin: EdgeInsets.only(right: i < 7 ? 6 : 0),
                                      height: 56,
                                      decoration: BoxDecoration(
                                        color: _answers[_idx] == i ? AppColors.brand : AppColors.bgAlt,
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: _answers[_idx] == i ? AppColors.brand : Colors.transparent,
                                          width: 2,
                                        ),
                                      ),
                                      alignment: Alignment.center,
                                      child: Text(
                                        '$i',
                                        style: TextStyle(
                                          fontFamily: 'PlusJakartaSans',
                                          fontSize: 18,
                                          fontWeight: FontWeight.w800,
                                          color: _answers[_idx] == i ? Colors.white : AppColors.ink2,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Çok rahatsız', style: AppTextStyles.caption),
                              Text('Rahat', style: AppTextStyles.caption),
                            ],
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
              child: Row(
                children: [
                  if (_idx > 0) ...[
                    Expanded(
                      child: AppButton(
                        label: 'Geri',
                        variant: AppButtonVariant.ghost,
                        size: AppButtonSize.lg,
                        full: true,
                        onPressed: () => setState(() => _idx--),
                      ),
                    ),
                    const SizedBox(width: 10),
                  ],
                  Expanded(
                    flex: 2,
                    child: AppButton(
                      label: isLast ? (_saving ? 'Gönderiliyor…' : 'Tamamla') : 'Devam Et',
                      size: AppButtonSize.lg,
                      full: true,
                      onPressed: _answers[_idx] == null || _saving
                          ? null
                          : () => isLast ? _submit() : setState(() => _idx++),
                    ),
                  ),
                ],
              ),
            ),
            const CitationFooter(
              label: 'Juniper EF et al., Thorax 1992 — AQLQ',
              url: 'https://pubmed.ncbi.nlm.nih.gov/1549827/',
            ),
          ],
        ),
      ),
    );
  }
}
