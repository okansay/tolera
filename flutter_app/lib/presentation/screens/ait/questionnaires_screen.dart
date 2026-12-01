import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/references.dart';
import '../../../domain/models/ait.dart';
import '../../../domain/providers/ait_provider.dart';
import '../../widgets/ait/ait_widgets.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_pill.dart';

/// Kişinin yaşına, tedavisine (ve astım durumuna) uygun ölçekler — takvime göre sıralı.
class QuestionnairesScreen extends ConsumerWidget {
  const QuestionnairesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cat = ref.watch(catalogProvider);
    final sch = ref.watch(questionnaireScheduleProvider);
    final byCode = {for (final s in sch.valueOrNull ?? const <ScheduleItem>[]) s.code: s};
    return AitPage(
      title: 'Ölçekler',
      subtitle: 'Kontrol ve hayat kalitesi değerlendirmeleri',
      refs: ScreenRefs.questionnaires,
      children: [
        cat.when(
          loading: () => const LoadingBox(),
          error: (e, _) => ErrorBox(e, onRetry: () => ref.invalidate(catalogProvider)),
          data: (list) {
            if (list.isEmpty) {
              return const InfoBox('Önce tedavinizi ekleyin; size uygun ölçekler burada listelenir.');
            }
            final avail = list.where((i) => i.available).toList();
            final due = avail.where((i) => byCode[i.code]?.isDue ?? false).toList()
              ..sort((a, b) => byCode[a.code]!.nextDue.compareTo(byCode[b.code]!.nextDue));
            final rest = avail.where((i) => !due.contains(i)).toList()
              ..sort((a, b) => (byCode[a.code]?.nextDue ?? DateTime(2100))
                  .compareTo(byCode[b.code]?.nextDue ?? DateTime(2100)));
            final pending = list.where((i) => !i.available).toList();
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (due.isNotEmpty) ...[
                const SectionLabel('Sırası gelenler', top: 4),
                for (final i in due) _InstrumentTile(i, byCode[i.code]),
              ] else
                const InfoBox('Şu an doldurman gereken ölçek yok. Sırası gelince bildirim gönderilir.',
                    icon: Icons.check_circle_outline_rounded),
              if (rest.isNotEmpty) ...[
                const SectionLabel('Takvimdeki diğer ölçekler'),
                for (final i in rest) _InstrumentTile(i, byCode[i.code]),
              ],
              if (pending.isNotEmpty) ...[
                const SectionLabel('Lisans / Türkçe form bekleyenler'),
                for (final i in pending) _InstrumentTile(i, byCode[i.code]),
              ],
            ]);
          },
        ),
      ],
    );
  }
}

class _InstrumentTile extends StatelessWidget {
  const _InstrumentTile(this.i, this.s);
  final Instrument i;
  final ScheduleItem? s;

  String _status() {
    if (!i.available) return i.unavailableReason ?? '';
    final last = i.lastCompletedAt != null ? 'Son: ${trDate(i.lastCompletedAt!)}' : 'Henüz doldurulmadı';
    if (s == null) return last;
    if (s!.isOverdue) return 'Gecikti · $last';
    if (s!.isDue) return 'Şimdi doldur · $last';
    return 'Sonraki: ${trDate(s!.nextDue)} · $last';
  }

  @override
  Widget build(BuildContext context) {
    final due = s?.isDue ?? false;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AppCard(
        onTap: i.available ? () => context.push('/questionnaires/${i.code}') : null,
        child: Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Flexible(
                  child: Text(i.shortName,
                      style: AppTextStyles.subtitle.copyWith(color: i.available ? AppColors.ink : AppColors.ink3)),
                ),
                const SizedBox(width: 6),
                AppPill(text: domainLabels[i.domain] ?? '', size: PillSize.sm,
                    background: AppColors.lineSoft, color: AppColors.ink3),
              ]),
              Text(i.name, style: AppTextStyles.small),
              const SizedBox(height: 4),
              Text(_status(),
                  style: AppTextStyles.caption.copyWith(
                      color: s?.isOverdue == true ? AppColors.red : (due ? AppColors.brand : null),
                      fontWeight: due ? FontWeight.w700 : null)),
              if (i.frequency.isNotEmpty)
                Text('Sıklık: ${i.frequency} · dönem: ${i.recall}', style: AppTextStyles.caption),
              if (i.referenceUrl != null)
                InkWell(
                  onTap: () => launchUrl(Uri.parse(i.referenceUrl!), mode: LaunchMode.externalApplication),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text('Kaynak: ${i.reference} ↗',
                        style: AppTextStyles.caption.copyWith(
                            color: AppColors.brand, decoration: TextDecoration.underline)),
                  ),
                ),
            ]),
          ),
          if (i.available)
            Icon(due ? Icons.edit_note_rounded : Icons.chevron_right_rounded,
                color: due ? AppColors.brand : AppColors.ink3)
          else
            const AppPill(text: 'Bekleniyor', size: PillSize.sm, background: AppColors.lineSoft, color: AppColors.ink3),
        ]),
      ),
    );
  }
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
  final Map<String, Set<String>> _multi = {};
  bool _saving = false;

  bool _visible(Map<String, dynamic> it) {
    final gt = it['show_if_gt'];
    if (gt is Map && !gt.entries.every((e) => (_answers[e.key] ?? -1) > (e.value as num).toDouble())) return false;
    final cond = it['show_if'];
    if (cond is! Map) return true;
    return cond.entries.every((e) => _answers[e.key] == (e.value as num).toDouble());
  }

  List<Map<String, dynamic>> _visibleItems(Instrument i) => i.items.where(_visible).toList();

  Future<void> _submit(Instrument inst) async {
    final vis = _visibleItems(inst);
    _answers.removeWhere((k, _) => !vis.any((it) => it['id'] == k));
    if (vis.any((it) => it['type'] != 'multi' && !_answers.containsKey(it['id']))) {
      showSnack(context, 'Lütfen tüm soruları yanıtlayın.', error: true);
      return;
    }
    setState(() => _saving = true);
    try {
      final r = await AitRepo.submitQuestionnaire({
        'instrument': inst.code,
        'answers': <String, Object>{
          ..._answers,
          for (final it in vis.where((it) => it['type'] == 'multi')) it['id'] as String: (_multi[it['id']] ?? <String>{}).toList(),
        },
      });
      ref.invalidate(catalogProvider);
      ref.invalidate(responsesProvider);
      ref.invalidate(questionnaireScheduleProvider);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          title: Text(inst.shortName),
          content: Text(
            '${r.interpretation != null ? '${r.interpretation}\n\n' : ''}'
            'Puan: ${r.total?.toStringAsFixed(r.total! % 1 == 0 ? 0 : 2) ?? '—'}\n'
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
        refs: const [],
        extraRefs: [
          if (i.referenceUrl != null) ('${i.shortName}: ${i.reference}', i.referenceUrl!),
          if (i.turkishValidationUrl != null) ('Türkçe geçerlilik: ${i.turkishValidation ?? ''}', i.turkishValidationUrl!),
        ],
        bottom: AppButton(
          label: _saving
              ? 'Gönderiliyor…'
              : 'Gönder (${_visibleItems(i).where((it) => it['type'] != 'multi' && _answers.containsKey(it['id'])).length}/${_visibleItems(i).where((it) => it['type'] != 'multi').length})',
          full: true,
          onPressed: _saving ? null : () => _submit(i),
        ),
        children: [
          if (i.instructions != null) InfoBox(i.instructions!),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text('Dönem: ${i.recall}', style: AppTextStyles.caption),
          ),
          for (final (n, it) in _visibleItems(i).indexed) _item(i, it, n),
          if (i.referenceUrl == null) ...[
            const SizedBox(height: 12),
            Text('Kaynak: ${i.reference}', style: AppTextStyles.caption),
          ],
        ],
      ),
    );
  }

  Widget _item(Instrument i, Map<String, dynamic> it, int n) {
    final id = it['id'] as String;
    final min = (it['min'] as num?)?.toDouble() ?? i.scaleMin.toDouble();
    final max = (it['max'] as num?)?.toDouble() ?? i.scaleMax.toDouble();
    final itemOpts = (it['options'] as List?)?.cast<Map>();
    Widget input;
    if (it['type'] == 'multi') {
      input = MultiChoice(
        options: {for (final o in (it['options'] as List).cast<Map>()) o['value'] as String: o['label'] as String},
        selected: _multi[id] ?? <String>{},
        onChanged: (v) => setState(() => _multi[id] = v),
      );
    } else if (it['type'] == 'number') {
      input = TextFormField(
        initialValue: _answers[id]?.toStringAsFixed(0),
        keyboardType: TextInputType.number,
        decoration: InputDecoration(hintText: '${min.toInt()}–${max.toInt()}', suffixText: it['unit'] as String?),
        onChanged: (t) {
          final v = double.tryParse(t.replaceAll(',', '.'));
          setState(() {
            if (v == null || v < min || v > max) {
              _answers.remove(id);
            } else {
              _answers[id] = v;
            }
          });
        },
      );
    } else if (itemOpts == null && i.options.isEmpty && max - min > 10) {
      final v = _answers[id];
      input = Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Slider(
          value: v ?? (min + max) / 2, min: min, max: max, divisions: (max - min).toInt(),
          label: v?.toStringAsFixed(0),
          onChanged: (x) => setState(() => _answers[id] = x.roundToDouble()),
        ),
        Row(children: [
          Text(it['min_label'] as String? ?? '${min.toInt()}', style: AppTextStyles.caption),
          const Spacer(),
          Text(v == null ? 'kaydırarak seç' : v.toStringAsFixed(0), style: AppTextStyles.bodyBold),
          const Spacer(),
          Text(it['max_label'] as String? ?? '${max.toInt()}', style: AppTextStyles.caption),
        ]),
      ]);
    } else {
      final src = itemOpts ?? (i.options.isNotEmpty ? i.options : null);
      final opts = src != null
          ? {for (final o in src) (o['value'] as num).toDouble(): o['label'] as String}
          : {for (var v = min.toInt(); v <= max.toInt(); v++) v.toDouble(): '$v'};
      input = ChoiceRow<double>(
        options: opts,
        value: _answers[id],
        onChanged: (v) => setState(() => _answers[id] = v),
      );
    }
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${n + 1}. ${it['text']}', style: AppTextStyles.bodyBold),
          const SizedBox(height: 8),
          input,
        ]),
      ),
    );
  }
}
