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

/// Günlük semptom–ilaç kaydı (EAACI CSMS + MASK-air VAS).
/// Aynı gün için tekrar açılırsa mevcut kayıt düzenlenir.
class DiaryScreen extends ConsumerStatefulWidget {
  const DiaryScreen({super.key, this.date});
  final DateTime? date;

  @override
  ConsumerState<DiaryScreen> createState() => _DiaryScreenState();
}

class _DiaryScreenState extends ConsumerState<DiaryScreen> {
  late DateTime _date = widget.date ?? DateTime.now();
  final Map<String, int?> _sym = {};
  final Set<String> _meds = {};
  int? _vasGlobal, _vasNose, _vasEyes, _vasAsthma, _vasWork;
  int? _asthma;
  int? _puffs, _itch, _sleep;
  bool _dxInit = false;
  bool? _night;
  bool _showAsthma = false;
  final _notes = TextEditingController();
  bool _saving = false;
  bool _loaded = false;
  bool _loading = false;

  @override
  void dispose() {
    _notes.dispose();
    super.dispose();
  }

  void _fill(DiaryEntry? e) {
    _sym.clear();
    _meds.clear();
    _vasGlobal = _vasNose = _vasEyes = _vasAsthma = _vasWork = null;
    _asthma = null;
    _puffs = _itch = _sleep = null;
    _night = null;
    _notes.text = '';
    if (e == null) return;
    for (final k in const ['nasal_obstruction', 'rhinorrhea', 'sneezing', 'nasal_itching', 'ocular_itching', 'ocular_watering']) {
      _sym[k] = e.sym(k);
    }
    _meds.addAll(e.meds);
    _vasGlobal = e.vasGlobal;
    _vasNose = e.vasNose;
    _vasEyes = e.vasEyes;
    _vasAsthma = e.vasAsthma;
    _vasWork = e.vasWork;
    _asthma = e.asthmaSymptoms;
    _puffs = e.relieverPuffs;
    _itch = e.itchNrs;
    _sleep = e.sleepLossNrs;
    _night = e.nightAwakening;
    _showAsthma = e.asthmaSymptoms != null || e.vasAsthma != null;
    _notes.text = e.notes ?? '';
  }

  Future<void> _load() async {
    final list = await ref.read(diaryProvider(60).future);
    final e = list.where((x) => isoDate(x.date) == isoDate(_date)).firstOrNull;
    if (mounted) setState(() {
      _fill(e);
      _loaded = true;
    });
  }

  double? get _dss {
    final v = _sym.values.toList();
    if (v.length < 6 || v.any((x) => x == null)) return null;
    return v.fold<int>(0, (a, b) => a + b!) / 6;
  }

  int get _dms {
    const lvl = {'oral_ah': 1, 'nasal_ah': 1, 'eye_ah': 1, 'eye_cromone': 1, 'incs': 2, 'incs_ah_combo': 2, 'ocs': 3};
    return _meds.map((m) => lvl[m] ?? 0).fold(0, (a, b) => a > b ? a : b);
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await AitRepo.saveDiary({
        'entry_date': isoDate(_date),
        ..._sym,
        'meds_used': _meds.toList(),
        'vas_global': _vasGlobal,
        'vas_nose': _vasNose,
        'vas_eyes': _vasEyes,
        'vas_work': _vasWork,
        if (_showAsthma) 'asthma_symptoms': _asthma,
        if (_showAsthma) 'vas_asthma': _vasAsthma,
        if (_showAsthma) 'night_awakening': _night,
        if (_showAsthma) 'reliever_puffs': _puffs,
        if (_itch != null) 'itch_nrs': _itch,
        if (_sleep != null) 'sleep_loss_nrs': _sleep,
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      });
      ref.invalidate(diaryProvider);
      ref.invalidate(diarySummaryProvider);
      ref.invalidate(todayDiaryProvider);
      if (!mounted) return;
      showSnack(context, 'Günlük kaydedildi.');
      context.pop(true);
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e, fallback: 'Kaydedilemedi.'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded && !_loading) {
      _loading = true;
      _load().whenComplete(() => _loading = false);
    }
    final refData = ref.watch(referenceProvider);
    final dss = _dss;
    return AitPage(
      title: 'Günlük',
      subtitle: 'Bugün burun ve gözlerin nasıldı?',
      refs: ScreenRefs.diary,
      bottom: AppButton(label: _saving ? 'Kaydediliyor…' : 'Kaydet', full: true, onPressed: _saving ? null : _save),
      children: [
        AppCard(
          padding: 14,
          onTap: () async {
            final d = await pickDate(context, _date, first: DateTime.now().subtract(const Duration(days: 60)), last: DateTime.now());
            if (d != null) {
              setState(() {
                _date = d;
                _loaded = false;
              });
            }
          },
          child: Row(children: [
            const Icon(Icons.calendar_today_rounded, color: AppColors.brand, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(trDate(_date), style: AppTextStyles.bodyBold)),
            Text('Değiştir', style: AppTextStyles.small.copyWith(color: AppColors.brand)),
          ]),
        ),
        refData.when(
          loading: () => const LoadingBox(),
          error: (e, _) => ErrorBox(e, onRetry: () => ref.invalidate(referenceProvider)),
          data: (r) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SectionLabel('Belirtiler (bugün en kötü halini düşün)'),
            for (final s in r.diarySymptoms)
              Severity03(label: s.label, value: _sym[s.code], onChanged: (v) => setState(() => _sym[s.code] = v)),
            const SectionLabel('Bugün kullandığın ilaçlar'),
            MultiChoice(
              options: {
                for (final m in r.meds.where((m) => _showAsthma || !const ['saba', 'ics', 'ics_laba', 'ltra'].contains(m.code))) m.code: m.label
              },
              selected: _meds,
              onChanged: (s) => setState(() => _meds
                ..clear()
                ..addAll(s)),
            ),
            if (_meds.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Hiçbirini kullanmadıysan boş bırak.', style: AppTextStyles.caption),
              ),
          ]),
        ),
        const SectionLabel('Genel değerlendirme (0–100)'),
        VasSlider(label: 'Alerji belirtileri bugün seni ne kadar rahatsız etti?', value: _vasGlobal, onChanged: (v) => setState(() => _vasGlobal = v)),
        VasSlider(label: 'Burun', value: _vasNose, onChanged: (v) => setState(() => _vasNose = v)),
        VasSlider(label: 'Gözler', value: _vasEyes, onChanged: (v) => setState(() => _vasEyes = v)),
        VasSlider(label: 'Okul / iş verimin ne kadar etkilendi?', value: _vasWork, onChanged: (v) => setState(() => _vasWork = v), left: 'Hiç', right: 'Tamamen'),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text('Astımım da var', style: AppTextStyles.bodyBold),
          subtitle: Text('Astım belirtilerini de kaydet', style: AppTextStyles.caption),
          value: _showAsthma,
          onChanged: (v) => setState(() => _showAsthma = v),
        ),
        if (_showAsthma) ...[
          Severity03(label: 'Öksürük, hışıltı, nefes darlığı', value: _asthma, onChanged: (v) => setState(() => _asthma = v)),
          VasSlider(label: 'Astım', value: _vasAsthma, onChanged: (v) => setState(() => _vasAsthma = v)),
          Text('Gece astım nedeniyle uyandın mı?', style: AppTextStyles.bodyBold),
          const SizedBox(height: 6),
          ChoiceRow<bool>(options: const {false: 'Hayır', true: 'Evet'}, value: _night, onChanged: (v) => setState(() => _night = v)),
          const SizedBox(height: 12),
          Text('Bugün kurtarıcı (hızlı etkili) ilacı kaç puf / inhalasyon kullandın?', style: AppTextStyles.bodyBold),
          const SizedBox(height: 6),
          ChoiceRow<int>(
            options: const {0: '0', 1: '1', 2: '2', 3: '3', 4: '4', 6: '5–6', 8: '7–8', 10: '>8'},
            value: _puffs,
            onChanged: (v) => setState(() => _puffs = v),
          ),
        ],
        Consumer(builder: (context, ref, _) {
          final cp = ref.watch(clinicalProvider).valueOrNull;
          if (cp != null && !_dxInit) {
            _dxInit = true;
            if (cp.has('asthma') && !_showAsthma) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) setState(() => _showAsthma = true);
              });
            }
          }
          if (cp == null || !cp.has('atopic_dermatitis')) return const SizedBox.shrink();
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const SectionLabel('Egzama (atopik dermatit)'),
            Text('Son 24 saatte en şiddetli kaşıntı (0 = yok, 10 = dayanılmaz)', style: AppTextStyles.bodyBold),
            Slider(value: (_itch ?? 0).toDouble(), min: 0, max: 10, divisions: 10, label: '${_itch ?? '-'}',
                onChanged: (v) => setState(() => _itch = v.round())),
            Text('Kaşıntı yüzünden uyku kaybı (0 = hiç, 10 = hiç uyuyamadım)', style: AppTextStyles.bodyBold),
            Slider(value: (_sleep ?? 0).toDouble(), min: 0, max: 10, divisions: 10, label: '${_sleep ?? '-'}',
                onChanged: (v) => setState(() => _sleep = v.round())),
          ]);
        }),
        const SizedBox(height: 12),
        AppTextField(label: 'Not (tetikleyici, olay…)', controller: _notes, maxLines: 2),
        const SizedBox(height: 12),
        AppCard(
          background: AppColors.brandTint,
          child: Row(children: [
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Bugünkü skor', style: AppTextStyles.small),
                Text(
                  dss == null ? 'Tüm belirtileri işaretle' : 'CSMS ${(dss + _dms).toStringAsFixed(2)} / 6',
                  style: AppTextStyles.subtitle.copyWith(color: AppColors.brand),
                ),
                if (dss != null)
                  Text('Belirti ${dss.toStringAsFixed(2)} + ilaç $_dms', style: AppTextStyles.caption),
              ]),
            ),
            const Tooltip(
              message: 'EAACI birleşik semptom–ilaç skoru: 0 en iyi, 6 en kötü.',
              child: Icon(Icons.help_outline_rounded, color: AppColors.ink3),
            ),
          ]),
        ),
      ],
    );
  }
}
