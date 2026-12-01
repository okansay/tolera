import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../domain/references.dart';
import '../../widgets/common/citation_footer.dart';
import '../../../core/notifications/notification_service.dart';
import '../../../core/platform/lock_screen.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/med_catalog.dart';
import '../../../domain/models/medication.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../widgets/meds/device_icon.dart';
import '../../widgets/common/app_button.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_icons.dart';
import '../../widgets/common/app_pill.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_top_bar.dart';

class MedsScreen extends ConsumerWidget {
  const MedsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final medsAsync = ref.watch(medicationsProvider);
    final adherenceAsync = ref.watch(adherenceProvider);

    return SafeArea(
      child: Column(
        children: [
          AppTopBar(
            title: 'İlaçlarım',
            trailing: GestureDetector(
              onTap: () => context.push('/medications/add'),
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.brand,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: const [
                    BoxShadow(color: Color(0x4D0F766E), blurRadius: 12, offset: Offset(0, 4)),
                  ],
                ),
                child: AppIcons.plus(20, Colors.white),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Adherence card
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                        colors: [AppColors.brand, Color(0xFF2A6FDB)],
                      ),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            AppIcons.trend(14, Colors.white),
                            const SizedBox(width: 8),
                            const Text(
                              '30 GÜNLÜK ADHERANS',
                              style: TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                                letterSpacing: 0.6,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              adherenceAsync.maybeWhen(
                                data: (pct) => '%${pct.round()}',
                                orElse: () => '—',
                              ),
                              style: const TextStyle(
                                fontFamily: 'PlusJakartaSans',
                                fontSize: 44,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                                letterSpacing: -1.5,
                                height: 1,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  _AlarmPermBanner(
                    hasAlarm: (medsAsync.valueOrNull ?? const <Medication>[])
                        .any((m) => m.reminderStyle == 'alarm'),
                  ),
                  ...medsAsync.when(
                    data: (list) {
                      // "Hem düzenli hem gerektiğinde" (MART) düzenli listede görünür,
                      // kartında "Kullandım" butonu da olur.
                      final controllers = list.where((m) => m.isRegular).toList();
                      final relievers = list.where((m) => !m.isRegular).toList();
                      return [
                        if (controllers.isNotEmpty) ...[
                          AppSectionHeader(title: 'Düzenli (koruyucu) ilaçlar', actionLabel: '${controllers.length}'),
                          for (final m in controllers)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _MedListCard(med: m, color: AppColors.brand),
                            ),
                          const SizedBox(height: 10),
                        ],
                        if (relievers.isNotEmpty) ...[
                          AppSectionHeader(title: 'Gerektiğinde (rahatlatıcı)', actionLabel: '${relievers.length}'),
                          for (final m in relievers)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 10),
                              child: _MedListCard(med: m, color: const Color(0xFFD4703C)),
                            ),
                        ],
                        if (list.isEmpty) const _EmptyState(),
                      ];
                    },
                    loading: () => [const Center(child: CircularProgressIndicator())],
                    error: (e, _) => [Text('Hata: $e', style: AppTextStyles.body)],
                  ),
                  const SizedBox(height: 8),
                  GestureDetector(
                    onTap: () => context.push('/medications/add'),
                    child: Container(
                      padding: const EdgeInsets.all(18),
                      decoration: BoxDecoration(
                        border: Border.all(color: AppColors.line, width: 1.5),
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          AppIcons.plus(18, AppColors.brand),
                          const SizedBox(width: 8),
                          const Text(
                            'Yeni ilaç ekle',
                            style: TextStyle(
                              fontFamily: 'PlusJakartaSans',
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.brand,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Citations(ScreenRefs.meds),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Alarm türü hatırlatma varsa ve telefonda gerekli izinler kapalıysa
/// (Android 14+ "Tam ekran bildirimler", Android 12+ "Alarmlar ve
/// hatırlatıcılar") tek dokunuşla ayara götüren uyarı.
class _AlarmPermBanner extends StatefulWidget {
  const _AlarmPermBanner({required this.hasAlarm});
  final bool hasAlarm;

  @override
  State<_AlarmPermBanner> createState() => _AlarmPermBannerState();
}

class _AlarmPermBannerState extends State<_AlarmPermBanner> with WidgetsBindingObserver {
  bool _full = true;
  bool _exact = true;
  bool _battery = true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void didUpdateWidget(covariant _AlarmPermBanner old) {
    super.didUpdateWidget(old);
    if (widget.hasAlarm && !old.hasAlarm) _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final f = await LockScreen.canFullScreen();
    final e = await NotificationService.hasExactAlarmPermission();
    final b = await LockScreen.isIgnoringBattery();
    if (mounted) setState(() { _full = f; _exact = e; _battery = b; });
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.hasAlarm || (_full && _exact && _battery)) return const SizedBox.shrink();
    final msg = !_exact
        ? 'Alarmın ekran kapalıyken de tam saatinde çalması için "Alarmlar ve hatırlatıcılar" izni gerekli.'
        : !_full
            ? 'Tam ekran alarm için "Tam ekran bildirimler" izni kapalı. Kapalıyken alarm yalnızca bildirim olarak gelir.'
            : 'Pil tasarrufu ekran kapalıyken alarmı engelleyebilir. Açılan pencerede "İzin ver"e dokunun. '
                'Samsung\'da ayrıca: Ayarlar › Pil › Arka plan kullanım sınırları › "Uyku modundaki uygulamalar" listesinde AiTakip olmasın.';
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.yellowSoft,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Alarm izinleri eksik', style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
          const SizedBox(height: 4),
          Text(msg, style: AppTextStyles.small.copyWith(color: AppColors.ink2, height: 1.4)),
          const SizedBox(height: 10),
          AppButton(
            label: 'İzni aç',
            size: AppButtonSize.sm,
            onPressed: () async {
              if (!_exact) {
                await NotificationService.requestExactAlarmPermission();
              } else if (!_full) {
                await LockScreen.openFullScreenSettings();
              } else {
                await LockScreen.requestIgnoreBattery();
              }
            },
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState();
  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        children: [
          Text('Henüz ilaç eklenmedi', style: AppTextStyles.bodyBold),
          const SizedBox(height: 4),
          Text('Yeni ilaç ekle düğmesini kullanabilirsin.', style: AppTextStyles.small),
        ],
      ),
    );
  }
}

class _MedListCard extends ConsumerWidget {
  const _MedListCard({required this.med, required this.color});
  final Medication med;
  final Color color;

  Future<void> _use(BuildContext context, WidgetRef ref) async {
    final unit = deviceFor(med.deviceType)?.unit ?? 'doz';
    var amount = med.effectiveUsage == 'both' ? 1 : (med.doseCount ?? 2);
    final ok = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('${med.name} — kurtarıcı olarak kullandım', style: AppTextStyles.bodyBold),
                const SizedBox(height: 4),
                Text('Şimdi kaç $unit kullanıldı?', style: AppTextStyles.small),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    IconButton.filledTonal(
                      onPressed: amount > 1 ? () => setS(() => amount--) : null,
                      icon: const Icon(Icons.remove_rounded),
                    ),
                    SizedBox(
                      width: 110,
                      child: Text('$amount $unit',
                          textAlign: TextAlign.center, style: AppTextStyles.title.copyWith(fontSize: 22)),
                    ),
                    IconButton.filledTonal(
                      onPressed: amount < 20 ? () => setS(() => amount++) : null,
                      icon: const Icon(Icons.add_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Kaydet')),
              ],
            ),
          ),
        ),
      ),
    );
    if (ok != true) return;
    try {
      final m = await MedicationsRepo.useReliever(med.id, amount);
      ref.invalidate(medicationsProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(m.dosesRemaining != null
            ? 'Kaydedildi · ${m.dosesRemaining} $unit kaldı'
            : 'Kaydedildi'),
      ));
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kaydedilemedi: $e')));
      }
    }
  }

  Future<void> _refill(BuildContext context, WidgetRef ref) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yeni kutuya mı geçtiniz?'),
        content: Text('Kalan doz ${med.packSize} olarak ayarlanacak.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Evet, yeni kutu')),
        ],
      ),
    );
    if (ok != true) return;
    await MedicationsRepo.refill(med.id);
    ref.invalidate(medicationsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final usage = med.effectiveUsage;
    final typeLabel = med.type == 'biologic' ? 'Biyolojik' : usageLabel(usage);
    final form = deviceSummary(med.deviceType, med.spacer);
    final unit = deviceFor(med.deviceType)?.unit ?? 'doz';
    return AppCard(
      onTap: () => context.push('/medications/edit', extra: med),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(14),
                ),
                alignment: Alignment.center,
                child: med.deviceType != null
                    ? DeviceIcon(med.deviceType!, size: 30, color: color)
                    : AppIcons.pill(28, color),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            med.name,
                            style: AppTextStyles.subtitle.copyWith(fontSize: 16),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(Icons.edit_outlined, size: 16, color: AppColors.ink3),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        AppPill(
                          text: typeLabel,
                          background: color.withValues(alpha: 0.16),
                          color: color,
                          size: PillSize.sm,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            [if (med.dose != null && med.dose!.isNotEmpty) med.dose!, if (form.isNotEmpty) form]
                                .join(' · '),
                            style: AppTextStyles.caption,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (med.tracksStock) ...[
            const SizedBox(height: 12),
            _StockBar(med: med, unit: unit),
          ],
          if (usage != 'as_needed' && med.times != null && med.times!.isNotEmpty) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.schedule_rounded, size: 15, color: AppColors.ink3),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${frequencyLabel(med.frequency)} · ${med.times!.join(', ')}',
                    style: AppTextStyles.caption.copyWith(color: AppColors.ink2),
                  ),
                ),
                if (med.reminderStyle == 'alarm')
                  const Icon(Icons.alarm_rounded, size: 15, color: AppColors.ink3)
                else if (med.reminderStyle == 'off')
                  const Icon(Icons.notifications_off_outlined, size: 15, color: AppColors.ink4),
              ],
            ),
          ],
          if (med.isReliever || (med.tracksStock && med.lowStock)) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                if (med.isReliever)
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _use(context, ref),
                      icon: const Icon(Icons.air_rounded, size: 18),
                      label: Text(med.tracksStock && med.lowStock ? 'Kullandım' : 'Kurtarıcı olarak kullandım'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFFD4703C),
                        side: const BorderSide(color: Color(0x55D4703C)),
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ),
                if (med.isReliever && med.tracksStock && med.lowStock) const SizedBox(width: 8),
                if (med.tracksStock && med.lowStock)
                  TextButton.icon(
                    onPressed: () => _refill(context, ref),
                    icon: const Icon(Icons.autorenew_rounded, size: 18),
                    label: const Text('Yeni kutu'),
                    style: TextButton.styleFrom(foregroundColor: AppColors.brand),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _StockBar extends StatelessWidget {
  const _StockBar({required this.med, required this.unit});
  final Medication med;
  final String unit;

  @override
  Widget build(BuildContext context) {
    final rem = med.dosesRemaining ?? 0;
    final pack = (med.packSize ?? 1).clamp(1, 100000);
    final frac = (rem / pack).clamp(0.0, 1.0);
    final low = med.lowStock;
    final color = low ? AppColors.red : (frac < 0.25 ? AppColors.yellow : AppColors.green);
    final days = med.daysLeft;
    final daysText = days == null
        ? ''
        : days < 1
            ? ' · 1 günden az'
            : ' · ~${days.floor()} gün';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                low
                    ? (rem == 0 ? 'Bitti — yeni kutu gerekli' : 'Bitmek üzere: $rem $unit$daysText')
                    : 'Kalan: $rem / $pack $unit$daysText',
                style: AppTextStyles.caption.copyWith(
                  color: low ? AppColors.red : AppColors.ink2,
                  fontWeight: low ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 5),
        ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: LinearProgressIndicator(
            value: frac,
            minHeight: 6,
            backgroundColor: AppColors.lineSoft,
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ],
    );
  }
}
