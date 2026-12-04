import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/references.dart';
import '../../../domain/models/ait.dart';
import '../../../domain/providers/ait_provider.dart';
import '../../widgets/ait/ait_widgets.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_text_field.dart';

/// Doz kaydı. SLIT'te doz öncesi güvenlik soruları sorulur; "evet" yanıtı
/// varsa hasta hekimine danışmadan dozu almaması konusunda uyarılır (dozu
/// alma/atlama kararı uygulamada verilmez). SCIT/VIT'te uygulama yeri ve
/// gözlem süresi kaydedilir.
class DoseScreen extends ConsumerStatefulWidget {
  const DoseScreen({super.key, this.courseId});
  final String? courseId;

  @override
  ConsumerState<DoseScreen> createState() => _DoseScreenState();
}

class _DoseScreenState extends ConsumerState<DoseScreen> {
  String? _courseId;
  DateTime _when = DateTime.now();
  String _status = 'taken';
  String? _site;
  String? _skipReason;
  bool _siteInit = false;
  String _place = 'clinic';
  int? _obs = 30;
  final _amount = TextEditingController();
  final _unit = TextEditingController();
  final _vial = TextEditingController();
  final _notes = TextEditingController();
  final Map<String, bool> _pre = {};
  bool _saving = false;

  static const _precheck = {
    'oral_lesion': 'Ağız içinde yara, aft, diş çekimi ya da kanama var mı?',
    'fever_infection': 'Ateşin ya da akut bir enfeksiyonun var mı?',
    'asthma_flare': 'Astım belirtilerin şu an kötüleşti mi?',
    'gi_illness': 'Kusma ya da ishal var mı?',
    'prev_reaction': 'Önceki dozdan sonra sana yeni/ağır bir reaksiyon oldu mu?',
  };

  @override
  void initState() {
    super.initState();
    _courseId = widget.courseId;
  }

  @override
  void dispose() {
    for (final c in [_amount, _unit, _vial, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save(AitCourse c) async {
    setState(() => _saving = true);
    String? t(TextEditingController x) => x.text.trim().isEmpty ? null : x.text.trim();
    try {
      await AitRepo.logDose({
        'course_id': c.id,
        'status': _status,
        if (_status == 'taken') 'taken_at': _when.toUtc().toIso8601String(),
        if (_status != 'taken') 'scheduled_at': _when.toUtc().toIso8601String(),
        'dose_amount': t(_amount),
        'dose_unit': t(_unit),
        'vial': t(_vial),
        'site': c.isScit ? _site : 'sublingual',
        if (c.isScit) 'administered_at_place': _place,
        if (c.isScit) 'observation_minutes': _obs,
        if (!c.isScit && _pre.isNotEmpty) 'precheck': _pre,
        if (_status == 'missed' || _status == 'postponed') 'skip_reason': _skipReason,
        'notes': t(_notes),
      });
      if (!c.isScit && _status == 'taken' && _isToday(_when)) {
        await NotificationService.markSlitDoneToday();
      }
      ref.invalidate(dosesProvider(c.id));
      ref.invalidate(dosesProvider(null));
      ref.invalidate(coursesProvider);
      if (!mounted) return;
      showSnack(context, 'Doz kaydedildi.');
      context.pop(true);
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e, fallback: 'Kaydedilemedi.'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  bool _isToday(DateTime d) {
    final n = DateTime.now();
    return d.year == n.year && d.month == n.month && d.day == n.day;
  }

  @override
  Widget build(BuildContext context) {
    final courses = ref.watch(activeCoursesProvider);
    return courses.when(
      loading: () => const Scaffold(body: LoadingBox()),
      error: (e, _) => Scaffold(body: ErrorBox(e)),
      data: (list) {
        if (list.isEmpty) {
          return AitPage(title: 'Doz kaydı', refs: ScreenRefs.dose, children: [
            const InfoBox('Önce bir tedavi ekleyin.'),
            const SizedBox(height: 12),
            AppButton(label: 'Tedavi ekle', onPressed: () => context.push('/courses/new')),
          ]);
        }
        _courseId ??= list.length == 1 ? list.first.id : null;
        final c = list.where((x) => x.id == _courseId).firstOrNull;
        if (c != null && c.isScit && !_siteInit) {
          _siteInit = true;
          _site ??= c.suggestedSite;
        }
        final anyYes = _pre.values.any((v) => v);
        return AitPage(
          title: c?.isScit == true ? 'Enjeksiyon kaydı' : 'Doz kaydı',
          refs: ScreenRefs.dose,
          bottom: c == null
              ? null
              : AppButton(
                  label: _saving ? 'Kaydediliyor…' : 'Kaydet',
                  full: true,
                  onPressed: _saving ? null : () => _save(c),
                ),
          children: [
            if (list.length > 1) ...[
              const SectionLabel('Tedavi', top: 0),
              ChoiceRow<String>(
                options: {for (final x in list) x.id: x.title},
                value: _courseId,
                onChanged: (v) => setState(() => _courseId = v),
              ),
            ],
            if (c != null) ...[
              const SectionLabel('Durum'),
              ChoiceRow<String>(
                options: c.isScit
                    ? const {'taken': 'Yapıldı', 'planned': 'Randevu (planlı)', 'missed': 'Kaçırıldı', 'postponed': 'Ertelendi'}
                    : const {'taken': 'Aldım', 'missed': 'Almadım / atladım'},
                value: _status,
                onChanged: (v) => setState(() => _status = v),
              ),
              if (_status == 'missed' || _status == 'postponed') ...[
                const SectionLabel('Neden?'),
                Consumer(builder: (context, ref, _) {
                  final rd = ref.watch(referenceProvider).valueOrNull;
                  if (rd == null) return const SizedBox.shrink();
                  return ChoiceRow<String>(
                    options: {for (final r in rd.skipReasons) r.code: r.label},
                    value: _skipReason,
                    onChanged: (v) => setState(() => _skipReason = v),
                  );
                }),
              ],
              const SectionLabel('Tarih ve saat'),
              AppCard(
                padding: 14,
                onTap: () async {
                  final d = _status == 'planned'
                      ? await pickDate(context, _when, first: DateTime.now())
                      : await pickDateTime(context, _when);
                  if (d != null) setState(() => _when = d);
                },
                child: Row(children: [
                  const Icon(Icons.event_rounded, color: AppColors.brand),
                  const SizedBox(width: 10),
                  Expanded(child: Text(trDateTime(_when), style: AppTextStyles.bodyBold)),
                  const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
                ]),
              ),
              if (!c.isScit && _status == 'taken') ...[
                const SectionLabel('Doz öncesi kontrol'),
                for (final e in _precheck.entries)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: AppCard(
                      padding: 12,
                      child: Row(children: [
                        Expanded(child: Text(e.value, style: AppTextStyles.small)),
                        const SizedBox(width: 8),
                        ChoiceRow<bool>(
                          options: const {false: 'Hayır', true: 'Evet'},
                          value: _pre[e.key],
                          onChanged: (v) => setState(() => _pre[e.key] = v),
                        ),
                      ]),
                    ),
                  ),
                if (anyYes)
                  const InfoBox(
                    'Bu durumlarda dil altı dozun ertelenmesi gerekebilir. Dozu almadan önce hekiminize ya da '
                    'ürünün kullanma talimatına danışın.',
                    color: AppColors.yellowSoft,
                    icon: Icons.warning_amber_rounded,
                  ),
              ],
              const SectionLabel('Doz bilgisi (isteğe bağlı)'),
              Row(children: [
                Expanded(flex: 2, child: AppTextField(label: 'Miktar', controller: _amount, hint: c.isScit ? 'ör. 0,5' : 'ör. 4')),
                const SizedBox(width: 8),
                Expanded(child: AppTextField(label: 'Birim', controller: _unit, hint: c.isScit ? 'mL / µg' : 'damla / tb')),
              ]),
              if (c.isScit) ...[
                const SizedBox(height: 10),
                AppTextField(label: 'Flakon / konsantrasyon', controller: _vial, hint: 'ör. Flakon 3'),
                const SectionLabel('Uygulama yeri'),
                if (c.lastSite != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text('Son enjeksiyon: ${siteLabels[c.lastSite]} — bu kez ${siteLabels[c.suggestedSite] ?? 'diğer kol'} önerilir.',
                        style: AppTextStyles.caption),
                  ),
                ChoiceRow<String>(
                  options: const {'left_arm': 'Sol kol', 'right_arm': 'Sağ kol'},
                  value: _site,
                  onChanged: (v) => setState(() => _site = v),
                ),
                const SizedBox(height: 10),
                ChoiceRow<String>(
                  options: const {'clinic': 'Klinikte', 'home': 'Başka sağlık kuruluşunda'},
                  value: _place,
                  onChanged: (v) => setState(() => _place = v),
                ),
                const SectionLabel('Enjeksiyon sonrası gözlem'),
                ChoiceRow<int>(
                  options: const {0: 'Beklemedim', 15: '15 dk', 30: '30 dk', 60: '60 dk'},
                  value: _obs,
                  onChanged: (v) => setState(() => _obs = v),
                ),
                if (_obs != null && _obs! < 30)
                  const InfoBox(
                    'Enjeksiyondan sonra en az 30 dakika sağlık kuruluşunda gözlem önerilir.',
                    color: AppColors.yellowSoft,
                    icon: Icons.timer_outlined,
                  ),
              ],
              const SizedBox(height: 10),
              AppTextField(label: 'Not', controller: _notes, maxLines: 2),
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: () => context.push('/reaction?course=${c.id}'),
                icon: const Icon(Icons.report_gmailerrorred_rounded, color: AppColors.red),
                label: const Text('Bu dozdan sonra reaksiyon oldu', style: TextStyle(color: AppColors.danger)),
              ),
            ],
          ],
        );
      },
    );
  }
}
