import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/action_plan.dart';
import '../../../domain/models/med_catalog.dart';
import '../../../domain/models/medication.dart';
import '../../../domain/providers/action_plan_provider.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_top_bar.dart';

/// Astım eylem planı — üç bölüm: Her gün / Kötüleşince / Atakta.
///
/// İçerik GINA 2024 (yazılı eylem planı), Asthma + Lung UK çocuk eylem
/// planı ve Avustralya Astım El Kitabı'na göre hazırlandı. Sabit metinler
/// (belirtiler, atak adımları, 112 durumları) literatürden; sayılar (puf,
/// PEF eşikleri, koruyucu artırma) hekimle birlikte doldurulur. Plan yoksa
/// ilaç listesinden (koruyucu / kurtarıcı / MART) otomatik ön doldurulur.
class ActionPlanScreen extends ConsumerStatefulWidget {
  const ActionPlanScreen({super.key});

  @override
  ConsumerState<ActionPlanScreen> createState() => _ActionPlanScreenState();
}

const _green = Color(0xFF2E9E6A);
const _amber = Color(0xFFE08A1E);
const _red = Color(0xFFD64545);

class _ActionPlanScreenState extends ConsumerState<ActionPlanScreen> {
  int _tab = 0;
  PlanDetails? _d;
  bool _prefilled = false;
  bool _saving = false;
  bool _dirty = false;

  final _pb = TextEditingController();
  final _yPef = TextEditingController();
  final _rPef = TextEditingController();
  final _greenOther = TextEditingController();
  final _yellowOther = TextEditingController();
  final _attack = TextEditingController();
  final _emergency = TextEditingController();
  final _prevName = TextEditingController();
  final _relName = TextEditingController();

  @override
  void dispose() {
    for (final c in [_pb, _yPef, _rPef, _greenOther, _yellowOther, _attack, _emergency, _prevName, _relName]) {
      c.dispose();
    }
    super.dispose();
  }

  void _load(ActionPlan? plan, List<Medication> meds) {
    if (_d != null) return;
    var d = plan?.details;
    if (d == null) {
      d = _fromMeds(meds);
      _prefilled = meds.isNotEmpty;
      // Eski serbest metin plan varsa kaybolmasın
      if (plan != null) {
        d.greenOther = plan.greenInstructions;
        d.yellowOther = plan.yellowInstructions;
        d.attackInstructions = plan.redInstructions;
      }
    }
    _d = d;
    _pb.text = d.personalBest?.toString() ?? '';
    _yPef.text = (d.yellowPefBelow ?? plan?.yellowPefThreshold)?.toString() ?? '';
    _rPef.text = (d.redPefBelow ?? plan?.redPefThreshold)?.toString() ?? '';
    _greenOther.text = d.greenOther ?? '';
    _yellowOther.text = d.yellowOther ?? '';
    _attack.text = d.attackInstructions ?? '';
    _emergency.text = plan?.emergencyContact ?? '';
    _prevName.text = d.preventer.name ?? '';
    _relName.text = d.reliever.name ?? '';
  }

  /// İlaç listesinden ön doldurma.
  static PlanDetails _fromMeds(List<Medication> meds) {
    final d = PlanDetails();
    final inhaled = meds.where((m) => m.type != 'biologic').toList();
    final prev = inhaled.where((m) => m.isRegular && !const {'tablet', 'syrup', 'nasal'}.contains(m.deviceType));
    final regularAny = inhaled.where((m) => m.isRegular);
    final p = prev.isNotEmpty ? prev.first : (regularAny.isNotEmpty ? regularAny.first : null);
    if (p != null) {
      d.preventer = PlanMed(medId: p.id, name: p.name);
      final times = p.times ?? const [];
      final per = p.doseCount ?? parseDose(p.dose).count ?? 1;
      final am = times.where((t) => (int.tryParse(t.split(':').first) ?? 0) < 13).length;
      final pm = times.length - am;
      d.preventerMorning = am == 0 ? 0 : per * am;
      d.preventerEvening = pm == 0 ? 0 : per * pm;
    }
    final relAs = inhaled.where((m) => m.effectiveUsage == 'as_needed');
    final relBoth = inhaled.where((m) => m.effectiveUsage == 'both');
    final r = relAs.isNotEmpty ? relAs.first : (relBoth.isNotEmpty ? relBoth.first : null);
    if (r != null) {
      d.reliever = PlanMed(medId: r.id, name: r.name);
      d.relieverPuffs = r.effectiveUsage == 'both' ? 1 : (r.doseCount ?? 2);
    }
    d.mart = relBoth.isNotEmpty && relAs.isEmpty;
    final others = meds
        .where((m) => m.id != p?.id && m.id != r?.id)
        .map((m) => m.name)
        .toList();
    final spacer = meds.any((m) => m.spacer == 'mask')
        ? 'Maskeli hazne'
        : meds.any((m) => m.spacer == 'mouthpiece')
            ? 'Ağızlıklı hazne'
            : null;
    final extra = [...others, if (spacer != null) spacer];
    if (extra.isNotEmpty) d.greenOther = 'Diğer ilaç/cihazlar: ${extra.join(', ')}';
    return d;
  }

  void _touch(VoidCallback f) => setState(() {
        f();
        _dirty = true;
      });

  int? _int(TextEditingController c) => int.tryParse(c.text.trim());

  Future<void> _save() async {
    final d = _d!;
    d.personalBest = _int(_pb);
    d.yellowPefBelow = _int(_yPef);
    d.redPefBelow = _int(_rPef);
    d.greenOther = _greenOther.text;
    d.yellowOther = _yellowOther.text;
    d.attackInstructions = _attack.text;
    d.preventer.name = _prevName.text;
    d.reliever.name = _relName.text;
    bool ok(int? v) => v == null || (v >= 20 && v <= 1200);
    if (!ok(d.personalBest) || !ok(d.yellowPefBelow) || !ok(d.redPefBelow)) {
      return _toast('PEF değerleri 20–1200 L/dk arasında olmalı.');
    }
    if (d.yellowPefBelow != null && d.redPefBelow != null && d.redPefBelow! >= d.yellowPefBelow!) {
      return _toast('Atak eşiği, kötüleşme eşiğinden düşük olmalı.');
    }
    setState(() => _saving = true);
    try {
      await ActionPlanRepo.upsert(ActionPlan(
        greenInstructions: d.greenText(),
        yellowInstructions: d.yellowText(),
        redInstructions: d.redText(),
        yellowPefThreshold: d.yellowPefBelow,
        redPefThreshold: d.redPefBelow,
        emergencyContact: _emergency.text.trim().isEmpty ? null : _emergency.text.trim(),
        details: d,
      ));
      ref.invalidate(actionPlanProvider);
      ref.invalidate(currentZoneProvider);
      setState(() {
        _dirty = false;
        _prefilled = false;
      });
      _toast('Eylem planı kaydedildi');
    } catch (e) {
      _toast('Kaydedilemedi: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final plan = ref.watch(actionPlanProvider);
    final meds = ref.watch(medicationsProvider);
    final zone = ref.watch(currentZoneProvider).valueOrNull;

    final ready = plan.hasValue && (meds.hasValue || meds.hasError);
    if (ready) _load(plan.value, meds.valueOrNull ?? const []);

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Astım Eylem Planı', onBack: () => context.pop()),
            if (!ready || _d == null)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else ...[
              _Tabs(index: _tab, onChanged: (i) => setState(() => _tab = i)),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  children: [
                    if (zone != null && zone.zone != 'unknown') _ZoneNow(zone: zone),
                    if (_prefilled)
                      const _Info(
                        text: 'İlaç listenize göre ön dolduruldu. Sayıları hekiminizle '
                            'birlikte kontrol edip kaydedin.',
                      ),
                    ...switch (_tab) {
                      0 => _greenPage(meds.valueOrNull ?? const []),
                      1 => _yellowPage(),
                      _ => _redPage(),
                    },
                    const SizedBox(height: 8),
                    _Check(
                      value: _d!.reviewedWithDoctor,
                      text: 'Bu planı hekimimle birlikte doldurdum.',
                      onChanged: (v) => _touch(() => _d!.reviewedWithDoctor = v),
                    ),
                    const SizedBox(height: 8),
                    const _Sources(),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                child: AppButton(
                  label: _saving ? 'Kaydediliyor…' : (_dirty || _prefilled ? 'Planı kaydet' : 'Kaydedildi ✓'),
                  full: true,
                  size: AppButtonSize.lg,
                  onPressed: _saving ? null : _save,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ── Her gün ────────────────────────────────────────────────────────────

  List<Widget> _greenPage(List<Medication> meds) {
    final d = _d!;
    final prevUnit = _unitFor(meds, d.preventer.medId);
    final relUnit = _unitFor(meds, d.reliever.medId);
    return [
      const _ZoneHeader(color: _green, icon: Icons.check_rounded, title: 'Her gün astım bakımı'),
      const _Lead('İyi olduğunuz günlerde: belirti yok ya da çok az, gece uyanma yok, '
          'oyun ve okul kısıtlanmıyor. Bu düzenle belirtisiz olmayı hedefleriz.'),
      _Card(children: [
        const _FieldLabel('Kişisel en iyi PEF (varsa)'),
        _NumField(controller: _pb, suffix: 'L/dk', hint: 'örn. 280', onChanged: () => setState(() => _dirty = true)),
        const _Hint('Peak flow ölçer kullanılmıyorsa boş bırakın; plan belirtilere göre de çalışır.'),
      ]),
      _Card(
        icon: Icons.event_available_rounded,
        title: d.mart ? 'Koruyucu ve kurtarıcı (MART)' : 'Koruyucu ilacım (her gün)',
        children: [
          _MedPicker(
            controller: _prevName,
            hint: 'örn. Flixotide',
            options: meds.where((m) => m.isRegular && m.type != 'biologic').toList(),
            onPicked: (m) => _touch(() {
              d.preventer = PlanMed(medId: m.id, name: m.name);
              _prevName.text = m.name;
            }),
            onTyped: () => setState(() {
              d.preventer.medId = null;
              _dirty = true;
            }),
          ),
          _StepRow(label: 'Sabah', unit: prevUnit, value: d.preventerMorning,
              onChanged: (v) => _touch(() => d.preventerMorning = v)),
          _StepRow(label: 'Akşam', unit: prevUnit, value: d.preventerEvening,
              onChanged: (v) => _touch(() => d.preventerEvening = v)),
          const _Bullets([
            'İyi olsanız bile her gün kullanın.',
            'Basınçlı spreyi hazneyle kullanın.',
            'İnhale steroidden sonra ağzı çalkalayın ya da su için.',
          ]),
        ],
      ),
      if (!d.mart)
        _Card(
          icon: Icons.air_rounded,
          title: 'Kurtarıcı ilacım (gerektiğinde)',
          children: [
            _MedPicker(
              controller: _relName,
              hint: 'örn. Ventolin',
              options: meds.where((m) => m.isReliever).toList(),
              onPicked: (m) => _touch(() {
                d.reliever = PlanMed(medId: m.id, name: m.name);
                _relName.text = m.name;
              }),
              onTyped: () => setState(() {
                d.reliever.medId = null;
                _dirty = true;
              }),
            ),
            _StepRow(label: 'Belirti olunca', unit: relUnit, value: d.relieverPuffs,
                onChanged: (v) => _touch(() => d.relieverPuffs = v)),
            const _Hint('Şu belirtilerde kullanın:'),
            const _Bullets(['Hışıltı', 'Göğüs sıkışması', 'Nefes almakta zorlanma', 'Öksürük']),
            _Check(
              value: d.beforeExercise,
              text: 'Egzersizden önce de kullan (hekimim önerdi)',
              onChanged: (v) => _touch(() => d.beforeExercise = v),
            ),
          ],
        ),
      _Card(children: [
        _Check(
          value: d.mart,
          text: 'Koruyucu ve kurtarıcı aynı inhaler (MART — örn. Symbicort, Foster)',
          onChanged: (v) => _touch(() {
            d.mart = v;
            if (v && d.reliever.isEmpty) {
              d.reliever = PlanMed(medId: d.preventer.medId, name: d.preventer.name);
              _relName.text = d.preventer.name ?? '';
              d.relieverPuffs = 1;
            }
          }),
        ),
        if (d.mart)
          const _Hint('Belirti oldukça aynı inhalerden 1 ek inhalasyon yapılır. Ayrı bir mavi '
              'kurtarıcı gerekmez; yalnızca hekiminiz önerdiyse kullanın.'),
      ]),
      _Card(title: 'Diğer ilaçlar ve cihazlar', children: [
        _TextArea(controller: _greenOther, hint: 'örn. Maskeli hazne, burun spreyi, alerji ilacı',
            onChanged: () => setState(() => _dirty = true)),
      ]),
    ];
  }

  // ── Kötüleşince ───────────────────────────────────────────────────────

  List<Widget> _yellowPage() {
    final d = _d!;
    final pb = _int(_pb);
    return [
      const _ZoneHeader(color: _amber, icon: Icons.add_rounded, title: 'Astımım kötüleştiğinde'),
      const _Lead('Aşağıdaki belirtiler varsa bu adımları izleyin. Burası dikkat bölgesi.'),
      const _Card(
        icon: Icons.sentiment_dissatisfied_outlined,
        iconColor: _amber,
        title: 'Kötüleşme belirtileri',
        children: [
          _Bullets([
            'Öksürük, hışıltı ya da göğüs sıkışması arttı',
            'Gece astım yüzünden uyanıyor',
            'Kurtarıcı her zamankinden sık gerekiyor ya da etkisi azaldı',
            'Oyun, okul ya da egzersiz kısıtlandı',
            'Soğuk algınlığı başladı ve nefesi etkiliyor',
          ]),
        ],
      ),
      _Card(icon: Icons.medical_services_outlined, iconColor: _amber, title: 'Ne yapmalı', children: [
        const _FieldLabel('PEF şu değerin altına düşerse'),
        _NumField(
          controller: _yPef,
          suffix: 'L/dk',
          hint: pb != null ? 'öneri: ${(pb * 0.8).round()} (en iyinin %80\'i)' : 'L/dk',
          onChanged: () => setState(() => _dirty = true),
        ),
        const SizedBox(height: 10),
        if (d.mart) ...[
          const _Hint('MART: belirti oldukça aynı inhalerden 1 ek inhalasyon.'),
          _StepRow(label: 'Günde toplam en fazla', unit: 'inhalasyon', value: d.martMaxPerDay, max: 12,
              onChanged: (v) => _touch(() => d.martMaxPerDay = v)),
        ] else ...[
          _StepRow(label: 'Kurtarıcı', unit: 'puf', value: d.yellowRelieverPuffs ?? d.relieverPuffs, max: 10,
              onChanged: (v) => _touch(() => d.yellowRelieverPuffs = v)),
          const _Hint('Gerekirse 4 saatte bir tekrarlayın.'),
          const SizedBox(height: 10),
          const _FieldLabel('Koruyucuyu artır (yalnızca hekim önerdiyse)'),
          _StepRow(label: 'Puf', unit: 'puf', value: d.yellowPreventerPuffs, allowZero: true,
              onChanged: (v) => _touch(() => d.yellowPreventerPuffs = v)),
          _StepRow(label: 'Günde', unit: 'kez', value: d.yellowPreventerTimes, max: 4,
              onChanged: (v) => _touch(() => d.yellowPreventerTimes = v)),
          _StepRow(label: 'Süre', unit: 'gün', value: d.yellowPreventerDays, max: 14,
              onChanged: (v) => _touch(() => d.yellowPreventerDays = v)),
        ],
        const SizedBox(height: 10),
        const _FieldLabel('Hekimimin diğer önerileri'),
        _TextArea(controller: _yellowOther, hint: 'örn. ağızdan steroid, ne zaman aranmalı…',
            onChanged: () => setState(() => _dirty = true)),
        const SizedBox(height: 6),
        const _Hint('24–48 saatte düzelmezse aynı gün hekiminize ulaşın. Kendiliğinden ağızdan '
            'steroid başlamayın; yalnızca hekiminiz yazdıysa.'),
      ]),
      const _Alert(
        color: _amber,
        title: 'ACİL!',
        text: 'Kurtarıcıya 4 saatten daha sık ihtiyaç oluyorsa ya da etkisi kısa sürüyorsa '
            'atak başlamıştır. "Atakta" bölümüne geçin.',
      ),
    ];
  }

  // ── Atakta ────────────────────────────────────────────────────────────

  List<Widget> _redPage() {
    final d = _d!;
    final pb = _int(_pb);
    final steps = d.mart
        ? const [
            ('Dik oturun, sakin olun', 'Yatırmayın. Rahat, dik bir pozisyonda sakinleştirin.'),
            ('MART inhalerini kullanın', '1–3 dakikada 1 inhalasyon, en fazla 6 inhalasyon.'),
            ('Değerlendirin', '6 inhalasyondan sonra düzelme yoksa ya da endişeleniyorsanız 112\'yi arayın.'),
            ('Ambulans gecikirse', '10 dakikada gelmediyse ve düzelme yoksa 2. adımı tekrarlayın; '
                'yine düzelmezse 112\'yi tekrar arayın.'),
          ]
        : const [
            ('Dik oturun, sakin olun', 'Yatırmayın. Rahat, dik bir pozisyonda sakinleştirin.'),
            ('Kurtarıcıyı kullanın', 'Hazneyle 30–60 saniyede 1 puf, en fazla 10 puf.'),
            ('Değerlendirin', '10 puftan sonra düzelme yoksa, kurtarıcı yoksa ya da endişeleniyorsanız '
                '112\'yi arayın.'),
            ('Ambulans gecikirse', '10 dakikada gelmediyse ve düzelme yoksa 2. adımı tekrarlayın; '
                'yine düzelmezse 112\'yi tekrar arayın.'),
          ];
    return [
      const _ZoneHeader(color: _red, icon: Icons.priority_high_rounded, title: 'Astım atağında'),
      const _Card(
        title: 'Atak belirtileri',
        titleColor: _red,
        children: [
          _Bullets([
            'Kurtarıcı işe yaramıyor ya da 4 saat bile dayanmıyor',
            'Çok hışıltı, çok öksürük ya da göğüs sıkışması',
            'Nefes almakta zorlanıyor, hızlı nefes alıyor',
            'Konuşmakta, yemekte ya da yürümekte zorlanıyor',
            'Kaburgaların arası ya da karın nefes alırken içe çekiliyor',
          ]),
        ],
      ),
      _Card(tint: _red, children: [
        const _FieldLabel('PEF şu değerin altındaysa'),
        _NumField(
          controller: _rPef,
          suffix: 'L/dk',
          hint: pb != null ? 'öneri: ${(pb * 0.5).round()} (en iyinin %50\'si)' : 'L/dk',
          onChanged: () => setState(() => _dirty = true),
        ),
      ]),
      const Padding(
        padding: EdgeInsets.fromLTRB(2, 6, 0, 8),
        child: Text('Şimdi ne yapmalı',
            style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 18, fontWeight: FontWeight.w800, color: _red)),
      ),
      for (var i = 0; i < steps.length; i++) _StepTile(n: i + 1, title: steps[i].$1, text: steps[i].$2),
      if (d.mart)
        const _Hint('MART kullanan çocukta da mavi kurtarıcı (salbutamol) acilde güvenle kullanılabilir.'),
      const _Card(
        title: 'Hemen 112\'yi arayın, eğer…',
        titleColor: _red,
        children: [
          _Bullets([
            'Nefes almakta ya da konuşmakta çok zorlanıyorsa',
            'Dudakları ya da tırnakları morarıyorsa',
            'Kurtarıcı işe yaramıyorsa',
            'Uykulu, sersem ya da çok bitkin görünüyorsa',
          ]),
        ],
      ),
      _Card(tint: _red, children: [
        const _FieldLabel('Hekimimin atak talimatı (varsa — üstteki adımların yerine geçer)'),
        _TextArea(controller: _attack, hint: 'Hekiminizin size özel atak talimatı',
            onChanged: () => setState(() => _dirty = true)),
        const SizedBox(height: 10),
        const _FieldLabel('Acil durumda aranacak kişi'),
        TextField(
          controller: _emergency,
          onChanged: (_) => setState(() => _dirty = true),
          decoration: _dec('örn. Annesi 05xx xxx xx xx'),
        ),
      ]),
      const _Card(
        title: 'Ataktan sonra',
        children: [
          _Lead('Daha iyi görünse bile hekim kontrolü gerekir: evde geçirildiyse aynı gün, '
              'hastanede tedavi edildiyse 2 iş günü içinde. İlaçlar, inhaler/hazne tekniği ve '
              'bu plan birlikte gözden geçirilmeli. Koruyucu ilaca her gün devam edin.'),
        ],
      ),
    ];
  }

  String _unitFor(List<Medication> meds, String? id) {
    final m = meds.where((x) => x.id == id).firstOrNull;
    return deviceFor(m?.deviceType)?.unit ?? 'puf';
  }
}

InputDecoration _dec(String hint, {String? suffix}) => InputDecoration(
      isDense: true,
      hintText: hint,
      suffixText: suffix,
      filled: true,
      fillColor: AppColors.bgAlt,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
    );

// ── Parçalar ──────────────────────────────────────────────────────────────

class _Tabs extends StatelessWidget {
  const _Tabs({required this.index, required this.onChanged});
  final int index;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    const items = [('Her gün', _green), ('Kötüleşince', _amber), ('Atakta', _red)];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 8),
            Expanded(
              child: InkWell(
                onTap: () => onChanged(i),
                borderRadius: BorderRadius.circular(12),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 150),
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: i == index ? items[i].$2 : items[i].$2.withValues(alpha: 0.10),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    items[i].$1,
                    style: TextStyle(
                      fontFamily: 'PlusJakartaSans',
                      fontWeight: FontWeight.w800,
                      fontSize: 13,
                      color: i == index ? Colors.white : items[i].$2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _ZoneHeader extends StatelessWidget {
  const _ZoneHeader({required this.color, required this.icon, required this.title});
  final Color color;
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 8),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              child: Icon(icon, color: Colors.white, size: 26),
            ),
            const SizedBox(width: 12),
            Expanded(child: Text(title, style: AppTextStyles.title.copyWith(fontSize: 21))),
          ],
        ),
      );
}

class _Lead extends StatelessWidget {
  const _Lead(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Text(text, style: AppTextStyles.small.copyWith(color: AppColors.ink2, height: 1.45)),
      );
}

class _Hint extends StatelessWidget {
  const _Hint(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 4),
        child: Text(text, style: AppTextStyles.caption.copyWith(color: AppColors.ink3, height: 1.4)),
      );
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(text, style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink)),
      );
}

class _Info extends StatelessWidget {
  const _Info({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: AppColors.brandTint, borderRadius: BorderRadius.circular(12)),
        child: Row(
          children: [
            const Icon(Icons.auto_awesome_rounded, size: 18, color: AppColors.brand),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: AppTextStyles.caption.copyWith(color: AppColors.ink2))),
          ],
        ),
      );
}

class _Card extends StatelessWidget {
  const _Card({this.title, this.icon, this.iconColor, this.titleColor, this.tint, required this.children});
  final String? title;
  final IconData? icon;
  final Color? iconColor;
  final Color? titleColor;
  final Color? tint;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
      decoration: BoxDecoration(
        color: tint == null ? AppColors.card : tint!.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tint == null ? AppColors.line : tint!.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 20, color: iconColor ?? AppColors.brand),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Text(title!,
                        style: AppTextStyles.bodyBold.copyWith(color: titleColor ?? AppColors.ink, fontSize: 15)),
                  ),
                ],
              ),
            ),
          ...children,
        ],
      ),
    );
  }
}

class _Bullets extends StatelessWidget {
  const _Bullets(this.items);
  final List<String> items;
  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          for (final t in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 7, right: 8),
                    child: CircleAvatar(radius: 2.2, backgroundColor: AppColors.ink3),
                  ),
                  Expanded(child: Text(t, style: AppTextStyles.small.copyWith(color: AppColors.ink2, height: 1.4))),
                ],
              ),
            ),
        ],
      );
}

class _NumField extends StatelessWidget {
  const _NumField({required this.controller, required this.suffix, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String suffix;
  final String hint;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        keyboardType: TextInputType.number,
        inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(4)],
        onChanged: (_) => onChanged(),
        decoration: _dec(hint, suffix: suffix),
      );
}

class _TextArea extends StatelessWidget {
  const _TextArea({required this.controller, required this.hint, required this.onChanged});
  final TextEditingController controller;
  final String hint;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => TextField(
        controller: controller,
        minLines: 2,
        maxLines: 5,
        maxLength: 1000,
        onChanged: (_) => onChanged(),
        decoration: _dec(hint).copyWith(counterText: ''),
      );
}

class _StepRow extends StatelessWidget {
  const _StepRow({
    required this.label,
    required this.unit,
    required this.value,
    required this.onChanged,
    this.max = 8,
    this.allowZero = true,
  });
  final String label;
  final String unit;
  final int? value;
  final int max;
  final bool allowZero;
  final ValueChanged<int?> onChanged;

  @override
  Widget build(BuildContext context) {
    final v = value;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(child: Text(label, style: AppTextStyles.small.copyWith(color: AppColors.ink2))),
          _RoundBtn(
            icon: Icons.remove_rounded,
            onTap: v == null ? null : () => onChanged(v <= (allowZero ? 0 : 1) ? null : v - 1),
          ),
          SizedBox(
            width: 92,
            child: Text(
              v == null ? '—' : '$v $unit',
              textAlign: TextAlign.center,
              style: AppTextStyles.small.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink),
            ),
          ),
          _RoundBtn(icon: Icons.add_rounded, onTap: (v ?? 0) >= max ? null : () => onChanged((v ?? 0) + 1)),
        ],
      ),
    );
  }
}

class _RoundBtn extends StatelessWidget {
  const _RoundBtn({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) => Material(
        color: onTap == null ? AppColors.lineSoft : AppColors.brandSoft,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: SizedBox(
            width: 34,
            height: 34,
            child: Icon(icon, size: 18, color: onTap == null ? AppColors.ink4 : AppColors.brand),
          ),
        ),
      );
}

class _MedPicker extends StatelessWidget {
  const _MedPicker({
    required this.controller,
    required this.hint,
    required this.options,
    required this.onPicked,
    required this.onTyped,
  });
  final TextEditingController controller;
  final String hint;
  final List<Medication> options;
  final ValueChanged<Medication> onPicked;
  final VoidCallback onTyped;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(controller: controller, onChanged: (_) => onTyped(), decoration: _dec(hint)),
          if (options.isNotEmpty) ...[
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final m in options)
                  ActionChip(
                    label: Text(m.name, style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w700)),
                    visualDensity: VisualDensity.compact,
                    onPressed: () => onPicked(m),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _Check extends StatelessWidget {
  const _Check({required this.value, required this.text, required this.onChanged});
  final bool value;
  final String text;
  final ValueChanged<bool> onChanged;
  @override
  Widget build(BuildContext context) => InkWell(
        onTap: () => onChanged(!value),
        borderRadius: BorderRadius.circular(10),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              Icon(value ? Icons.check_box_rounded : Icons.check_box_outline_blank_rounded,
                  color: value ? AppColors.brand : AppColors.ink4, size: 22),
              const SizedBox(width: 8),
              Expanded(child: Text(text, style: AppTextStyles.small.copyWith(color: AppColors.ink2))),
            ],
          ),
        ),
      );
}

class _Alert extends StatelessWidget {
  const _Alert({required this.color, required this.title, required this.text});
  final Color color;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(children: [
              Icon(Icons.warning_amber_rounded, color: color, size: 20),
              const SizedBox(width: 6),
              Text(title, style: AppTextStyles.bodyBold.copyWith(color: color)),
            ]),
            const SizedBox(height: 6),
            Text(text, style: AppTextStyles.small.copyWith(color: AppColors.ink, height: 1.4)),
          ],
        ),
      );
}

class _StepTile extends StatelessWidget {
  const _StepTile({required this.n, required this.title, required this.text});
  final int n;
  final String title;
  final String text;
  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: _red.withValues(alpha: 0.08), borderRadius: BorderRadius.circular(14)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 13,
              backgroundColor: _red,
              child: Text('$n', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppTextStyles.bodyBold.copyWith(fontSize: 15)),
                  const SizedBox(height: 2),
                  Text(text, style: AppTextStyles.small.copyWith(color: AppColors.ink2, height: 1.4)),
                ],
              ),
            ),
          ],
        ),
      );
}

class _ZoneNow extends StatelessWidget {
  const _ZoneNow({required this.zone});
  final CurrentZone zone;
  @override
  Widget build(BuildContext context) {
    final (color, label) = switch (zone.zone) {
      'green' => (_green, 'Şu an: Her gün bölgesi'),
      'yellow' => (_amber, 'Şu an: Kötüleşme bölgesi'),
      _ => (_red, 'Şu an: Atak bölgesi'),
    };
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: color.withValues(alpha: 0.10), borderRadius: BorderRadius.circular(14)),
      child: Row(
        children: [
          Icon(Icons.speed_rounded, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '$label · son PEF ${zone.pefValue ?? '—'} L/dk (%${zone.pct?.toStringAsFixed(0) ?? '—'})',
              style: AppTextStyles.small.copyWith(color: color, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }
}

class _Sources extends StatelessWidget {
  const _Sources();
  @override
  Widget build(BuildContext context) {
    const items = [
      ('GINA 2024 — Global Strategy for Asthma Management', 'https://ginasthma.org/reports/'),
      ('Asthma + Lung UK — Çocukta astım atağı', 'https://asthmaandlung.org.uk/conditions/asthma/child/asthma-attacks'),
      ('Australian Asthma Handbook — 6–11 yaş eylem planı', 'https://www.asthmahandbook.org.au/pdf/6958'),
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Kaynaklar', style: AppTextStyles.caption.copyWith(fontWeight: FontWeight.w700, color: AppColors.ink3)),
        for (final (t, u) in items)
          InkWell(
            onTap: () => launchUrl(Uri.parse(u), mode: LaunchMode.externalApplication),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(
                children: [
                  const Icon(Icons.open_in_new_rounded, size: 12, color: AppColors.brand),
                  const SizedBox(width: 6),
                  Expanded(child: Text(t, style: AppTextStyles.caption.copyWith(color: AppColors.brand, fontSize: 11.5))),
                ],
              ),
            ),
          ),
        const SizedBox(height: 4),
        Text('Bu plan hekim önerisinin yerine geçmez.',
            style: AppTextStyles.caption.copyWith(color: AppColors.ink4, fontSize: 11)),
      ],
    );
  }
}
