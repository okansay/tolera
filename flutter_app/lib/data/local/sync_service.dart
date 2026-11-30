import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import 'database.dart';

/// Drains the local sync queue when the device comes online.
///
/// Conflict resolution: server-wins. If the API rejects a payload (e.g. bad
/// data), we still mark the entry as "tried"; after 5 failed attempts the
/// entry is dropped and an error is logged. We never overwrite remote data
/// just because we have a local copy.
class SyncService {
  SyncService._();
  static final SyncService instance = SyncService._();

  StreamSubscription<List<ConnectivityResult>>? _sub;
  bool _running = false;

  void start() {
    _sub ??= Connectivity().onConnectivityChanged.listen((results) {
      final online = results.any((r) =>
          r == ConnectivityResult.wifi ||
          r == ConnectivityResult.mobile ||
          r == ConnectivityResult.ethernet);
      if (online) {
        // ignore: discarded_futures
        drain();
      }
    });
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }

  Future<void> drain() async {
    if (_running) return;
    _running = true;
    try {
      final db = AppDatabase.instance;
      final queue = await db.select(db.syncQueue).get();
      for (final entry in queue) {
        try {
          await _push(entry, db);
          await (db.delete(db.syncQueue)..where((t) => t.id.equals(entry.id))).go();
        } catch (e) {
          if (kDebugMode) {
            debugPrint('Sync failed for ${entry.kind}#${entry.pendingId}: $e');
          }
          await (db.update(db.syncQueue)..where((t) => t.id.equals(entry.id)))
              .write(SyncQueueCompanion(
            attempts: Value(entry.attempts + 1),
            lastError: Value(e.toString()),
          ));
          if (entry.attempts + 1 >= 5) {
            await (db.delete(db.syncQueue)..where((t) => t.id.equals(entry.id))).go();
          }
        }
      }
    } finally {
      _running = false;
    }
  }

  Future<void> _push(SyncQueueData entry, AppDatabase db) async {
    switch (entry.kind) {
      case 'symptom':
        final row = await (db.select(db.pendingSymptoms)
              ..where((t) => t.id.equals(entry.pendingId)))
            .getSingle();
        await DioClient.instance.post(ApiConstants.symptoms, data: {
          'cough': row.cough,
          'wheeze': row.wheeze,
          'dyspnea': row.dyspnea,
          'chest_tightness': row.chestTightness,
          'nocturnal': row.nocturnal,
          'nocturnal_count': row.nocturnalCount,
          if (row.triggersJson != null) 'triggers': jsonDecode(row.triggersJson!),
          'reliever_used': row.relieverUsed,
          if (row.relieverPuffs != null) 'reliever_puffs': row.relieverPuffs,
          if (row.overallFeeling != null) 'overall_feeling': row.overallFeeling,
          if (row.notes != null) 'notes': row.notes,
        });
        await (db.delete(db.pendingSymptoms)..where((t) => t.id.equals(row.id))).go();
        break;

      case 'act':
        final row = await (db.select(db.pendingActScores)
              ..where((t) => t.id.equals(entry.pendingId)))
            .getSingle();
        await DioClient.instance.post(ApiConstants.submitAct, data: {
          'q1': row.q1, 'q2': row.q2, 'q3': row.q3, 'q4': row.q4, 'q5': row.q5,
          if (row.notes != null) 'notes': row.notes,
        });
        await (db.delete(db.pendingActScores)..where((t) => t.id.equals(row.id))).go();
        break;

      case 'peakflow':
        final row = await (db.select(db.pendingPeakFlow)
              ..where((t) => t.id.equals(entry.pendingId)))
            .getSingle();
        await DioClient.instance.post(ApiConstants.peakflow, data: {
          'pef_value': row.pefValue,
          if (row.session != null) 'session': row.session,
          if (row.personalBest != null) 'personal_best': row.personalBest,
          if (row.notes != null) 'notes': row.notes,
        });
        await (db.delete(db.pendingPeakFlow)..where((t) => t.id.equals(row.id))).go();
        break;
    }
  }

  /// Helper used by repos that want to write offline-first.
  /// Returns true if the entry was queued (offline path) and false if pushed
  /// directly to the API.
  Future<bool> queueIfOffline(
    String kind,
    Future<void> Function() onlinePush,
    Future<int> Function(AppDatabase db) localInsert,
  ) async {
    final connectivity = await Connectivity().checkConnectivity();
    final online = connectivity.any((r) =>
        r == ConnectivityResult.wifi ||
        r == ConnectivityResult.mobile ||
        r == ConnectivityResult.ethernet);
    if (online) {
      try {
        await onlinePush();
        return false;
      } catch (_) {
        // fall through to offline queue
      }
    }
    final db = AppDatabase.instance;
    final pendingId = await localInsert(db);
    await db.into(db.syncQueue).insert(SyncQueueCompanion.insert(
          kind: kind,
          pendingId: pendingId,
          queuedAt: DateTime.now(),
        ));
    return true;
  }
}
