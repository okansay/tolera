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
import '../../widgets/common/app_text_field.dart';

/// Tedavi ekleme / düzenleme. Venom seçilirse yol SCIT'e sabitlenir ve
/// venoma özgü alanlar (triptaz, otoenjektör, tedavi öncesi reaksiyon) açılır.
class CourseFormScreen extends ConsumerStatefulWidget {
  const CourseFormScreen({super.key, this.existing});
  final AitCourse? existing;

  @override
  ConsumerState<CourseFormScreen> createState() => _CourseFormScreenState();
}

class _CourseFormScreenState extends ConsumerState<CourseFormScreen> {
  String _group = 'aero';
  final Set<String> _allergens = {};
  String _route = 'slit_drops';
  String? _protocol;
  String _phase = 'buildup';
  DateTime _start = DateTime.now();
  DateTime? _maintStart;
  DateTime? _plannedEnd;
  DateTime? _aiExpiry;
  bool? _hasAi;
  bool? _hasAsthma;
  int? _indexGrade;
  final _product = TextEditingController();
  final _manufacturer = TextEditingController();
  final _interval = TextEditingController();
  final _maintDose = TextEditingController();
  final _dailyTime = TextEditingController();
  final _prescriber = TextEditingController();
  final _clinic = TextEditingController();
  final _tryptase = TextEditingController();
  final _notes = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final c = widget.existing;
    if (c != null) {
      _group = c.allergenGroup;
      _allergens.addAll(c.allergens);
      _route = c.route;
      _protocol = c.protocol;
      _phase = c.phase;
      _start = c.startDate;
      _maintStart = DateTime.tryParse(c.j['maintenance_start_date'] as String? ?? '');
      _plannedEnd = c.plannedEndDate;
      _aiExpiry = c.autoinjectorExpiry;
      _hasAi = c.hasAutoinjector;
      _hasAsthma = c.j['has_asthma'] as bool?;
      _indexGrade = c.indexReactionGrade;
      _product.text = c.productName ?? '';
      _manufacturer.text = c.j['manufacturer'] as String? ?? '';
      _interval.text = c.maintenanceIntervalDays?.toString() ?? '';
      _maintDose.text = c.maintenanceDose ?? '';
      _dailyTime.text = c.dailyTime ?? '';
      _prescriber.text = c.prescriberName ?? '';
      _clinic.text = c.clinic ?? '';
      _tryptase.text = c.baselineTryptase?.toString() ?? '';
      _notes.text = c.notes ?? '';
    }
  }

  @override
  void dispose() {
    for (final c in [_product, _manufacturer, _interval, _maintDose, _dailyTime, _prescriber, _clinic, _tryptase, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _isVenom => _group == 'venom';

  Future<void> _save() async {
    if (_allergens.isEmpty) {
      showSnack(context, 'En az bir alerjen seçin.', error: true);
      return;
    }
    setState(() => _saving = true);
    String? t(TextEditingController c) => c.text.trim().isEmpty ? null : c.text.trim();
    final body = <String, dynamic>{
      if (widget.existing == null) 'allergen_group': _group,
      'allergens': _allergens.toList(),
      if (widget.existing == null) 'route': _isVenom ? 'scit' : _route,
      'product_name': t(_product),
      'manufacturer': t(_manufacturer),
      'protocol': _protocol,
      'phase': _phase,
      if (widget.existing == null) 'start_date': isoDate(_start),
      'maintenance_start_date': _maintStart == null ? null : isoDate(_maintStart!),
      if (_plannedEnd != null) 'planned_end_date': isoDate(_plannedEnd!),
      'maintenance_interval_days': int.tryParse(_interval.text.trim()),
      'maintenance_dose': t(_maintDose),
      'daily_time': RegExp(r'^\d{2}:\d{2}$').hasMatch(_dailyTime.text.trim()) ? _dailyTime.text.trim() : null,
      'prescriber_name': t(_prescriber),
      'clinic': t(_clinic),
      'notes': t(_notes),
      if (!_isVenom) 'has_asthma': _hasAsthma,
      if (_isVenom) ...{
        'baseline_tryptase': double.tryParse(_tryptase.text.replaceAll(',', '.')),
        'has_autoinjector': _hasAi,
        'autoinjector_expiry': _aiExpiry == null ? null : isoDate(_aiExpiry!),
        'index_reaction_grade': _indexGrade,
      },
    };
    try {
      await AitRepo.saveCourse(body, id: widget.existing?.id);
      ref.invalidate(coursesProvider);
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
    final editing = widget.existing != null;
    return AitPage(
      title: editing ? 'Tedaviyi düzenle' : 'Yeni tedavi',
      subtitle: 'Bilgileri hekiminizin reçetesinden doldurun',
      bottom: AppButton(label: _saving ? 'Kaydediliyor…' : 'Kaydet', full: true, onPressed: _saving ? null : _save),
      children: [
        if (!editing) ...[
          const SectionLabel('Tedavi türü', top: 0),
          ChoiceRow<String>(
            options: const {'aero': 'Solunum yolu alerjisi (polen, akar, hayvan…)', 'venom': 'Arı alerjisi (venom)'},
            value: _group,
            onChanged: (v) => setState(() {
              _group = v;
              _allergens.clear();
              if (v == 'venom') _route = 'scit';
            }),
          ),
        ],
        const SectionLabel('Alerjenler'),
        refData.when(
          loading: () => const LoadingBox(),
          error: (e, _) => ErrorBox(e, onRetry: () => ref.invalidate(referenceProvider)),
          data: (r) => MultiChoice(
            options: {for (final c in (_isVenom ? r.venom : r.aero)) c.code: c.label},
            selected: _allergens,
            onChanged: (s) => setState(() => _allergens
              ..clear()
              ..addAll(s)),
          ),
        ),
        if (!editing && !_isVenom) ...[
          const SectionLabel('Uygulama yolu'),
          ChoiceRow<String>(options: routeLabels, value: _route, onChanged: (v) => setState(() => _route = v)),
        ],
        const SectionLabel('Ürün'),
        AppTextField(label: 'Ürün adı', controller: _product, hint: 'Reçetedeki ticari ad'),
        const SizedBox(height: 10),
        AppTextField(label: 'Üretici (isteğe bağlı)', controller: _manufacturer),
        const SectionLabel('Protokol ve faz'),
        ChoiceRow<String>(
          options: Map.fromEntries(protocolLabels.entries.where((e) =>
              (_isVenom || _route == 'scit') ? !['coseasonal'].contains(e.key) : !['cluster', 'rush', 'ultra_rush'].contains(e.key))),
          value: _protocol,
          onChanged: (v) => setState(() => _protocol = v),
        ),
        const SizedBox(height: 10),
        ChoiceRow<String>(options: phaseLabels, value: _phase, onChanged: (v) => setState(() => _phase = v)),
        const SectionLabel('Tarihler'),
        _DateRow(label: 'Başlangıç', value: _start, enabled: !editing, onPick: (d) => setState(() => _start = d)),
        _DateRow(label: 'İdameye geçiş', value: _maintStart, onPick: (d) => setState(() => _maintStart = d)),
        _DateRow(
          label: 'Planlanan bitiş',
          value: _plannedEnd,
          hint: _isVenom ? 'Boş bırakılırsa 5 yıl' : 'Boş bırakılırsa 3 yıl',
          onPick: (d) => setState(() => _plannedEnd = d),
        ),
        const SectionLabel('Doz düzeni'),
        if (_isVenom || _route == 'scit') ...[
          AppTextField(label: 'İdame enjeksiyon aralığı (gün)', controller: _interval, keyboardType: TextInputType.number, hint: 'ör. 28'),
          const SizedBox(height: 10),
          AppTextField(label: 'İdame dozu', controller: _maintDose, hint: _isVenom ? 'ör. 100 µg' : 'ör. 0,5 mL'),
        ] else
          AppTextField(label: 'Günlük doz saati', controller: _dailyTime, hint: 'ör. 08:00', helperText: 'Bu saatte hatırlatma gönderilir'),
        if (!_isVenom) ...[
          const SizedBox(height: 14),
          Text('Hekimin sende astım da olduğunu söyledi mi?', style: AppTextStyles.bodyBold),
          const SizedBox(height: 6),
          ChoiceRow<bool>(options: const {true: 'Evet', false: 'Hayır'}, value: _hasAsthma,
              onChanged: (v) => setState(() => _hasAsthma = v)),
          const SizedBox(height: 4),
          Text('Evet ise astım kontrol ölçekleri de takvime eklenir.', style: AppTextStyles.caption),
        ],
        if (_isVenom) ...[
          const SectionLabel('Venoma özgü bilgiler'),
          AppTextField(label: 'Bazal triptaz (µg/L)', controller: _tryptase, keyboardType: const TextInputType.numberWithOptions(decimal: true)),
          const SizedBox(height: 12),
          Text('Tedavi öncesi en ağır reaksiyon (WAO derecesi)', style: AppTextStyles.bodyBold),
          const SizedBox(height: 6),
          ChoiceRow<int>(options: const {1: '1', 2: '2', 3: '3', 4: '4', 5: '5'}, value: _indexGrade, onChanged: (v) => setState(() => _indexGrade = v)),
          const SizedBox(height: 12),
          Text('Adrenalin otoenjektörü var mı?', style: AppTextStyles.bodyBold),
          const SizedBox(height: 6),
          ChoiceRow<bool>(options: const {true: 'Var', false: 'Yok'}, value: _hasAi, onChanged: (v) => setState(() => _hasAi = v)),
          if (_hasAi == true)
            _DateRow(label: 'Otoenjektör son kullanma', value: _aiExpiry, onPick: (d) => setState(() => _aiExpiry = d)),
        ],
        const SectionLabel('Hekim'),
        AppTextField(label: 'Reçete eden hekim', controller: _prescriber),
        const SizedBox(height: 10),
        AppTextField(label: 'Klinik / hastane', controller: _clinic),
        const SizedBox(height: 10),
        AppTextField(label: 'Not', controller: _notes, maxLines: 3),
        if (editing) ...[
          const SizedBox(height: 18),
          TextButton.icon(
            onPressed: () async {
              final ok = await showDialog<bool>(
                context: context,
                builder: (c) => AlertDialog(
                  title: const Text('Tedavi silinsin mi?'),
                  content: const Text('Bu tedaviye ait doz kayıtları da silinir. Bu işlem geri alınamaz.'),
                  actions: [
                    TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Vazgeç')),
                    TextButton(onPressed: () => Navigator.pop(c, true), child: const Text('Sil', style: TextStyle(color: AppColors.red))),
                  ],
                ),
              );
              if (ok != true) return;
              await AitRepo.deleteCourse(widget.existing!.id);
              ref.invalidate(coursesProvider);
              if (context.mounted) context.go('/home/treatment');
            },
            icon: const Icon(Icons.delete_outline, color: AppColors.red),
            label: const Text('Tedaviyi sil', style: TextStyle(color: AppColors.red)),
          ),
        ],
      ],
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({required this.label, required this.value, required this.onPick, this.hint, this.enabled = true});
  final String label;
  final DateTime? value;
  final ValueChanged<DateTime> onPick;
  final String? hint;
  final bool enabled;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: AppCard(
          padding: 14,
          onTap: enabled
              ? () async {
                  final d = await pickDate(context, value ?? DateTime.now());
                  if (d != null) onPick(d);
                }
              : null,
          child: Row(children: [
            Expanded(child: Text(label, style: AppTextStyles.body)),
            Text(value == null ? (hint ?? 'Seç') : trDate(value!),
                style: AppTextStyles.bodyBold.copyWith(color: value == null ? AppColors.ink3 : AppColors.ink)),
            if (enabled) const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
          ]),
        ),
      );
}
