import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/ait.dart';
import '../../../domain/providers/ait_provider.dart';
import '../../widgets/ait/ait_widgets.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_pill.dart';

/// Kişinin yaşına ve tedavisine uygun ölçekler.
class QuestionnairesScreen extends ConsumerWidget {
  const QuestionnairesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cat = ref.watch(catalogProvider);
    return AitPage(
      title: 'Ölçekler',
      subtitle: 'Kontrol ve hayat kalitesi değerlendirmeleri',
      children: [
        cat.when(
          loading: () => const LoadingBox(),
          error: (e, _) => ErrorBox(e, onRetry: () => ref.invalidate(catalogProvider)),
          data: (list) {
            if (list.isEmpty) {
              return const InfoBox('Önce tedavinizi ekleyin; size uygun ölçekler burada listelenir.');
            }
            final avail = list.where((i) => i.available).toList();
            final pending = list.where((i) => !i.available).toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final i in avail) _InstrumentTile(i),
              if (pending.isNotEmpty) ...[
                const SectionLabel('Yakında'),
                for (final i in pending) _InstrumentTile(i),
              ],
            ]);
          },
        ),
      ],
    );
  }
}

class _InstrumentTile extends StatelessWidget {
  const _InstrumentTile(this.i);
  final Instrument i;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: AppCard(
          onTap: i.available ? () => context.push('/questionnaires/${i.code}') : null,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(i.shortName, style: AppTextStyles.subtitle.copyWith(color: i.available ? AppColors.ink : AppColors.ink3)),
                Text(i.name, style: AppTextStyles.small),
                const SizedBox(height: 4),
                Text(
                  i.available
                      ? (i.lastCompletedAt != null ? 'Son: ${trDate(i.lastCompletedAt!)}' : 'Henüz doldurulmadı')
                      : (i.unavailableReason ?? ''),
                  style: AppTextStyles.caption,
                ),
              ]),
            ),
            if (i.available)
              const Icon(Icons.chevron_right_rounded, color: AppColors.ink3)
            else
              const AppPill(text: 'Bekleniyor', size: PillSize.sm, background: AppColors.lineSoft, color: AppColors.ink3),
          ]),
        ),
      );
}

/// Genel ölçek doldurma ekranı — madde metinleri sunucudan gelir.
class QuestionnaireFormScreen extends ConsumerStatefulWidget {
  const QuestionnaireFormScreen({super.key, required this.code});
  final String code;
  @override
  ConsumerState<QuestionnaireFormScreen> createState() => _QuestionnaireFormScreenState();
}

class _QuestionnaireFormScreenState extends ConsumerState<QuestionnaireFormScreen> {
  final Map<String, double> _answers = {};
  bool _saving = false;

  Future<void> _submit(Instrument inst) async {
    if (_answers.length < inst.items.length) {
      showSnack(context, 'Lütfen tüm soruları yanıtlayın.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final r = await AitRepo.submitQuestionnaire({'instrument': inst.code, 'answers': _answers});
      ref.invalidate(catalogProvider);
      ref.invalidate(responsesProvider);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(inst.shortName),
          content: Text(
            'Puanınız: ${r.total?.toStringAsFixed(2) ?? '—'}\n'
            '(${inst.higherIsBetter ? 'yüksek puan daha iyi' : 'düşük puan daha iyi'})\n\n'
            'Sonuç hekim raporunuza eklenir.',
          ),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: const Text('Tamam'))],
        ),
      );
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e, fallback: 'Gönderilemedi.'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final inst = ref.watch(instrumentProvider(widget.code));
    return inst.when(
      loading: () => const Scaffold(body: LoadingBox()),
      error: (e, _) => Scaffold(body: ErrorBox(e)),
      data: (i) => AitPage(
        title: i.shortName,
        subtitle: i.title ?? i.name,
        bottom: AppButton(
          label: _saving ? 'Gönderiliyor…' : 'Gönder (${_answers.length}/${i.items.length})',
          full: true,
          onPressed: _saving ? null : () => _submit(i),
        ),
        children: [
          if (i.instructions != null) InfoBox(i.instructions!),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Dönem: ${i.recall}', style: AppTextStyles.caption),
          ),
          for (var n = 0; n < i.items.length; n++) _item(i, n),
          const SizedBox(height: 12),
          Text('Kaynak: ${i.reference}${i.turkishValidation != null ? '\nTürkçe geçerlilik: ${i.turkishValidation}' : ''}',
              style: AppTextStyles.caption),
        ],
      ),
    );
  }

  Widget _item(Instrument i, int n) {
    final it = i.items[n];
    final id = it['id'] as String;
    final min = (it['min'] as num?)?.toInt() ?? i.scaleMin;
    final max = (it['max'] as num?)?.toInt() ?? i.scaleMax;
    final opts = i.options.isNotEmpty
        ? {for (final o in i.options) (o['value'] as num).toDouble(): o['label'] as String}
        : {for (var v = min; v <= max; v++) v.toDouble(): '$v'};
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${n + 1}. ${it['text']}', style: AppTextStyles.bodyBold),
          const SizedBox(height: 8),
          ChoiceRow<double>(
            options: opts,
            value: _answers[id],
            onChanged: (v) => setState(() => _answers[id] = v),
          ),
        ]),
      ),
    );
  }
}
