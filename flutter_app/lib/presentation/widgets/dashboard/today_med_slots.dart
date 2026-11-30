import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../domain/models/med_catalog.dart';
import '../../../domain/models/medication.dart';
import '../../../domain/providers/medications_provider.dart';
import '../common/app_card.dart';

/// One row per (medication × scheduled time) for today.
///
/// **Behaviour**
/// * Untaken slots are red — drug name + time + a "Aldım" pill.
/// * Tapped slots flip green and the pill becomes a check (✓ Alındı).
/// * Tapping a green slot flips it back to red (undo) — this is the
///   "yanlışlıkla tıkladıysan tekrar tıkla" safety the user asked for.
/// * Each (med, time) maps to a stable scheduled_time today; the backend's
///   `/toggle` endpoint creates or deletes the log accordingly.
///
/// All state lives server-side via [todayMedLogsProvider]; this widget
/// just renders + refreshes that provider after each toggle.
class TodayMedSlots extends ConsumerWidget {
  const TodayMedSlots({super.key, required this.meds});

  final List<Medication> meds;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final logs = ref.watch(todayMedLogsProvider);
    final slots = _flattenSlots(meds);

    if (slots.isEmpty) {
      return AppCard(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Text(
            'Bugün için zamanlanmış ilaç yok',
            style: AppTextStyles.small,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }

    return Column(
      children: [
        for (final s in slots)
          Builder(builder: (ctx) {
            final isTaken = logs.maybeWhen(
              data: (set) => set.contains(s.key),
              orElse: () => false,
            );
            return Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _SlotRow(
                slot: s,
                isTaken: isTaken,
                onToggle: () =>
                    _toggle(ref, s, ctx, currentlyTaken: isTaken),
              ),
            );
          }),
      ],
    );
  }

  Future<void> _toggle(
    WidgetRef ref,
    _Slot s,
    BuildContext context, {
    required bool currentlyTaken,
  }) async {
    // If the user is trying to mark a *future* slot as taken (the dose
    // hasn't actually rolled around yet), confirm — the most common cause
    // of this is a fat-finger tap on the wrong row, not "I already took
    // tomorrow's morning dose tonight." Untaking and re-toggling already-
    // green slots are always allowed without prompts.
    final now = DateTime.now();
    final scheduledLocal = s.scheduledUtc.toLocal();
    final futureSlot = scheduledLocal.isAfter(now);
    if (!currentlyTaken && futureSlot) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Saati gelmedi'),
          content: Text(
            '${s.name} için sıradaki doz saati ${s.timeLabel}. '
            'Şimdi “alındı” olarak işaretlemek istediğine emin misin?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Vazgeç'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              style: TextButton.styleFrom(foregroundColor: AppColors.green),
              child: const Text('Evet, aldım'),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }

    try {
      final nowTaken = await MedicationsRepo.toggleTaken(s.medId, s.scheduledUtc);
      ref.invalidate(todayMedLogsProvider);
      ref.invalidate(adherenceProvider);
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          duration: const Duration(seconds: 2),
          backgroundColor: nowTaken ? AppColors.green : AppColors.ink2,
          content: Text(
            nowTaken
                ? '${s.name} ${s.timeLabel} → alındı ✓'
                : '${s.name} ${s.timeLabel} → geri alındı',
          ),
        ),
      );
    } catch (e) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kaydedilemedi: $e')),
      );
    }
  }

  /// Expand `meds` into a flat list of (med × time-slot) entries for today,
  /// sorted by clock time. Skips meds without scheduled times (e.g.
  /// "as-needed" relievers — they're not surfaced on the dashboard).
  static List<_Slot> _flattenSlots(List<Medication> meds) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final out = <_Slot>[];
    for (final m in meds) {
      // Haftalık / 2-4 haftalık ilaçlar yalnızca doz günlerinde görünür.
      if (!isDueOn(m, today)) continue;
      final times = m.times ?? const <String>[];
      for (final t in times) {
        final parts = t.split(':');
        if (parts.length < 2) continue;
        final h = int.tryParse(parts[0]);
        final mi = int.tryParse(parts[1]);
        if (h == null || mi == null) continue;
        final sched = DateTime(today.year, today.month, today.day, h, mi);
        out.add(_Slot(
          medId: m.id,
          name: m.name,
          dose: m.dose ?? '',
          deviceType: m.deviceType == null ? null : deviceSummary(m.deviceType, m.spacer),
          timeLabel:
              '${h.toString().padLeft(2, '0')}:${mi.toString().padLeft(2, '0')}',
          scheduledUtc: sched.toUtc(),
        ));
      }
    }
    out.sort((a, b) => a.timeLabel.compareTo(b.timeLabel));
    return out;
  }
}

class _Slot {
  _Slot({
    required this.medId,
    required this.name,
    required this.dose,
    required this.deviceType,
    required this.timeLabel,
    required this.scheduledUtc,
  });

  final String medId;
  final String name;
  final String dose;
  final String? deviceType;
  final String timeLabel;
  final DateTime scheduledUtc;

  /// Stable cache key matching the format used by [todayMedLogsProvider].
  String get key => '$medId|${scheduledUtc.toIso8601String()}';
}

class _SlotRow extends StatelessWidget {
  const _SlotRow({
    required this.slot,
    required this.isTaken,
    required this.onToggle,
  });

  final _Slot slot;
  final bool isTaken;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    // Two visual states share the same row geometry so the strip doesn't
    // jiggle when toggled.
    final bg = isTaken ? AppColors.greenSoft : AppColors.redSoft;
    final fg = isTaken ? AppColors.green : AppColors.red;
    final borderColor = isTaken ? AppColors.green : AppColors.red;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onToggle,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: borderColor.withValues(alpha: 0.35)),
          ),
          child: Row(
            children: [
              // Status dot — instant visual cue at the leading edge.
              AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: fg,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      slot.name,
                      style: AppTextStyles.bodyBold.copyWith(fontSize: 15),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      [
                        slot.timeLabel,
                        if (slot.dose.isNotEmpty) slot.dose,
                        if (slot.deviceType != null) slot.deviceType!,
                      ].join(' · '),
                      style: AppTextStyles.caption.copyWith(color: AppColors.ink2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              _ActionPill(taken: isTaken),
            ],
          ),
        ),
      ),
    );
  }
}

class _ActionPill extends StatelessWidget {
  const _ActionPill({required this.taken});
  final bool taken;

  @override
  Widget build(BuildContext context) {
    final bg = taken ? AppColors.green : Colors.white;
    final fg = taken ? Colors.white : AppColors.red;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(
          color: taken ? AppColors.green : AppColors.red,
          width: 1.4,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            taken ? Icons.check_rounded : Icons.add_rounded,
            size: 14,
            color: fg,
          ),
          const SizedBox(width: 4),
          Text(
            taken ? 'Alındı' : 'Aldım',
            style: TextStyle(
              fontFamily: 'PlusJakartaSans',
              fontSize: 12.5,
              fontWeight: FontWeight.w800,
              color: fg,
            ),
          ),
        ],
      ),
    );
  }
}
