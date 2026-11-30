import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import 'tables.dart';

part 'database.g.dart';

/// Local SQLite via Drift. Used for:
///   1) Offline cache (medications, latest scores)
///   2) Pending sync queue (entries created while offline)
///
/// Web builds use an in-memory fallback — persistent web storage requires
/// `sql.js` + service worker setup, deferred to a later phase.
@DriftDatabase(tables: [
  CachedMedications,
  PendingSymptoms,
  PendingActScores,
  PendingPeakFlow,
  SyncQueue,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase() : super(_openConnection());

  @override
  int get schemaVersion => 1;

  static AppDatabase? _instance;
  static AppDatabase get instance => _instance ??= AppDatabase();
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    if (kIsWeb) {
      return NativeDatabase.memory();
    }
    final dir = await getApplicationDocumentsDirectory();
    final file = File(p.join(dir.path, 'nefestal.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
