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

/// Tanılar ve kilo/boy. Tanılar hangi kontrol ve yaşam kalitesi ölçeklerinin
/// takvime gireceğini belirler.
class ClinicalScreen extends ConsumerStatefulWidget {
  const ClinicalScreen({super.key});
  @override
  ConsumerState<ClinicalScreen> createState() => _ClinicalScreenState();
}

class _ClinicalScreenState extends ConsumerState<ClinicalScreen> {
  final _w = TextEditingController();
  final _h = TextEditingController();
  Set<String>? _dx;
  bool _saving = false;

  void _init(ClinicalProfile p) {
    if (_dx != null) return;
    _dx = {...p.diagnoses};
    _w.text = p.weightKg?.toStringAsFixed(1).replaceAll('.0', '') ?? '';
    _h.text = p.heightCm?.toStringAsFixed(0) ?? '';
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    double? n(String t) => double.tryParse(t.trim().replaceAll(',', '.'));
    try {
      await AitRepo.saveClinical({
        'diagnoses': _dx!.toList(),
        if (_w.text.trim().isNotEmpty) 'weight_kg': n(_w.text),
        if (_h.text.trim().isNotEmpty) 'height_cm': n(_h.text),
      });
      ref.invalidate(clinicalProvider);
      ref.invalidate(catalogProvider);
      ref.invalidate(questionnaireScheduleProvider);
      if (mounted) context.pop(true);
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e, fallback: 'Kaydedilemedi.'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cp = ref.watch(clinicalProvider);
    return cp.when(
      loading: () => const Scaffold(body: LoadingBox()),
      error: (e, _) => Scaffold(body: ErrorBox(e)),
      data: (p) {
        if (p != null) _init(p);
        _dx ??= {};
        return AitPage(
          title: 'Tanılar ve ölçüler',
          subtitle: 'Takip edilecek hastalıkları belirler',
          refs: ScreenRefs.clinical,
          bottom: AppButton(label: _saving ? 'Kaydediliyor…' : 'Kaydet', full: true, onPressed: _saving ? null : _save),
          children: [
            const SectionLabel('Tanılar (hekiminin koyduğu)', top: 4),
            MultiChoice(
              options: diagnosisLabels,
              selected: _dx!,
              onChanged: (v) => setState(() => _dx = v),
            ),
            const SizedBox(height: 8),
            const InfoBox(
              'Seçtiğin her tanı için başlangıçta ve düzenli aralıklarla o hastalığın kontrol ve yaşam kalitesi '
              'ölçekleri istenir (ör. astım için GINA/ACT, atopik dermatit için POEM/DLQI). Günlükte de ilgili '
              'sorular açılır (kurtarıcı ilaç, kaşıntı, uyku).',
            ),
            const SectionLabel('Kilo ve boy'),
            Row(children: [
              Expanded(child: AppTextField(label: 'Kilo (kg)', controller: _w, keyboardType: const TextInputType.numberWithOptions(decimal: true))),
              const SizedBox(width: 10),
              Expanded(child: AppTextField(label: 'Boy (cm)', controller: _h, keyboardType: TextInputType.number)),
            ]),
            if (p?.measuredOn != null)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Son güncelleme: ${trDate(p!.measuredOn!)}${p.bmi != null ? ' · VKİ ${p.bmi}' : ''}',
                    style: AppTextStyles.caption),
              ),
            const SectionLabel('Solunum ölçümleri'),
            AppCard(
              onTap: () => context.push('/measurements'),
              child: Row(children: [
                const Icon(Icons.monitor_heart_outlined, color: AppColors.brand),
                const SizedBox(width: 10),
                Expanded(child: Text('FEV1, PEF, FeNO ve diğer ölçümler', style: AppTextStyles.bodyBold)),
                const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
              ]),
            ),
          ],
        );
      },
    );
  }
}

/// FEV1, PEF, FeNO… ölçümleri (hasta girer; hekim panelden de girebilir).
class MeasurementsScreen extends ConsumerWidget {
  const MeasurementsScreen({super.key});

  Future<void> _add(BuildContext context, WidgetRef ref, ReferenceData rd) async {
    String kind = 'pef';
    final v = TextEditingController();
    DateTime when = DateTime.now();
    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (c) => StatefulBuilder(
        builder: (c, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, MediaQuery.of(c).viewInsets.bottom + 16),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text('Ölçüm ekle', style: AppTextStyles.subtitle),
            const SizedBox(height: 10),
            ChoiceRow<String>(
              options: {for (final k in rd.measurementKinds) k.code: k.label},
              value: kind,
              onChanged: (x) => set(() => kind = x),
            ),
            const SizedBox(height: 10),
            AppTextField(
              label: 'Değer (${rd.measurementKinds.where((k) => k.code == kind).firstOrNull?.organ ?? ''})',
              controller: v,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
            ),
            const SizedBox(height: 10),
            DateField(label: 'Tarih', value: when, onPick: (d) => set(() => when = d)),
            const SizedBox(height: 14),
            AppButton(label: 'Kaydet', full: true, onPressed: () => Navigator.pop(c, true)),
          ]),
        ),
      ),
    );
    final val = double.tryParse(v.text.replaceAll(',', '.'));
    if (ok != true || val == null) return;
    try {
      await AitRepo.addMeasurement({'kind': kind, 'value': val, 'measured_on': isoDate(when)});
      ref.invalidate(measurementsProvider);
    } catch (e) {
      if (context.mounted) showSnack(context, apiErrorMessage(e, fallback: 'Kaydedilemedi.'), error: true);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(measurementsProvider);
    final rd = ref.watch(referenceProvider).valueOrNull;
    String label(String k) => rd?.measurementKinds.where((x) => x.code == k).firstOrNull?.label ?? k;
    String unit(String k) => rd?.measurementKinds.where((x) => x.code == k).firstOrNull?.organ ?? '';
    return AitPage(
      title: 'Ölçümler',
      subtitle: 'Solunum fonksiyonu ve biyobelirteçler',
      refs: ScreenRefs.clinical,
      bottom: AppButton(label: 'Ölçüm ekle', full: true, onPressed: rd == null ? null : () => _add(context, ref, rd)),
      children: [
        const InfoBox('Kliniğinde yapılan solunum testi (FEV1), FeNO ya da evde ölçtüğün zirve akım (PEF) değerlerini '
            'buraya ekle. Hekimin de panelden ekleyebilir; hepsi raporundaki birleşik grafikte görünür.'),
        const SizedBox(height: 10),
        list.when(
          loading: () => const LoadingBox(),
          error: (e, _) => ErrorBox(e),
          data: (ms) => ms.isEmpty
              ? Text('Henüz ölçüm yok.', style: AppTextStyles.small)
              : Column(children: [
                  for (final m in ms)
                    Dismissible(
                      key: ValueKey(m.id),
                      direction: m.source == 'patient' ? DismissDirection.endToStart : DismissDirection.none,
                      onDismissed: (_) async {
                        await AitRepo.deleteMeasurement(m.id);
                        ref.invalidate(measurementsProvider);
                      },
                      background: Container(color: AppColors.redSoft),
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text('${label(m.kind)}: ${m.value.toStringAsFixed(m.value % 1 == 0 ? 0 : 2)} ${unit(m.kind)}',
                            style: AppTextStyles.bodyBold),
                        subtitle: Text('${trDate(m.date)} · ${m.source == 'clinic' ? 'hekim girdi' : 'sen girdin'}',
                            style: AppTextStyles.caption),
                      ),
                    ),
                ]),
        ),
      ],
    );
  }
}
