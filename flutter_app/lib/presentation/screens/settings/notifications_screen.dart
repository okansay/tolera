import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../widgets/common/app_card.dart';
import '../../widgets/common/app_section_header.dart';
import '../../widgets/common/app_toggle.dart';
import '../../widgets/common/app_top_bar.dart';

/// User-facing notification settings.
///
/// Four toggles map 1:1 to recurring local schedules:
///   • Medication reminders → per-slot alarms (medication times)
///   • Daily check-in        → daily 09:00 nudge for today's tasks
///   • Akşam günlüğü         → her akşam 20:00 belirti–ilaç günlüğü
///   • Weekly AQLQ           → Sunday 10:00 quality-of-life survey
///
/// State is persisted via SharedPreferences and applied immediately by
/// [NotificationService.setPref], which schedules or cancels the matching
/// alarm. A small banner at the top steers the user to the OS settings if
/// the notification permission is missing.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  NotifPrefs? _prefs;
  bool _permissionGranted = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final prefs = await NotificationService.readPrefs();
    final status = await Permission.notification.status;
    if (!mounted) return;
    setState(() {
      _prefs = prefs;
      _permissionGranted = status.isGranted;
    });
  }

  Future<void> _set(NotifPrefKey key, bool value) async {
    final next = await NotificationService.setPref(key, value);
    if (!mounted) return;
    setState(() => _prefs = next);
  }

  @override
  Widget build(BuildContext context) {
    final p = _prefs;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            AppTopBar(title: 'Bildirimler', onBack: () => context.pop()),
            Expanded(
              child: p == null
                  ? const Center(child: CircularProgressIndicator())
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                      children: [
                        if (!_permissionGranted) _PermissionBanner(
                          onGrant: () async {
                            await NotificationService
                                .requestPermissionsInteractive();
                            await _load();
                          },
                        ),
                        const AppSectionHeader(title: 'Hatırlatmalar'),
                        AppCard(
                          padding: 4,
                          child: Column(
                            children: [
                              _Row(
                                label: 'İlaç hatırlatmaları',
                                sub: 'Tanımlı saatlerde',
                                value: p.meds,
                                onChanged: (v) =>
                                    _set(NotifPrefKey.meds, v),
                              ),
                              _Row(
                                label: 'Günlük takip',
                                sub: 'Her gün 09:00; enjeksiyon randevusu ve otoenjektör SKT uyarıları',
                                value: p.dailyCheckin,
                                onChanged: (v) =>
                                    _set(NotifPrefKey.dailyCheckin, v),
                              ),
                              _Row(
                                label: 'Akşam günlük hatırlatması',
                                sub: 'Her akşam 20:00',
                                value: p.dailyAct,
                                onChanged: (v) =>
                                    _set(NotifPrefKey.dailyAct, v),
                              ),
                              _Row(
                                label: 'Dil altı (SLIT) doz hatırlatması',
                                sub: 'Her gün ${p.exerciseTime} — doz alındıysa o gün susar',
                                value: p.exercise,
                                onChanged: (v) =>
                                    _set(NotifPrefKey.exercise, v),
                              ),
                              _Row(
                                label: 'Ölçek hatırlatmaları',
                                sub: 'Her ölçeğin kendi sıklığına göre, sırası geldiğinde 10:00',
                                value: p.weeklyAqlq,
                                onChanged: (v) =>
                                    _set(NotifPrefKey.weeklyAqlq, v),
                                last: true,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          'Bildirimleri tamamen kapatmak için cihazının '
                          'Ayarlar > Uygulamalar > AiTakip menüsünden de '
                          'iznini kaldırabilirsin.',
                          style: AppTextStyles.small,
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Shown when notification permission is not granted. One tap routes the
/// user through the OS prompt (or settings, on permanent deny).
class _PermissionBanner extends StatelessWidget {
  const _PermissionBanner({required this.onGrant});
  final VoidCallback onGrant;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 16),
      child: AppCard(
        background: AppColors.yellowSoft,
        onTap: onGrant,
        child: Row(
          children: [
            const Icon(Icons.notifications_off_rounded,
                color: AppColors.yellow, size: 28),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Bildirim izni kapalı',
                      style: AppTextStyles.bodyBold),
                  const SizedBox(height: 2),
                  Text(
                    'Açmak için dokun — izin verilmediğinde hatırlatmalar '
                    'gelmez.',
                    style: AppTextStyles.small,
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: AppColors.ink3),
          ],
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({
    required this.label,
    required this.sub,
    required this.value,
    required this.onChanged,
    this.last = false,
  });

  final String label;
  final String sub;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool last;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        border: Border(
          bottom: last
              ? BorderSide.none
              : const BorderSide(color: AppColors.lineSoft),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label,
                    style: AppTextStyles.bodyBold.copyWith(fontSize: 14)),
                Text(sub, style: AppTextStyles.caption),
              ],
            ),
          ),
          AppToggle(value: value, onChanged: onChanged),
        ],
      ),
    );
  }
}
