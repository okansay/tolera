import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/platform/lock_screen.dart';
import '../../../core/notifications/notification_service.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/med_catalog.dart';
import '../../../domain/models/medication.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/app_top_bar.dart';
import '../../widgets/meds/device_icon.dart';

/// İlaç ekle / düzenle.
///
/// Akış aile diliyle kurgulandı:
///  1. İlaç adı — yazarken katalog önerileri; seçince form, grup, tipik
///     miktar ve sıklık kendiliğinden dolar.
///  2. İlacın şekli — resimli kartlar (MDI/DPI gibi kısaltma yok).
///     Basınçlı spreyde "aracı hazne" sorusu açılır.
///  3. Her seferde — −/+ sayaç, birim forma göre (puf, inhalasyon, ampul…).
///  4. Ne sıklıkla — günlükte saatler; haftalık/2-4 haftalıkta sonraki doz
///     tarihi + saat; "gerektiğinde"de saat yok.
///  5. Nasıl kullanılıyor — her gün / gerektiğinde / ikisi birden (MART).
///     Grup (koruyucu/kurtarıcı) bundan çıkarılır, ayrıca "tip" sorulmaz.
///  6. Hatırlatma türü — bildirim / alarm (tam ekran) / sessiz / kapalı.
///  7. Kutu takibi — kutudaki doz sayısı; her "aldım"da düşer, bitmesine
///     3 gün kala uyarı verilir.
class AddMedScreen extends ConsumerStatefulWidget {
  const AddMedScreen({super.key, this.existing});

  final Medication? existing;

  @override
  ConsumerState<AddMedScreen> createState() => _AddMedScreenState();
}

class _AddMedScreenState extends ConsumerState<AddMedScreen> {
  final _name = TextEditingController();
  final _strength = TextEditingController();
  final _nameFocus = FocusNode();

  CatalogDrug? _picked;
  String? _device;
  bool _deviceExpanded = true;
  String? _spacer;
  int _count = 1;
  String _freq = 'twice_daily';
  List<TimeOfDay> _times = List.from(_defaultTimes[2]!);
  DateTime? _nextDate;
  String _usage = 'regular';
  String _style = 'sound';
  bool _trackStock = false;
  int? _packSize;
  int? _remaining; // null → yeni kutu (dolu)

  bool _saving = false;
  bool _deleting = false;

  bool get _isEdit => widget.existing != null;

  static const _defaultTimes = <int, List<TimeOfDay>>{
    1: [TimeOfDay(hour: 8, minute: 0)],
    2: [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 20, minute: 0)],
    3: [TimeOfDay(hour: 8, minute: 0), TimeOfDay(hour: 14, minute: 0), TimeOfDay(hour: 20, minute: 0)],
    4: [
      TimeOfDay(hour: 8, minute: 0),
      TimeOfDay(hour: 12, minute: 0),
      TimeOfDay(hour: 16, minute: 0),
      TimeOfDay(hour: 20, minute: 0),
    ],
  };

  MedDevice? get _dev => deviceFor(_device);
  MedFrequency get _frequency => frequencyFor(_freq);

  MedGroup get _group => groupForUsage(_usage, _device);

  /// "Hem düzenli hem gerektiğinde" seçeneği: katalogda MART'a uygun
  /// ilaçlarda ya da listede olmayan inhalerlerde gösterilir.
  bool get _canBoth {
    if (_usage == 'both') return true;
    if (_picked != null) return _picked!.mart;
    return const {'pmdi', 'turbuhaler', 'dpi', 'diskus', 'ellipta'}.contains(_device);
  }

  bool get _stockSupported => _device != null && _device != 'syrup';

  @override
  void initState() {
    super.initState();
    _nameFocus.addListener(() => setState(() {}));
    final m = widget.existing;
    if (m == null) return;
    _name.text = m.name;
    _picked = catalogByName(m.name);
    _device = normalizeDeviceKey(m.deviceType);
    _deviceExpanded = _device == null;
    _spacer = m.spacer;
    final dose = parseDose(m.dose);
    _count = dose.count ?? 1;
    _strength.text = dose.strength;
    _freq = m.frequency ?? 'twice_daily';
    _usage = m.effectiveUsage;
    _style = m.reminderStyle ?? 'sound';
    _trackStock = m.packSize != null;
    _packSize = m.packSize;
    _remaining = m.dosesRemaining;
    if (m.doseCount != null) _count = m.doseCount!;
    _nextDate = m.startDate;
    final times = m.times ?? const <String>[];
    _times = times
        .map((s) {
          final p = s.split(':');
          if (p.length < 2) return null;
          final h = int.tryParse(p[0]);
          final mi = int.tryParse(p[1]);
          if (h == null || mi == null) return null;
          return TimeOfDay(hour: h, minute: mi);
        })
        .whereType<TimeOfDay>()
        .toList();
  }

  @override
  void dispose() {
    _name.dispose();
    _strength.dispose();
    _nameFocus.dispose();
    super.dispose();
  }

  // ── Etkileşimler ──────────────────────────────────────────────────────

  void _pick(CatalogDrug d) {
    _name.text = d.name;
    _nameFocus.unfocus();
    setState(() {
      _picked = d;
      _usage = d.usage;
      _device = d.device;
      _deviceExpanded = false;
      _spacer = deviceFor(d.device)?.askSpacer == true ? _spacer : null;
      _count = d.count;
      _setFrequency(d.frequency);
      final presets = packPresets(d.device);
      if (_trackStock && presets.isNotEmpty && !presets.contains(_packSize)) {
        _packSize = presets.first;
      }
    });
  }

  void _setUsage(String u) {
    setState(() {
      _usage = u;
      if (u == 'as_needed') {
        _setFrequency('as_needed');
      } else if (_freq == 'as_needed') {
        _setFrequency('twice_daily');
      }
    });
  }

  Future<void> _setStyle(String key) async {
    setState(() => _style = key);
    if (key != 'alarm') return;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Alarm gibi hatırlatma'),
        content: const Text(
          'İlaç saatinde telefon kilitli ve ekran kapalıyken bile tam ekran alarm çalar. '
          'Bunun için telefonun alarm, tam ekran bildirim ve pil izinleri gerekebilir; '
          'eksik kalan olursa İlaçlar ekranında hatırlatılır.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Atla')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Şimdi ayarla')),
        ],
      ),
    );
    if (go != true) return;
    // Sırayla eksik olan ilk izni iste (her biri ayar ekranı açar)
    if (!await NotificationService.hasExactAlarmPermission()) {
      await NotificationService.requestExactAlarmPermission();
    } else if (!await LockScreen.canFullScreen()) {
      await LockScreen.openFullScreenSettings();
    } else if (!await LockScreen.isIgnoringBattery()) {
      await LockScreen.requestIgnoreBattery();
    }
  }

  void _toggleStock(bool v) {
    setState(() {
      _trackStock = v;
      if (v && _packSize == null) {
        final p = packPresets(_device);
        _packSize = p.isEmpty ? 60 : p.first;
      }
    });
  }

  Future<void> _askNumber(String title, int initial, ValueChanged<int> onOk) async {
    final c = TextEditingController(text: '$initial');
    final v = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: c,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'doz'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, int.tryParse(c.text.trim())),
            child: const Text('Tamam'),
          ),
        ],
      ),
    );
    if (v != null && v >= 0 && v <= 1000) setState(() => onOk(v));
  }

  /// Hatırlatmalar tam saatinde gelsin diye kesin alarm izni — yalnızca
  /// gerekiyorsa ve bir kez sorulur (izin yoksa birkaç dk gecikebilir).
  Future<void> _maybeAskExactAlarm() async {
    if (_style == 'off' || _times.isEmpty) return;
    if (await NotificationService.hasExactAlarmPermission()) return;
    final sp = await SharedPreferences.getInstance();
    if (sp.getBool('asked_exact_alarm') == true || !mounted) return;
    await sp.setBool('asked_exact_alarm', true);
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Hatırlatmalar tam saatinde gelsin mi?'),
        content: const Text(
          'Telefonunuz "Alarmlar ve hatırlatıcılar" iznini istiyor. İzin vermezseniz '
          'hatırlatmalar yine gelir ama birkaç dakika gecikebilir.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Şimdi değil')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('İzin ver')),
        ],
      ),
    );
    if (go == true) await NotificationService.requestExactAlarmPermission();
  }

  void _onNameChanged(String v) {
    setState(() {
      if (_picked != null && v.trim() != _picked!.name) _picked = null;
    });
  }

  void _setDevice(String key) {
    setState(() {
      _device = key;
      _deviceExpanded = false;
      final d = deviceFor(key)!;
      if (!d.askSpacer) _spacer = null;
      if (_count > d.maxCount) _count = d.maxCount;
    });
  }

  void _setFrequency(String key) {
    _freq = key;
    final f = frequencyFor(key);
    final slots = f.slots;
    if (slots == null) {
      _times = [];
    } else if (_times.length != slots) {
      _times = List.from(_defaultTimes[slots] ?? _defaultTimes[1]!);
    }
    if (f.isInterval) {
      _nextDate ??= DateTime.now();
    }
  }

  Future<void> _editTime(int i) async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _times[i],
      helpText: 'Hatırlatma saati',
    );
    if (picked != null) setState(() => _times[i] = picked);
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _nextDate ?? now,
      firstDate: now.subtract(const Duration(days: 60)),
      lastDate: now.add(const Duration(days: 120)),
      helpText: 'Sonraki doz tarihi',
    );
    if (picked != null) setState(() => _nextDate = picked);
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return _toast('İlaç adını yazın');
    final dev = _dev;
    if (dev == null) return _toast('İlacın şeklini seçin');
    if (dev.askSpacer && _spacer == null) {
      return _toast('Aracı hazne kullanılıp kullanılmadığını seçin');
    }
    final f = _frequency;
    if (f.slots != null && _times.length != f.slots) {
      return _toast('${f.label} için ${f.slots} saat girilmeli');
    }
    if (f.isInterval && _nextDate == null) return _toast('Sonraki doz tarihini seçin');

    setState(() => _saving = true);
    try {
      String fmt(TimeOfDay t) =>
          '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
      final payload = <String, dynamic>{
        'name': name,
        'type': _group.apiKey,
        'device_type': dev.key,
        'spacer': dev.askSpacer ? _spacer : null,
        'usage': _usage,
        'dose': composeDose(_count, dev.unit, _strength.text),
        'dose_count': _count,
        'pack_size': _trackStock && _stockSupported ? _packSize : null,
        'doses_remaining': _trackStock && _stockSupported ? (_remaining ?? _packSize) : null,
        'reminder_style': _usage == 'as_needed' ? 'off' : _style,
        'frequency': _usage == 'as_needed' ? 'as_needed' : f.key,
        'times': _usage == 'as_needed' ? <String>[] : _times.map(fmt).toList(),
        'start_date': f.isInterval && _nextDate != null
            ? _nextDate!.toIso8601String().split('T').first
            : null,
      };
      if (_isEdit) {
        await MedicationsRepo.update(widget.existing!.id, payload);
      } else {
        await MedicationsRepo.create(payload);
      }
      ref.invalidate(medicationsProvider);
      await _maybeAskExactAlarm();
      if (mounted) {
        _toast(_isEdit ? 'Güncellendi' : 'Eklendi');
        context.pop(true);
      }
    } catch (e) {
      if (mounted) _toast('Kaydedilemedi: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _delete() async {
    if (!_isEdit) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İlacı sil?'),
        content: Text(
          '${widget.existing!.name} listeden ve hatırlatmalardan kaldırılacak. '
          'Geçmiş kayıtlar saklanmaya devam eder.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: AppColors.red),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _deleting = true);
    try {
      await MedicationsRepo.delete(widget.existing!.id);
      ref.invalidate(medicationsProvider);
      if (mounted) {
        _toast('Silindi');
        context.pop();
      }
    } catch (e) {
      if (mounted) _toast('Silinemedi: $e');
    } finally {
      if (mounted) setState(() => _deleting = false);
    }
  }

  void _toast(String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));

  // ── Arayüz ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final suggestions = _nameFocus.hasFocus && _picked == null
        ? searchCatalog(_name.text)
        : const <CatalogDrug>[];
    final dev = _dev;
    final f = _frequency;

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: _isEdit ? 'İlacı Düzenle' : 'Yeni İlaç', onBack: () => context.pop()),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  // 1 — Ad
                  AppTextField(
                    label: 'İlacın adı',
                    controller: _name,
                    hint: 'Yazmaya başlayın, örn. Ventolin',
                    onChanged: _onNameChanged,
                    focusNode: _nameFocus,
                  ),
                  if (suggestions.isNotEmpty) _Suggestions(items: suggestions, onPick: _pick),
                  if (_nameFocus.hasFocus && _name.text.trim().length >= 2 && suggestions.isEmpty && _picked == null)
                    Padding(
                      padding: const EdgeInsets.only(top: 6, left: 4),
                      child: Text(
                        'Listede yoksa adı böyle bırakabilirsiniz.',
                        style: AppTextStyles.caption,
                      ),
                    ),
                  if (_picked != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _picked!.generic,
                      style: AppTextStyles.caption.copyWith(color: AppColors.ink3),
                    ),
                    if (_picked!.note != null) ...[
                      const SizedBox(height: 4),
                      Text(_picked!.note!, style: AppTextStyles.caption.copyWith(color: AppColors.ink2)),
                    ],
                  ],

                  // 2 — Şekil
                  const _Label('İlacın şekli'),
                  if (dev != null && !_deviceExpanded)
                    _SelectedDevice(device: dev, onChange: () => setState(() => _deviceExpanded = true))
                  else
                    _DeviceGrid(selected: _device, onPick: _setDevice),

                  if (dev?.askSpacer == true) ...[
                    const _Label('Aracı hazne (spacer) kullanıyor mu?'),
                    Row(
                      children: [
                        for (final o in spacerOptions) ...[
                          if (o != spacerOptions.first) const SizedBox(width: 8),
                          Expanded(
                            child: _ChoiceCard(
                              icon: 'spacer_${o.key}',
                              label: o.label,
                              selected: _spacer == o.key,
                              onTap: () => setState(() => _spacer = o.key),
                            ),
                          ),
                        ],
                      ],
                    ),
                    if (_spacer == 'none')
                      Padding(
                        padding: const EdgeInsets.only(top: 8, left: 2),
                        child: Text(
                          'Çocuklarda basınçlı sprey genellikle hazneyle kullanılır. '
                          'Emin değilseniz hekiminize danışın.',
                          style: AppTextStyles.caption.copyWith(color: const Color(0xFFB07A1E)),
                        ),
                      ),
                  ],

                  // Kullanım şekli (iğnede sorulmaz)
                  if (_device != 'injection') ...[
                    const _Label('Nasıl kullanılıyor?'),
                    for (final o in usageOptions)
                      if (o.key != 'both' || _canBoth)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _UsageTile(
                            option: o,
                            selected: _usage == o.key,
                            onTap: () => _setUsage(o.key),
                          ),
                        ),
                    _GroupNote(group: _group),
                  ],

                  // 3 — Miktar
                  _Label(_usage == 'as_needed' ? 'Her kullanımda' : 'Her seferde'),
                  _Stepper(
                    value: _count,
                    unit: dev?.unit ?? 'doz',
                    max: dev?.maxCount ?? 4,
                    onChanged: (v) => setState(() => _count = v),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _strength,
                    style: AppTextStyles.small,
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: 'İlacın gücü (isteğe bağlı) — örn. 125 mcg, 50/250',
                      hintStyle: AppTextStyles.caption.copyWith(color: AppColors.ink4),
                      border: InputBorder.none,
                      prefixIcon: const Icon(Icons.info_outline_rounded, size: 16, color: AppColors.ink4),
                      prefixIconConstraints: const BoxConstraints(minWidth: 26),
                    ),
                  ),
                  Text(
                    'Hekiminizin önerdiği miktarı girin.',
                    style: AppTextStyles.caption.copyWith(color: AppColors.ink3),
                  ),

                  // 4 — Sıklık
                  if (_usage != 'as_needed') ...[
                  _Label(_usage == 'both' ? 'Düzenli kullanım sıklığı' : 'Ne sıklıkla'),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final o in [
                        ...medFrequencies.where((m) => m.key != 'as_needed'),
                        if (!medFrequencies.any((m) => m.key == _freq)) f,
                      ])
                        _Chip(
                          label: o.label,
                          selected: o.key == _freq,
                          onTap: () => setState(() => _setFrequency(o.key)),
                        ),
                    ],
                  ),
                  if (f.isInterval) ...[
                    const SizedBox(height: 12),
                    _TapRow(
                      icon: Icons.event_rounded,
                      label: 'Sonraki doz',
                      value: _nextDate == null ? 'Tarih seçin' : _fmtDate(_nextDate!),
                      onTap: _pickDate,
                    ),
                  ],
                  if (f.slots != null) ...[
                    const _Label('Hatırlatma saati'),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (var i = 0; i < _times.length; i++)
                          _TimeChip(time: _times[i], onTap: () => _editTime(i)),
                      ],
                    ),
                  ],
                  const _Label('Hatırlatma türü'),
                  Row(
                    children: [
                      for (final r in reminderStyles) ...[
                        if (r != reminderStyles.first) const SizedBox(width: 8),
                        Expanded(
                          child: _StyleCard(
                            style: r,
                            selected: _style == r.key,
                            onTap: () => _setStyle(r.key),
                          ),
                        ),
                      ],
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(top: 6, left: 2),
                    child: Text(
                      reminderStyles.firstWhere((r) => r.key == _style).hint,
                      style: AppTextStyles.caption.copyWith(color: AppColors.ink3),
                    ),
                  ),
                  ] else
                    Padding(
                      padding: const EdgeInsets.only(top: 10, left: 2),
                      child: Text(
                        'Gerektiğinde kullanılan ilaca saatli hatırlatma kurulmaz. '
                        'Kullandıkça "İlaçlarım" ekranından "Kullandım" deyin.',
                        style: AppTextStyles.caption.copyWith(color: AppColors.ink3),
                      ),
                    ),

                  // 5 — Kutu takibi
                  if (_stockSupported) ...[
                    const _Label('Kutu takibi'),
                    _StockSection(
                      enabled: _trackStock,
                      onToggle: _toggleStock,
                      presets: packPresets(_device),
                      packSize: _packSize,
                      remaining: _remaining,
                      unit: dev?.unit ?? 'doz',
                      onPack: (v) => setState(() {
                        _packSize = v;
                        if (_remaining != null && _remaining! > v) _remaining = v;
                      }),
                      onCustomPack: () => _askNumber('Kutuda kaç doz var?', _packSize ?? 60, (v) {
                        if (v > 0) _packSize = v;
                      }),
                      onFull: () => setState(() => _remaining = null),
                      onPartial: () => _askNumber('Şu an kaç doz kaldı?', _remaining ?? _packSize ?? 0,
                          (v) => _remaining = v),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppButton(
                    label: _saving ? 'Kaydediliyor…' : (_isEdit ? 'Güncelle' : 'Kaydet'),
                    full: true,
                    size: AppButtonSize.lg,
                    onPressed: (_saving || _deleting) ? null : _save,
                  ),
                  if (_isEdit)
                    TextButton.icon(
                      onPressed: (_saving || _deleting) ? null : _delete,
                      icon: const Icon(Icons.delete_outline_rounded, color: AppColors.red, size: 18),
                      label: Text(
                        _deleting ? 'Siliniyor…' : 'İlacı sil',
                        style: const TextStyle(
                          fontFamily: 'PlusJakartaSans',
                          color: AppColors.red,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _fmtDate(DateTime d) {
    const months = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
    return '${d.day} ${months[d.month - 1]} ${d.year}';
  }
}

// ── Parçalar ──────────────────────────────────────────────────────────────

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 22, bottom: 8),
        child: Text(text, style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
      );
}

class _Suggestions extends StatelessWidget {
  const _Suggestions({required this.items, required this.onPick});
  final List<CatalogDrug> items;
  final ValueChanged<CatalogDrug> onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 6),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.lineSoft, indent: 56),
            InkWell(
              onTap: () => onPick(items[i]),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
                child: Row(
                  children: [
                    DeviceIcon(items[i].device, size: 30, color: AppColors.brand),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(items[i].name,
                              style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                          Text(
                            '${items[i].generic} · ${deviceFor(items[i].device)?.label ?? ''}',
                            style: AppTextStyles.caption.copyWith(color: AppColors.ink3, fontSize: 11.5),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _UsageTile extends StatelessWidget {
  const _UsageTile({required this.option, required this.selected, required this.onTap});
  final UsageOption option;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandTint : AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? AppColors.brand : AppColors.line, width: selected ? 1.6 : 1),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 20,
              color: selected ? AppColors.brand : AppColors.ink4,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(option.label,
                      style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  Text(option.hint,
                      style: AppTextStyles.caption.copyWith(color: AppColors.ink3, fontSize: 11.5)),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _GroupNote extends StatelessWidget {
  const _GroupNote({required this.group});
  final MedGroup group;

  @override
  Widget build(BuildContext context) {
    final color = switch (group) {
      MedGroup.controller => AppColors.brand,
      MedGroup.reliever => const Color(0xFFD4703C),
      MedGroup.biologic => const Color(0xFF7A5BD6),
    };
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(group.label,
              style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w700, color: color, fontSize: 11.5)),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(group.explain,
              style: AppTextStyles.caption.copyWith(color: AppColors.ink3, fontSize: 11.5),
              maxLines: 1,
              overflow: TextOverflow.ellipsis),
        ),
      ],
    );
  }
}

class _StyleCard extends StatelessWidget {
  const _StyleCard({required this.style, required this.selected, required this.onTap});
  final ReminderStyle style;
  final bool selected;
  final VoidCallback onTap;

  static IconData _icon(String k) => switch (k) {
        'alarm' => Icons.alarm_rounded,
        'quiet' => Icons.notifications_paused_outlined,
        'off' => Icons.notifications_off_outlined,
        _ => Icons.notifications_active_outlined,
      };

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.brand : AppColors.ink3;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandTint : AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? AppColors.brand : AppColors.line, width: selected ? 1.6 : 1),
        ),
        child: Column(
          children: [
            Icon(_icon(style.key), size: 22, color: color),
            const SizedBox(height: 4),
            Text(style.label,
                style: AppTextStyles.caption.copyWith(
                    fontSize: 11.5, fontWeight: FontWeight.w700, color: selected ? AppColors.brand : AppColors.ink2)),
          ],
        ),
      ),
    );
  }
}

class _StockSection extends StatelessWidget {
  const _StockSection({
    required this.enabled,
    required this.onToggle,
    required this.presets,
    required this.packSize,
    required this.remaining,
    required this.unit,
    required this.onPack,
    required this.onCustomPack,
    required this.onFull,
    required this.onPartial,
  });

  final bool enabled;
  final ValueChanged<bool> onToggle;
  final List<int> presets;
  final int? packSize;
  final int? remaining;
  final String unit;
  final ValueChanged<int> onPack;
  final VoidCallback onCustomPack;
  final VoidCallback onFull;
  final VoidCallback onPartial;

  @override
  Widget build(BuildContext context) {
    final custom = packSize != null && !presets.contains(packSize);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 6, 10, 12),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('Kalan dozu takip et',
                    style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
              ),
              Switch(value: enabled, onChanged: onToggle),
            ],
          ),
          Text('Her "aldım" ve "kullandım" kaydında düşer; bitmesine 3 gün kala uyarır.',
              style: AppTextStyles.caption.copyWith(color: AppColors.ink3, fontSize: 11.5)),
          if (enabled) ...[
            const SizedBox(height: 12),
            Text('Kutuda / inhalerde kaç doz var?',
                style: AppTextStyles.caption.copyWith(color: AppColors.ink2, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final p in presets)
                  _Chip(label: '$p', selected: packSize == p, onTap: () => onPack(p)),
                _Chip(label: custom ? '$packSize' : 'Diğer…', selected: custom, onTap: onCustomPack),
              ],
            ),
            const SizedBox(height: 12),
            Text('Şu an',
                style: AppTextStyles.caption.copyWith(color: AppColors.ink2, fontWeight: FontWeight.w700)),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _Chip(label: 'Yeni kutu (dolu)', selected: remaining == null || remaining == packSize, onTap: onFull),
                _Chip(
                  label: remaining != null && remaining != packSize ? '$remaining $unit kaldı' : 'Kalanı gir…',
                  selected: remaining != null && remaining != packSize,
                  onTap: onPartial,
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _DeviceGrid extends StatelessWidget {
  const _DeviceGrid({required this.selected, required this.onPick});
  final String? selected;
  final ValueChanged<String> onPick;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 420 ? 4 : 3;
      final w = (c.maxWidth - 8 * (cols - 1)) / cols;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (final d in medDevices)
            SizedBox(
              width: w,
              child: _ChoiceCard(
                icon: d.key,
                label: d.label,
                selected: d.key == selected,
                onTap: () => onPick(d.key),
              ),
            ),
        ],
      );
    });
  }
}

class _SelectedDevice extends StatelessWidget {
  const _SelectedDevice({required this.device, required this.onChange});
  final MedDevice device;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onChange,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
        decoration: BoxDecoration(
          color: AppColors.brandTint,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.brand.withValues(alpha: 0.35)),
        ),
        child: Row(
          children: [
            DeviceIcon(device.key, size: 38, color: AppColors.brand),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(device.label,
                      style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
                  Text(device.hint, style: AppTextStyles.caption.copyWith(color: AppColors.ink3, fontSize: 11.5)),
                ],
              ),
            ),
            Text('Değiştir',
                style: AppTextStyles.caption.copyWith(color: AppColors.brand, fontWeight: FontWeight.w700)),
          ],
        ),
      ),
    );
  }
}

class _ChoiceCard extends StatelessWidget {
  const _ChoiceCard({required this.icon, required this.label, required this.selected, required this.onTap});
  final String icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.brand : AppColors.ink3;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
        decoration: BoxDecoration(
          color: selected ? AppColors.brandTint : AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: selected ? AppColors.brand : AppColors.line, width: selected ? 1.6 : 1),
        ),
        child: Column(
          children: [
            DeviceIcon(icon, size: 34, color: color),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              style: AppTextStyles.caption.copyWith(
                fontSize: 11.5,
                height: 1.2,
                fontWeight: FontWeight.w700,
                color: selected ? AppColors.brand : AppColors.ink2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.value, required this.unit, required this.max, required this.onChanged});
  final int value;
  final String unit;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    Widget btn(IconData i, VoidCallback? onTap) => Material(
          color: onTap == null ? AppColors.lineSoft : AppColors.brandSoft,
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(i, size: 22, color: onTap == null ? AppColors.ink4 : AppColors.brand),
            ),
          ),
        );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.line),
      ),
      child: Row(
        children: [
          btn(Icons.remove_rounded, value > 1 ? () => onChanged(value - 1) : null),
          Expanded(
            child: Text.rich(
              TextSpan(children: [
                TextSpan(text: '$value', style: AppTextStyles.title.copyWith(fontSize: 24)),
                TextSpan(text: '  $unit', style: AppTextStyles.small.copyWith(color: AppColors.ink2)),
              ]),
              textAlign: TextAlign.center,
            ),
          ),
          btn(Icons.add_rounded, value < max ? () => onChanged(value + 1) : null),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap});
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(999),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? AppColors.brand : AppColors.card,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? AppColors.brand : AppColors.line, width: 1.3),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontFamily: 'PlusJakartaSans',
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.ink2,
          ),
        ),
      ),
    );
  }
}

class _TapRow extends StatelessWidget {
  const _TapRow({required this.icon, required this.label, required this.value, required this.onTap});
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.card,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.line),
        ),
        child: Row(
          children: [
            Icon(icon, size: 18, color: AppColors.brand),
            const SizedBox(width: 10),
            Text(label, style: AppTextStyles.small.copyWith(color: AppColors.ink2)),
            const Spacer(),
            Text(value, style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
            const SizedBox(width: 4),
            const Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.ink4),
          ],
        ),
      ),
    );
  }
}

class _TimeChip extends StatelessWidget {
  const _TimeChip({required this.time, required this.onTap});
  final TimeOfDay time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: AppColors.brandSoft,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.access_time_rounded, size: 16, color: AppColors.brand),
            const SizedBox(width: 6),
            Text(
              '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}',
              style: const TextStyle(
                fontFamily: 'PlusJakartaSans',
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.brand,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
