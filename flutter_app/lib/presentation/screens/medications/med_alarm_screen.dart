import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/notifications/notification_service.dart';
import '../../../core/platform/lock_screen.dart';
import '../../../domain/models/med_catalog.dart';
import '../../../domain/models/medication.dart';
import '../../../domain/providers/medications_provider.dart';
import '../../widgets/meds/device_icon.dart';

/// İlaç saati ekranı — bildirime / tam ekran alarma dokununca açılır.
///
/// Büyük cihaz simgesi, saat, ilaç adı ve doz; "Aldım" / "Almadım" ve
/// 5 / 15 / 30 dk erteleme. Bildirimdeki "Aldım" butonuyla gelindiyse
/// (`autoTaken`) kayıt hemen yapılır ve ekran kısa onaydan sonra kapanır.
class MedAlarmScreen extends ConsumerStatefulWidget {
  const MedAlarmScreen({super.key, required this.medId, required this.hhmm, this.autoTaken = false});

  final String medId;
  final String hhmm;
  final bool autoTaken;

  @override
  ConsumerState<MedAlarmScreen> createState() => _MedAlarmScreenState();
}

class _MedAlarmScreenState extends ConsumerState<MedAlarmScreen> {
  bool _busy = false;
  String? _done; // 'taken' | 'skipped' | 'snoozed'
  bool _autoStarted = false;

  @override
  void initState() {
    super.initState();
    LockScreen.enable();
  }

  @override
  void dispose() {
    LockScreen.disable();
    super.dispose();
  }

  DateTime get _scheduled {
    final p = widget.hhmm.split(':');
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, int.tryParse(p.first) ?? 0,
        int.tryParse(p.length > 1 ? p[1] : '0') ?? 0);
  }

  Future<void> _mark(Medication m, bool taken) async {
    setState(() => _busy = true);
    try {
      await MedicationsRepo.mark(m.id, _scheduled, taken: taken);
      await NotificationService.cancelMedNotification(m.id, widget.hhmm);
      ref.invalidate(medicationsProvider);
      ref.invalidate(todayMedLogsProvider);
      ref.invalidate(adherenceProvider);
      setState(() => _done = taken ? 'taken' : 'skipped');
      _closeSoon();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Kaydedilemedi: $e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _snooze(Medication m, int minutes) async {
    await NotificationService.cancelMedNotification(m.id, widget.hhmm);
    await NotificationService.snooze(
      medId: m.id,
      hhmm: widget.hhmm,
      minutes: minutes,
      title: m.reminderStyle == 'alarm' ? '⏰ İlaç zamanı: ${m.name}' : 'İlaç zamanı 💊',
      body: '${m.name}${m.dose != null ? ' — ${m.dose}' : ''} ($minutes dk ertelendi)',
      style: m.reminderStyle ?? 'sound',
    );
    setState(() => _done = 'snoozed');
    _closeSoon();
  }

  void _closeSoon() {
    Timer(const Duration(milliseconds: 1300), () {
      if (!mounted) return;
      if (context.canPop()) {
        context.pop();
      } else {
        context.go('/home');
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final meds = ref.watch(medicationsProvider);
    return Scaffold(
      backgroundColor: const Color(0xFF0E3A8C),
      body: SafeArea(
        child: meds.when(
          loading: () => const Center(child: CircularProgressIndicator(color: Colors.white)),
          error: (e, _) => _Message(text: 'İlaç bilgisi alınamadı.\n$e', onClose: () => context.go('/home')),
          data: (list) {
            final m = list.where((x) => x.id == widget.medId).firstOrNull;
            if (m == null) {
              return _Message(text: 'Bu ilaç artık listenizde yok.', onClose: () => context.go('/home'));
            }
            if (widget.autoTaken && !_autoStarted) {
              _autoStarted = true;
              WidgetsBinding.instance.addPostFrameCallback((_) => _mark(m, true));
            }
            return _body(m);
          },
        ),
      ),
    );
  }

  Widget _body(Medication m) {
    const white = Colors.white;
    final unit = deviceFor(m.deviceType)?.unit ?? 'doz';
    final count = m.doseCount ?? parseDose(m.dose).count;
    if (_done != null) {
      final (icon, text) = switch (_done) {
        'taken' => (Icons.check_circle_rounded, 'Kaydedildi — aferin! 👏'),
        'skipped' => (Icons.cancel_rounded, 'Alınmadı olarak kaydedildi'),
        _ => (Icons.snooze_rounded, 'Ertelendi'),
      };
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 96, color: white),
            const SizedBox(height: 16),
            Text(text, style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 20, color: white, fontWeight: FontWeight.w700)),
            if (_done == 'taken' && m.dosesRemaining != null) ...[
              const SizedBox(height: 8),
              Text('Kalan: ${(m.dosesRemaining! - (count ?? 1)).clamp(0, 9999)} $unit',
                  style: const TextStyle(fontFamily: 'PlusJakartaSans', color: Colors.white70)),
            ],
          ],
        ),
      );
    }
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      child: Column(
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: IconButton(
              onPressed: () => context.canPop() ? context.pop() : context.go('/home'),
              icon: const Icon(Icons.close_rounded, color: Colors.white70),
            ),
          ),
          const Spacer(),
          Container(
            width: 200,
            height: 200,
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.10),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: DeviceIcon(m.deviceType ?? 'tablet', size: 130, color: const Color(0xFF7FE3F0)),
          ),
          const Spacer(),
          Text(widget.hhmm,
              style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 64, color: white, fontWeight: FontWeight.w300, height: 1)),
          const SizedBox(height: 10),
          Text(m.name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 26, color: white, fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(
            [
              if (count != null) '$count $unit',
              if (deviceSummary(m.deviceType, m.spacer).isNotEmpty) deviceSummary(m.deviceType, m.spacer),
            ].join(' · '),
            style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 15, color: Colors.white70),
          ),
          if (m.spacer == 'mask' || m.spacer == 'mouthpiece') ...[
            const SizedBox(height: 4),
            const Text('Hazneyi takmayı unutmayın',
                style: TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 13, color: Colors.white60)),
          ],
          const Spacer(),
          Row(
            children: [
              Expanded(
                child: _BigButton(
                  label: 'Almadım',
                  icon: Icons.close_rounded,
                  color: const Color(0xFFE5675C),
                  onTap: _busy ? null : () => _mark(m, false),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _BigButton(
                  label: 'Aldım',
                  icon: Icons.check_rounded,
                  color: const Color(0xFF2EC27E),
                  onTap: _busy ? null : () => _mark(m, true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text('Sonra hatırlat:',
                style: TextStyle(fontFamily: 'PlusJakartaSans', color: Colors.white70, fontSize: 14)),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (final mins in const [5, 15, 30]) ...[
                if (mins != 5) const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy ? null : () => _snooze(m, mins),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: Text('$mins dk',
                        style: const TextStyle(fontFamily: 'PlusJakartaSans', fontSize: 16, fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _BigButton extends StatelessWidget {
  const _BigButton({required this.label, required this.icon, required this.color, required this.onTap});
  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: onTap == null ? color.withValues(alpha: 0.5) : color,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 18),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label,
                  style: const TextStyle(
                      fontFamily: 'PlusJakartaSans', fontSize: 20, fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(width: 8),
              Icon(icon, color: Colors.white),
            ],
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.text, required this.onClose});
  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(text, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16)),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onClose, child: const Text('Kapat', style: TextStyle(color: Colors.white))),
          ],
        ),
      ),
    );
  }
}
