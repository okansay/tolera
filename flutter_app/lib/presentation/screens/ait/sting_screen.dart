import 'package:flutter/material.dart';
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
import '../../widgets/common/app_text_field.dart';

/// Arı sokmaları — venom immünoterapisinin gerçek yaşamdaki etkinlik göstergesi.
class StingsScreen extends ConsumerWidget {
  const StingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final stings = ref.watch(stingsProvider);
    return AitPage(
      title: 'Arı sokmaları',
      subtitle: 'Tedavi sırasında ve sonrasında sokulma kayıtları',
      refs: ScreenRefs.sting,
      bottom: AppButton(label: 'Sokulma kaydet', full: true, onPressed: () => context.push('/stings/new')),
      children: [
        stings.when(
          loading: () => const LoadingBox(),
          error: (e, _) => ErrorBox(e, onRetry: () => ref.invalidate(stingsProvider)),
          data: (list) => list.isEmpty
              ? const InfoBox('Henüz sokulma kaydı yok. Arı ya da eşek arısı sokarsa buraya kaydet; '
                  'tedavinin seni ne kadar koruduğunu hekimin bu kayıtlardan görür.')
              : Column(children: [
                  for (final s in list)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: AppCard(
                        child: Row(children: [
                          Icon(Icons.emoji_nature_rounded,
                              color: s.reaction == 'systemic' ? AppColors.red : const Color(0xFFD98E04)),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                              Text('${trDate(s.occurredAt)} · ${s.insectLabel}', style: AppTextStyles.bodyBold),
                              Text(
                                [
                                  s.reactionLabel,
                                  if (s.grade != null) 'WAO ${s.grade}',
                                  if (s.autoinjectorUsed) 'otoenjektör kullanıldı',
                                  if (s.emergencyVisit) 'acile gidildi',
                                ].join(' · '),
                                style: AppTextStyles.small,
                              ),
                            ]),
                          ),
                        ]),
                      ),
                    ),
                ]),
        ),
      ],
    );
  }
}

class StingFormScreen extends ConsumerStatefulWidget {
  const StingFormScreen({super.key});
  @override
  ConsumerState<StingFormScreen> createState() => _StingFormScreenState();
}

class _StingFormScreenState extends ConsumerState<StingFormScreen> {
  DateTime _when = DateTime.now();
  String _insect = 'unknown';
  String? _certainty;
  String _reaction = 'local';
  final Set<String> _symptoms = {};
  bool _ai = false, _er = false, _hosp = false;
  final _site = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;

  @override
  void dispose() {
    _site.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final venom = (ref.read(activeCoursesProvider).valueOrNull ?? const <AitCourse>[]).where((c) => c.isVenom).firstOrNull;
    try {
      await AitRepo.logSting({
        'course_id': venom?.id,
        'occurred_at': _when.toUtc().toIso8601String(),
        'insect': _insect,
        'insect_certainty': _certainty,
        'body_site': _site.text.trim().isEmpty ? null : _site.text.trim(),
        'reaction': _reaction,
        'symptoms': _reaction == 'systemic' ? _symptoms.toList() : <String>[],
        'autoinjector_used': _ai,
        'emergency_visit': _er,
        'hospitalized': _hosp,
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      });
      ref.invalidate(stingsProvider);
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e, fallback: 'Kaydedilemedi.'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final refData = ref.watch(referenceProvider);
    return AitPage(
      title: 'Sokulma kaydı',
      refs: ScreenRefs.sting,
      bottom: AppButton(label: _saving ? 'Kaydediliyor…' : 'Kaydet', full: true, onPressed: _saving ? null : _save),
      children: [
        const InfoBox(
          'Sokulduktan sonra nefes darlığı, boğazda sıkışma, baş dönmesi ya da yaygın kurdeşen varsa '
          'önce otoenjektörünü uygula ve 112\'yi ara; kaydı sonra yap.',
          color: AppColors.redSoft,
          icon: Icons.emergency_rounded,
        ),
        const SectionLabel('Ne zaman?'),
        AppCard(
          padding: 14,
          onTap: () async {
            final d = await pickDateTime(context, _when);
            if (d != null) setState(() => _when = d);
          },
          child: Row(children: [
            const Icon(Icons.schedule_rounded, color: AppColors.brand),
            const SizedBox(width: 10),
            Expanded(child: Text(trDateTime(_when), style: AppTextStyles.bodyBold)),
          ]),
        ),
        const SectionLabel('Hangi böcek?'),
        ChoiceRow<String>(
          options: const {'honeybee': 'Bal arısı', 'wasp': 'Yaban arısı', 'hornet': 'Eşek arısı', 'unknown': 'Bilmiyorum'},
          value: _insect,
          onChanged: (v) => setState(() => _insect = v),
        ),
        const SizedBox(height: 8),
        ChoiceRow<String>(
          options: const {'sure': 'Eminim', 'likely': 'Büyük olasılıkla', 'unsure': 'Emin değilim'},
          value: _certainty,
          onChanged: (v) => setState(() => _certainty = v),
        ),
        const SizedBox(height: 10),
        AppTextField(label: 'Sokulan yer', controller: _site, hint: 'ör. sol el'),
        const SectionLabel('Ne oldu?'),
        ChoiceRow<String>(
          options: const {
            'none': 'Hiçbir şey olmadı',
            'local': 'Sokulan yerde şişlik',
            'large_local': 'Büyük şişlik (>10 cm)',
            'systemic': 'Vücudun başka yerinde belirti',
          },
          value: _reaction,
          onChanged: (v) => setState(() => _reaction = v),
        ),
        if (_reaction == 'systemic')
          refData.when(
            loading: () => const LoadingBox(),
            error: (e, _) => ErrorBox(e),
            data: (r) => Padding(
              padding: const EdgeInsets.only(top: 10),
              child: MultiChoice(
                options: {for (final s in r.systemic) s.code: s.label},
                selected: _symptoms,
                accent: AppColors.red,
                accentSoft: AppColors.redSoft,
                onChanged: (s) => setState(() => _symptoms
                  ..clear()
                  ..addAll(s)),
              ),
            ),
          ),
        const SizedBox(height: 8),
        CheckboxListTile(contentPadding: EdgeInsets.zero, value: _ai, onChanged: (v) => setState(() => _ai = v ?? false), title: const Text('Adrenalin otoenjektörü kullandım')),
        CheckboxListTile(contentPadding: EdgeInsets.zero, value: _er, onChanged: (v) => setState(() => _er = v ?? false), title: const Text('Acile gittim')),
        CheckboxListTile(contentPadding: EdgeInsets.zero, value: _hosp, onChanged: (v) => setState(() => _hosp = v ?? false), title: const Text('Hastaneye yatırıldım')),
        AppTextField(label: 'Not', controller: _notes, maxLines: 3),
      ],
    );
  }
}
