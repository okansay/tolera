import 'package:drift/drift.dart';

/// Local cache of medications fetched from the server. Keyed by remote UUID.
class CachedMedications extends Table {
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get type => text()();
  TextColumn get deviceType => text().nullable()();
  TextColumn get dose => text().nullable()();
  TextColumn get frequency => text().nullable()();
  TextColumn get timesJson => text().nullable()();   // JSON-encoded list
  DateTimeColumn get cachedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Symptoms recorded while offline. Drained to /api/v1/symptoms when online.
class PendingSymptoms extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get cough => integer().withDefault(const Constant(0))();
  IntColumn get wheeze => integer().withDefault(const Constant(0))();
  IntColumn get dyspnea => integer().withDefault(const Constant(0))();
  IntColumn get chestTightness => integer().withDefault(const Constant(0))();
  BoolColumn get nocturnal => boolean().withDefault(const Constant(false))();
  IntColumn get nocturnalCount => integer().withDefault(const Constant(0))();
  TextColumn get triggersJson => text().nullable()();
  BoolColumn get relieverUsed => boolean().withDefault(const Constant(false))();
  IntColumn get relieverPuffs => integer().nullable()();
  IntColumn get overallFeeling => integer().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get recordedAt => dateTime()();
}

/// ACT scores submitted offline.
class PendingActScores extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get q1 => integer()();
  IntColumn get q2 => integer()();
  IntColumn get q3 => integer()();
  IntColumn get q4 => integer()();
  IntColumn get q5 => integer()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get scoredAt => dateTime()();
}

/// Peak Flow measurements taken offline.
class PendingPeakFlow extends Table {
  IntColumn get id => integer().autoIncrement()();
  IntColumn get pefValue => integer()();
  TextColumn get session => text().nullable()();
  IntColumn get personalBest => integer().nullable()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get measuredAt => dateTime()();
}

/// FIFO queue tracking what needs to be sent to the server. Each row points to
/// a row in one of the Pending* tables above. Server-wins conflict resolution:
/// once an entry is POSTed successfully, the local pending row is deleted.
class SyncQueue extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get kind => text()();         // 'symptom' | 'act' | 'peakflow'
  IntColumn get pendingId => integer()();  // FK into the kind's pending table
  IntColumn get attempts => integer().withDefault(const Constant(0))();
  TextColumn get lastError => text().nullable()();
  DateTimeColumn get queuedAt => dateTime()();
}
