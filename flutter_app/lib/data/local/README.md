# Local DB & Offline Sync

This directory holds the [Drift](https://drift.simonbinder.eu/) SQLite layer
plus the offline-first sync queue.

## Quickstart

After modifying `tables.dart` or `database.dart`, regenerate the part files:

```bash
cd flutter_app
dart run build_runner build --delete-conflicting-outputs
```

This creates `database.g.dart` (gitignored — `.gitignore` already excludes
`*.g.dart`).

## Files

| File | Purpose |
|---|---|
| `tables.dart` | Drift schema: `CachedMedications`, `PendingSymptoms`, `PendingActScores`, `PendingPeakFlow`, `SyncQueue` |
| `database.dart` | `AppDatabase` singleton, opens `~/Documents/nefestal.sqlite` on mobile, in-memory on web |
| `sync_service.dart` | `SyncService.instance` listens to `connectivity_plus`; drains the queue on online events. Conflict policy: **server-wins** |

## Offline flow

1. User taps "Save" on the symptom entry screen
2. Repo calls `SyncService.instance.queueIfOffline(...)`
3. If online → `POST /api/v1/symptoms/` and we're done
4. If offline → row inserted into `pending_symptoms` + `sync_queue`
5. `connectivity_plus` fires "online" event later
6. `SyncService.drain()` walks the queue, pushes each row, deletes on success
7. After 5 failed attempts an entry is dropped and `lastError` is logged

## Web

Drift on web requires `sql.js` + a service worker setup. We ship an in-memory
fallback for web builds — sync queue still works during a session but doesn't
persist across reloads. Persistence is a future-work item for the web target.
