import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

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

const _organLabels = {
  'skin': 'Cilt',
  'upper_resp': 'Burun / boğaz',
  'lower_resp': 'Göğüs / nefes',
  'gi': 'Mide / bağırsak',
  'cardiovascular': 'Dolaşım',
  'neuro': 'Bilinç',
  'other': 'Diğer',
};

const _giLocal = {'gi_upset_local', 'nausea_local', 'abdominal_pain_local'};
const _shortLocal = {
  'injection_swelling': 'Kolda şişlik (ödem)',
  'injection_redness': 'Kızarıklık (eritem)',
  'injection_itch': 'Kaşıntı',
  'injection_pain': 'Ağrı / hassasiyet',
};

/// Yan etki bildirimi. Sistemik belirti işaretlenirse ekranın üstünde acil
/// uyarı belirir; kayıttan sonra sunucunun WAO derecesine göre yönlendirme
/// ekranı açılır.
class ReactionScreen extends ConsumerStatefulWidget {
  const ReactionScreen({super.key, this.courseId});
  final String? courseId;

  @override
  ConsumerState<ReactionScreen> createState() => _ReactionScreenState();
}

class _ReactionScreenState extends ConsumerState<ReactionScreen> {
  String? _courseId;
  DateTime _when = DateTime.now();
  int? _onset;
  final Set<String> _symptoms = {};
  final Set<String> _treatments = {};
  bool _troublesome = false;
  bool _discontinued = false;
  final _size = TextEditingController();
  String? _sizeClass;
  double? _durationH;
  final List<XFile> _photos = [];
  final _duration = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _courseId = widget.courseId;
  }

  Future<void> _pick(ImageSource src) async {
    try {
      final f = await ImagePicker().pickImage(source: src, maxWidth: 2000, imageQuality: 82);
      if (f != null) setState(() => _photos.add(f));
    } catch (e) {
      if (mounted) showSnack(context, 'Fotoğraf alınamadı.', error: true);
    }
  }

  @override
  void dispose() {
    for (final c in [_size, _duration, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_symptoms.isEmpty && (_sizeClass == null || _sizeClass == 'none')) {
      showSnack(context, 'En az bir belirti ya da lokal reaksiyon boyutu seçin.', error: true);
      return;
    }
    final courses = ref.read(activeCoursesProvider).valueOrNull ?? const <AitCourse>[];
    if (_courseId == null && courses.length > 1) {
      final injSel = _symptoms.any((s) => s.startsWith('injection_')) || (_sizeClass != null && _sizeClass != 'none');
      final oralSel = _symptoms.any((s) => !s.startsWith('injection_') && !_systemicCodes.contains(s));
      final scit = courses.where((c) => c.isScit).toList();
      final slit = courses.where((c) => !c.isScit).toList();
      if (injSel && !oralSel && scit.length == 1) {
        _courseId = scit.first.id;
      } else if (oralSel && !injSel && slit.length == 1) {
        _courseId = slit.first.id;
      } else {
        showSnack(context, 'Lütfen belirtinin hangi tedaviden sonra olduğunu seçin.', error: true);
        return;
      }
    }
    setState(() => _saving = true);
    try {
      final r = await AitRepo.reportReaction({
        'course_id': _courseId,
        'occurred_at': _when.toUtc().toIso8601String(),
        'onset_minutes': _onset,
        'symptoms': _symptoms.toList(),
        'local_size_mm': int.tryParse(_size.text.trim()) != null ? int.parse(_size.text.trim()) * 10 : null,
        'local_size_class': _sizeClass,
        'duration_hours': _durationH ?? double.tryParse(_duration.text.replaceAll(',', '.')),
        'troublesome': _troublesome,
        'treatments': _treatments.isEmpty ? ['none'] : _treatments.toList(),
        'led_to_discontinuation': _discontinued,
        'notes': _notes.text.trim().isEmpty ? null : _notes.text.trim(),
      });
      var failed = 0;
      for (final f in _photos) {
        try {
          final name = f.name.isNotEmpty ? f.name : 'foto.jpg';
          final ext = name.split('.').last.toLowerCase();
          final mime = {'png': 'image/png', 'webp': 'image/webp', 'heic': 'image/heic'}[ext] ?? 'image/jpeg';
          await AitRepo.uploadReactionPhoto(r.id, await f.readAsBytes(), name, mime);
        } catch (_) {
          failed++;
        }
      }
      ref.invalidate(reactionsProvider);
      ref.invalidate(coursesProvider);
      if (!mounted) return;
      if (failed > 0) showSnack(context, '$failed fotoğraf yüklenemedi.', error: true);
      context.pushReplacement('/reaction/result', extra: r);
    } catch (e) {
      if (mounted) showSnack(context, apiErrorMessage(e, fallback: 'Kaydedilemedi.'), error: true);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Set<String> get _systemicCodes =>
      (ref.read(referenceProvider).valueOrNull?.systemic ?? const []).map((s) => s.code).toSet();

  @override
  Widget build(BuildContext context) {
    final courses = ref.watch(activeCoursesProvider).valueOrNull ?? const <AitCourse>[];
    final refData = ref.watch(referenceProvider);
    if (_courseId == null && courses.length == 1) _courseId = courses.first.id;
    final course = courses.where((c) => c.id == _courseId).firstOrNull;
    // Tedavi seçilmediyse (ya da hiç tedavi yoksa) iki yerel grup da gösterilir
    final showScit = course == null || course.isScit;
    final showSlit = course == null || !course.isScit;
    final systemicSelected = refData.valueOrNull?.systemic.any((s) => _symptoms.contains(s.code)) ?? false;

    return AitPage(
      title: 'Yan etki bildir',
      subtitle: 'Doz sonrası ya da tedavi sırasında olan belirtiler',
      refs: ScreenRefs.reaction,
      bottom: AppButton(label: _saving ? 'Kaydediliyor…' : 'Bildir', full: true, onPressed: _saving ? null : _save),
      children: [
        if (systemicSelected) const _EmergencyBanner(),
        if (courses.length > 1) ...[
          const SectionLabel('Hangi tedavi?', top: 0),
          ChoiceRow<String>(
            options: {for (final c in courses) c.id: c.title},
            value: _courseId,
            onChanged: (v) => setState(() => _courseId = v),
          ),
        ],
        const SectionLabel('Ne zaman başladı?'),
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
            const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
          ]),
        ),
        const SizedBox(height: 10),
        Text('Dozdan ne kadar sonra?', style: AppTextStyles.bodyBold),
        const SizedBox(height: 6),
        ChoiceRow<int>(
          options: const {5: '<10 dk', 20: '10–30 dk', 45: '30–60 dk', 120: '1–4 saat', 480: '4 saatten sonra'},
          value: _onset,
          onChanged: (v) => setState(() => _onset = v),
        ),
        refData.when(
          loading: () => const LoadingBox(),
          error: (e, _) => ErrorBox(e, onRetry: () => ref.invalidate(referenceProvider)),
          data: (r) {
            final inj = r.local.where((s) => s.code.startsWith('injection_'));
            final oral = r.local.where((s) => !s.code.startsWith('injection_') && !_giLocal.contains(s.code));
            final gi = r.local.where((s) => _giLocal.contains(s.code));
            final byOrgan = <String, List<CodeLabel>>{};
            for (final s in r.systemic) {
              byOrgan.putIfAbsent(s.organ ?? 'other', () => []).add(s);
            }
            return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (showScit) ...[
                const SectionLabel('Lokal reaksiyon — kolda / enjeksiyon yerinde'),
                Text('Boyut (en geniş çap)', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                ChoiceRow<String>(
                  options: {for (final x in r.localSizes) x.code: x.label},
                  value: _sizeClass,
                  onChanged: (v) => setState(() => _sizeClass = v),
                ),
                const SizedBox(height: 10),
                Text('Belirtiler', style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
                const SizedBox(height: 6),
                MultiChoice(
                  options: {for (final s in inj) s.code: _shortLocal[s.code] ?? s.label},
                  selected: _symptoms,
                  onChanged: (s) => setState(() => _symptoms
                    ..clear()
                    ..addAll(s)),
                ),
              ],
              if (showSlit) ...[
                const SectionLabel('Lokal oral reaksiyon — ağız içi / dil altı (SLIT)'),
                MultiChoice(
                  options: {for (final s in oral) s.code: s.label},
                  selected: _symptoms,
                  onChanged: (s) => setState(() => _symptoms
                    ..clear()
                    ..addAll(s)),
                ),
                const SectionLabel('Gastrointestinal (yalnızca mide-bağırsak, başka belirti yoksa)'),
                MultiChoice(
                  options: {for (final s in gi) s.code: s.label},
                  selected: _symptoms,
                  onChanged: (s) => setState(() => _symptoms
                    ..clear()
                    ..addAll(s)),
                ),
              ],
              const SectionLabel('Vücudun başka yerlerinde'),
              for (final e in byOrgan.entries) ...[
                Padding(
                  padding: const EdgeInsets.only(top: 6, bottom: 4),
                  child: Text(_organLabels[e.key] ?? e.key, style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700)),
                ),
                MultiChoice(
                  options: {for (final s in e.value) s.code: s.label},
                  selected: _symptoms,
                  accent: AppColors.red,
                  accentSoft: AppColors.redSoft,
                  onChanged: (s) => setState(() => _symptoms
                    ..clear()
                    ..addAll(s)),
                ),
              ],
            ]);
          },
        ),
        if (showScit && _sizeClass != null && _sizeClass != 'none') ...[
          const SizedBox(height: 10),
          AppTextField(label: 'Ölçebildiysen çap (cm, isteğe bağlı)', controller: _size, keyboardType: TextInputType.number),
        ],
        const SectionLabel('Ne kadar sürdü?'),
        ChoiceRow<double>(
          options: {0.5: '< 1 saat', 3: '1–6 saat', 12: '6–24 saat', 36: '24–48 saat', 72: '> 48 saat'},
          value: _durationH,
          onChanged: (v) => setState(() => _durationH = v),
        ),
        const SectionLabel('Fotoğraf (isteğe bağlı)'),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final (i, f) in _photos.indexed)
            InputChip(
              avatar: const Icon(Icons.photo_outlined, size: 18),
              label: Text('Fotoğraf ${i + 1}'),
              onDeleted: () => setState(() => _photos.remove(f)),
            ),
          if (_photos.length < 6) ...[
            ActionChip(
              avatar: const Icon(Icons.photo_camera_outlined, size: 18),
              label: const Text('Çek'),
              onPressed: () => _pick(ImageSource.camera),
            ),
            ActionChip(
              avatar: const Icon(Icons.photo_library_outlined, size: 18),
              label: const Text('Galeriden'),
              onPressed: () => _pick(ImageSource.gallery),
            ),
          ],
        ]),
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text('Şişlik/kızarıklığın yanına bir cetvel ya da madeni para koyarak çekersen hekimin boyutu daha iyi değerlendirir. '
              'Fotoğraflar yalnızca hekim raporunda görünür.', style: AppTextStyles.caption),
        ),
        const SectionLabel('Ne yapıldı?'),
        MultiChoice(
          options: const {
            'antihistamine': 'Antihistaminik',
            'steroid': 'Kortizon',
            'bronchodilator': 'Nefes açıcı',
            'adrenaline': 'Adrenalin',
            'emergency_visit': 'Acile gidildi',
            'hospitalized': 'Hastaneye yatış',
            'ice_local': 'Soğuk uygulama',
          },
          selected: _treatments,
          onChanged: (s) => setState(() => _treatments
            ..clear()
            ..addAll(s)),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _troublesome,
          onChanged: (v) => setState(() => _troublesome = v ?? false),
          title: Text('Beni rahatsız etti', style: AppTextStyles.body),
        ),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          value: _discontinued,
          onChanged: (v) => setState(() => _discontinued = v ?? false),
          title: Text('Bu yüzden tedaviyi bıraktım / ara verdim', style: AppTextStyles.body),
        ),
        AppTextField(label: 'Not', controller: _notes, maxLines: 3),
      ],
    );
  }
}

class _EmergencyBanner extends StatelessWidget {
  const _EmergencyBanner();
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(color: AppColors.redSoft, borderRadius: BorderRadius.circular(16), border: Border.all(color: AppColors.red)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.emergency_rounded, color: AppColors.red),
            const SizedBox(width: 8),
            Expanded(child: Text('Belirtiler şu an devam ediyorsa', style: AppTextStyles.bodyBold.copyWith(color: AppColors.danger))),
          ]),
          const SizedBox(height: 6),
          Text(
            'Nefes darlığı, hırıltı, boğazda sıkışma, ses kısıklığı, baş dönmesi ya da bayılma hissi varsa '
            'adrenalin otoenjektörünü hemen uygula ve 112\'yi ara. Kayıt işlemini sonra tamamlayabilirsin.',
            style: AppTextStyles.small.copyWith(color: AppColors.ink),
          ),
          const SizedBox(height: 8),
          AppButton(
            label: '112\'yi ara',
            variant: AppButtonVariant.danger,
            icon: const Icon(Icons.call, color: Colors.white, size: 18),
            onPressed: () => launchUrl(Uri.parse('tel:112')),
          ),
        ]),
      );
}

/// Kayıt sonrası: önerilen derece + yönlendirme.
class ReactionResultScreen extends StatelessWidget {
  const ReactionResultScreen({super.key, required this.reaction});
  final AitReaction reaction;

  @override
  Widget build(BuildContext context) {
    final r = reaction;
    final (color, soft, icon, title, body) = switch (r.urgency) {
      'emergency' => (
          AppColors.red,
          AppColors.redSoft,
          Icons.emergency_rounded,
          'Acil tıbbi yardım gerekebilir',
          'Bildirdiğin belirtiler anafilaksi ile uyumlu olabilir. Belirtiler sürüyorsa adrenalin otoenjektörünü '
              'uygula ve 112\'yi ara. Belirtiler geçmiş olsa da bir sonraki dozdan önce mutlaka hekimine bildir.'
        ),
      'action_plan' => (
          const Color(0xFFD98E04),
          AppColors.yellowSoft,
          Icons.warning_amber_rounded,
          'Hekimine bugün bildir',
          'Vücudun başka bir bölgesini etkileyen (sistemik) bir reaksiyon kaydettin. Hekiminin verdiği acil eylem '
              'planını uygula; belirtiler artarsa 112\'yi ara. Bir sonraki dozdan önce hekiminle görüş.'
        ),
      _ => (
          AppColors.green,
          AppColors.greenSoft,
          Icons.check_circle_rounded,
          'Kaydedildi',
          'Lokal reaksiyonlar immünoterapide sık görülür ve çoğunlukla zamanla azalır. Bir sonraki kontrolde '
              'hekimine söyle; rapora otomatik eklenir.'
        ),
    };
    return AitPage(
      title: 'Yan etki kaydı',
      showBack: false,
      refs: ScreenRefs.reaction,
      bottom: AppButton(label: 'Tamam', full: true, onPressed: () => context.go('/home/dashboard')),
      children: [
        Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(color: soft, borderRadius: BorderRadius.circular(20)),
          child: Column(children: [
            Icon(icon, color: color, size: 48),
            const SizedBox(height: 8),
            Text(title, textAlign: TextAlign.center, style: AppTextStyles.title.copyWith(color: color)),
            const SizedBox(height: 8),
            Text(body, textAlign: TextAlign.center, style: AppTextStyles.body),
          ]),
        ),
        const SizedBox(height: 12),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(r.categoryLabel, style: AppTextStyles.subtitle),
            if (r.gradeLabel.isNotEmpty) Text('Önerilen sınıflama: ${r.gradeLabel}', style: AppTextStyles.small),
            const SizedBox(height: 4),
            Text('Bu sınıflama işaretlediğin belirtilerden hesaplanır; kesin değerlendirmeyi hekimin yapar.',
                style: AppTextStyles.caption),
          ]),
        ),
        if (r.urgency != 'report') ...[
          const SizedBox(height: 12),
          AppButton(
            label: '112\'yi ara',
            variant: AppButtonVariant.danger,
            full: true,
            icon: const Icon(Icons.call, color: Colors.white, size: 18),
            onPressed: () => launchUrl(Uri.parse('tel:112')),
          ),
        ],
      ],
    );
  }
}
