import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/notifications/notification_service.dart';
import '../models/med_catalog.dart';
import '../models/medication.dart';

final medicationsProvider = FutureProvider.autoDispose<List<Medication>>((ref) async {
  final r = await DioClient.instance.get(ApiConstants.medications);
  final meds = (r.data as List)
      .map((j) => Medication.fromJson(j as Map<String, dynamic>))
      .toList();

  // Side effect: keep the device's local reminders in sync with the
  // server-side med list. Re-runs on every refresh / invalidate, so
  // adding/removing a med immediately rewires its alarms. We don't await
  // this — the UI shouldn't block on scheduling.
  // ignore: discarded_futures
  NotificationService.syncMedicationReminders(
    meds
        .where((m) => m.isActive)
        .map((m) => {
              'id': m.id,
              'name': m.name,
              'dosage': m.dose ?? '',
              // Sadece gerektiğinde kullanılan ilaca saatli hatırlatma kurulmaz
              'times': m.effectiveUsage == 'as_needed' ? const <String>[] : (m.times ?? const <String>[]),
              'style': m.reminderStyle ?? 'sound',
              'low_stock': m.lowStock,
              'days_left': m.daysLeft,
              'remaining': m.dosesRemaining,
              if (frequencyFor(m.frequency).isInterval && m.startDate != null)
                'due_dates': nextDueDates(m, DateTime.now()),
            })
        .toList(),
  );

  return meds;
});

final adherenceProvider = FutureProvider.autoDispose<double>((ref) async {
  final r = await DioClient.instance.get(ApiConstants.adherence);
  return (r.data['adherence_pct'] as num).toDouble();
});

class MedicationsRepo {
  MedicationsRepo._();

  static Future<Medication> create(Map<String, dynamic> json) async {
    final r = await DioClient.instance.post(ApiConstants.medications, data: json);
    return Medication.fromJson(r.data as Map<String, dynamic>);
  }

  /// Update an existing medication. Server expects PATCH semantics — only
  /// the fields present in `json` are touched.
  ///
  /// NOTE on the URL shape: FastAPI defines this route as `/{med_id}`
  /// (no trailing slash). If we POST/PUT with a trailing slash, FastAPI
  /// 307-redirects to the no-slash version, which Dio refuses to follow
  /// while preserving the request body. So we deliberately drop the
  /// trailing slash here even though [ApiConstants.medications] has one.
  static Future<Medication> update(String id, Map<String, dynamic> json) async {
    final base = ApiConstants.medications.replaceAll(RegExp(r'/$'), '');
    final r = await DioClient.instance.put('$base/$id', data: json);
    return Medication.fromJson(r.data as Map<String, dynamic>);
  }

  /// Soft-delete: backend marks `is_active=false` so historical adherence
  /// stats stay intact. UI hides inactive meds but they remain queryable
  /// via /history endpoints.
  static Future<void> delete(String id) async {
    final base = ApiConstants.medications.replaceAll(RegExp(r'/$'), '');
    await DioClient.instance.delete('$base/$id');
  }

  static Future<void> markTaken(String id, DateTime scheduled) async {
    await DioClient.instance.post(
      '${ApiConstants.medications}$id/take',
      data: {'scheduled_time': scheduled.toIso8601String()},
    );
  }

  static Future<void> markSkipped(String id, DateTime scheduled) async {
    await DioClient.instance.post(
      '${ApiConstants.medications}$id/skip',
      data: {'scheduled_time': scheduled.toIso8601String()},
    );
  }

  /// Alarm ekranı: o doz saatini "aldım" ya da "almadım" yap (idempotent).
  static Future<Medication> mark(String id, DateTime scheduled, {required bool taken}) async {
    final r = await DioClient.instance.post(
      '${ApiConstants.medications}$id/mark',
      data: {
        'scheduled_time': scheduled.toUtc().toIso8601String(),
        'status': taken ? 'taken' : 'skipped',
      },
    );
    return Medication.fromJson(r.data as Map<String, dynamic>);
  }

  /// Kurtarıcı olarak kullanım (gerektiğinde / MART) — stoktan düşer.
  static Future<Medication> useReliever(String id, int amount) async {
    final r = await DioClient.instance.post(
      '${ApiConstants.medications}$id/use',
      data: {'amount': amount},
    );
    return Medication.fromJson(r.data as Map<String, dynamic>);
  }

  /// Yeni kutuya geçildi (kalan = kutu doz sayısı ya da verilen sayı).
  static Future<Medication> refill(String id, {int? remaining}) async {
    final r = await DioClient.instance.post(
      '${ApiConstants.medications}$id/refill',
      data: {if (remaining != null) 'doses_remaining': remaining},
    );
    return Medication.fromJson(r.data as Map<String, dynamic>);
  }

  /// Idempotent flip — server creates the log if missing, deletes it if
  /// present. Used by the dashboard's tap-to-toggle slot. Returns true
  /// when the result is "now taken", false when "now un-taken".
  static Future<bool> toggleTaken(String id, DateTime scheduled) async {
    final r = await DioClient.instance.post(
      '${ApiConstants.medications}$id/toggle',
      data: {'scheduled_time': scheduled.toIso8601String()},
    );
    return (r.data is Map && r.data['action'] == 'taken');
  }
}

/// Today's medication logs, keyed by `'$medId|$scheduledIso'`. Used by the
/// dashboard's slot strip to colour each (med × time) row green vs red
/// without per-row API calls. Refreshed whenever a slot is toggled.
final todayMedLogsProvider =
    FutureProvider.autoDispose<Set<String>>((ref) async {
  // /logs/?days=1 covers today + yesterday's tail; we filter to today's
  // local-clock calendar day on the client so timezone DST gaps don't drop
  // a slot.
  final r = await DioClient.instance.get(
    ApiConstants.medLogs,
    queryParameters: {'days': 2},
  );
  final now = DateTime.now();
  final result = <String>{};
  for (final j in r.data as List) {
    final m = j as Map<String, dynamic>;
    if (m['status'] != 'taken') continue;
    final sched = DateTime.tryParse(m['scheduled_time'] as String? ?? '');
    if (sched == null) continue;
    final local = sched.toLocal();
    if (local.year != now.year || local.month != now.month ||
        local.day != now.day) {
      continue;
    }
    final medId = m['medication_id'] as String? ?? '';
    final iso = sched.toUtc().toIso8601String();
    result.add('$medId|$iso');
  }
  return result;
});
