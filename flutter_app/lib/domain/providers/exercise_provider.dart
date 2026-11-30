import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/api_constants.dart';
import '../../core/network/dio_client.dart';
import '../../core/notifications/notification_service.dart';
import '../models/exercise_program.dart';
import '../models/exercise_safety.dart';

/// Yerel takvim günü anahtarı: 2026-10-13
String dayKey(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-'
    '${d.month.toString().padLeft(2, '0')}-'
    '${d.day.toString().padLeft(2, '0')}';

class StepRecord {
  const StepRecord({
    required this.step,
    required this.key,
    required this.completedAt,
    required this.durationSeconds,
  });

  final int step;
  final String key;
  final DateTime completedAt;
  final int durationSeconds;

  Map<String, dynamic> toJson() => {
        'step': step,
        'key': key,
        'completed_at': completedAt.toUtc().toIso8601String(),
        'duration_seconds': durationSeconds,
      };

  factory StepRecord.fromJson(Map<String, dynamic> j) => StepRecord(
        step: (j['step'] as num).toInt(),
        key: j['key'] as String? ?? ExerciseProgram.byNumber((j['step'] as num).toInt()).key,
        completedAt: DateTime.parse(j['completed_at'] as String).toLocal(),
        durationSeconds: (j['duration_seconds'] as num?)?.toInt() ?? 0,
      );
}

/// Bugünkü program ilerlemesi. Sıralı: `steps.length` = tamamlanan adım
/// sayısı, bir sonraki açık adım `steps.length + 1`.
class ExerciseDayProgress {
  const ExerciseDayProgress({
    required this.date,
    this.steps = const [],
    this.startedAt,
    this.synced = true,
    this.safety,
    this.loadedOnce = true,
  });

  /// Yerel kayıt okunmadan önceki ilk geçici durumda false (kilit ekranı
  /// bir an yanlış görünmesin).
  final bool loadedOnce;

  final String date;
  final List<StepRecord> steps;
  final DateTime? startedAt;
  final bool synced;

  /// Bugünkü seans öncesi güvenlik kontrolü (yoksa henüz yapılmadı).
  final SafetyResult? safety;

  /// Bugün güvenlik nedeniyle egzersiz kapalı mı.
  bool get blockedToday => safety?.tier == SafetyTier.hard;

  /// Egzersize başlamaya izin var mı (kontrol yapıldı ve geçti).
  bool get safetyPassed => safety?.allowsExercise ?? false;

  int get completed => steps.length;
  bool get isComplete => completed >= ExerciseProgram.total;

  /// Şu an yapılabilecek (kilidi açık) adım; program bittiyse null.
  int? get nextStep => isComplete ? null : completed + 1;

  bool isUnlocked(int n) => n <= completed + 1;
  bool isDone(int n) => n <= completed;

  int get totalSeconds => steps.fold(0, (a, s) => a + s.durationSeconds);

  ExerciseDayProgress copyWith({
    List<StepRecord>? steps,
    DateTime? startedAt,
    bool? synced,
    SafetyResult? safety,
  }) =>
      ExerciseDayProgress(
        date: date,
        steps: steps ?? this.steps,
        startedAt: startedAt ?? this.startedAt,
        synced: synced ?? this.synced,
        safety: safety ?? this.safety,
      );

  Map<String, dynamic> toJson() => {
        'date': date,
        'steps': steps.map((s) => s.toJson()).toList(),
        'started_at': startedAt?.toUtc().toIso8601String(),
        'synced': synced,
        if (safety != null) 'safety': safety!.toJson(),
      };

  factory ExerciseDayProgress.fromJson(Map<String, dynamic> j) =>
      ExerciseDayProgress(
        date: j['date'] as String,
        steps: ((j['steps'] as List?) ?? const [])
            .map((e) => StepRecord.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        startedAt: j['started_at'] == null
            ? null
            : DateTime.parse(j['started_at'] as String).toLocal(),
        synced: j['synced'] as bool? ?? true,
        safety: j['safety'] == null
            ? null
            : SafetyResult.fromJson(Map<String, dynamic>.from(j['safety'] as Map)),
      );
}

/// Yerel kalıcılık — ilerleme cihazda tutulur, böylece internet yokken de
/// kilit/sıra doğru çalışır. Senkronize edilmemiş günler sonraki açılışta
/// sunucuya gönderilir.
class ExerciseProgressStore {
  ExerciseProgressStore._();

  static const _prefix = 'exercise.day.';

  static Future<ExerciseDayProgress> load(String date) async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('$_prefix$date');
    if (raw == null) return ExerciseDayProgress(date: date);
    try {
      return ExerciseDayProgress.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      return ExerciseDayProgress(date: date);
    }
  }

  static Future<void> save(ExerciseDayProgress d) async {
    final p = await SharedPreferences.getInstance();
    await p.setString('$_prefix${d.date}', jsonEncode(d.toJson()));
  }

  /// Bildirim planlayıcı için: bugün program bitti mi?
  static Future<bool> isTodayComplete() async =>
      (await load(dayKey(DateTime.now()))).isComplete;

  /// Son 8 gün içinde sunucuya gitmemiş kayıtlar (sunucu 7 güne kadar
  /// geriye kabul eder).
  static Future<List<ExerciseDayProgress>> unsynced() async {
    final out = <ExerciseDayProgress>[];
    final now = DateTime.now();
    for (var i = 0; i < 8; i++) {
      final d = await load(dayKey(now.subtract(Duration(days: i))));
      if (!d.synced && (d.steps.isNotEmpty || d.safety != null)) out.add(d);
    }
    return out;
  }

  static const consentKey = 'exercise.consent_at';

  static Future<void> clearConsent() async {
    try {
      final p = await SharedPreferences.getInstance();
      await p.remove(consentKey);
    } catch (_) {}
  }

  /// Çıkışta başka kullanıcının ilerlemesi görünmesin.
  static Future<void> clearAll() async {
    final p = await SharedPreferences.getInstance();
    for (final k in p.getKeys().where((k) => k.startsWith(_prefix)).toList()) {
      await p.remove(k);
    }
  }
}

class ExerciseRepo {
  ExerciseRepo._();

  static Future<bool> push(ExerciseDayProgress d) async {
    try {
      await DioClient.instance.put(
        '${ApiConstants.exerciseSessions}/${d.date}',
        data: {
          'step_log': d.steps.map((s) => s.toJson()).toList(),
          if (d.startedAt != null)
            'started_at': d.startedAt!.toUtc().toIso8601String(),
          'program_version': ExerciseProgram.version,
          if (d.safety != null) 'safety_check': d.safety!.toJson(),
        },
      );
      return true;
    } catch (e) {
      if (kDebugMode) debugPrint('exercise push failed: $e');
      return false;
    }
  }

  /// Sunucudaki bugünkü kayıt (başka cihazda yapılmış olabilir).
  static Future<List<StepRecord>?> fetchDay(String date) async {
    try {
      final r = await DioClient.instance.get(
        ApiConstants.exerciseSessions,
        queryParameters: {'days': 2},
      );
      for (final row in (r.data as List)) {
        final m = Map<String, dynamic>.from(row as Map);
        if (m['session_date'] == date) {
          return ((m['step_log'] as List?) ?? const [])
              .map((e) => StepRecord.fromJson(Map<String, dynamic>.from(e as Map)))
              .toList();
        }
      }
      return const [];
    } catch (_) {
      return null;
    }
  }

  static Future<ExerciseStats?> stats(int days) async {
    try {
      final r = await DioClient.instance.get(
        ApiConstants.exerciseStats,
        queryParameters: {'days': days},
      );
      return ExerciseStats.fromJson(Map<String, dynamic>.from(r.data as Map));
    } catch (e) {
      if (kDebugMode) debugPrint('exercise stats failed: $e');
      return null;
    }
  }
}

class ExerciseTodayNotifier extends StateNotifier<ExerciseDayProgress> {
  ExerciseTodayNotifier()
      : super(ExerciseDayProgress(date: dayKey(DateTime.now()), loadedOnce: false)) {
    refresh();
  }

  bool _loaded = false;
  bool get loaded => _loaded;

  /// Yerel kaydı yükle, gün değiştiyse sıfırla, sunucuyla birleştir,
  /// bekleyen kayıtları gönder.
  Future<void> refresh() async {
    final today = dayKey(DateTime.now());
    var local = await ExerciseProgressStore.load(today);
    if (mounted) state = local;
    _loaded = true;

    // Bekleyen günleri gönder
    for (final d in await ExerciseProgressStore.unsynced()) {
      if (await ExerciseRepo.push(d)) {
        await ExerciseProgressStore.save(d.copyWith(synced: true));
        if (d.date == today) local = local.copyWith(synced: true);
      }
    }

    // Başka cihazda daha ileri gidilmişse onu al
    final remote = await ExerciseRepo.fetchDay(today);
    if (remote != null && remote.length > local.steps.length) {
      local = local.copyWith(steps: remote, synced: true);
      await ExerciseProgressStore.save(local);
    }
    if (mounted) state = local;
  }

  /// Seans öncesi güvenlik kontrolünün sonucunu kaydet (yerel + sunucu).
  Future<void> recordSafety(SafetyResult r) async {
    final today = dayKey(DateTime.now());
    if (state.date != today) state = ExerciseDayProgress(date: today);
    final next = state.copyWith(safety: r, synced: false);
    state = next;
    await ExerciseProgressStore.save(next);
    if (await ExerciseRepo.push(next)) {
      final synced = next.copyWith(synced: true);
      await ExerciseProgressStore.save(synced);
      if (mounted) state = synced;
    }
  }

  void markStarted() {
    if (state.startedAt != null) return;
    state = state.copyWith(startedAt: DateTime.now());
    ExerciseProgressStore.save(state);
  }

  /// Adım tamamlandı. Sıra dışı çağrılar yok sayılır — kilit kuralı
  /// burada da uygulanır (ekran atlansa bile veri sıralı kalır).
  Future<void> completeStep(int number, int durationSeconds) async {
    final today = dayKey(DateTime.now());
    if (state.date != today) {
      // Gece yarısı geçti: yeni gün, yeni program
      state = ExerciseDayProgress(date: today);
    }
    if (number != state.completed + 1) return;
    final step = ExerciseProgram.byNumber(number);
    final next = state.copyWith(
      steps: [
        ...state.steps,
        StepRecord(
          step: number,
          key: step.key,
          completedAt: DateTime.now(),
          durationSeconds: durationSeconds,
        ),
      ],
      startedAt: state.startedAt ?? DateTime.now(),
      synced: false,
    );
    state = next;
    await ExerciseProgressStore.save(next);

    if (next.isComplete) {
      // Bugünkü hatırlatmayı iptal et, yarından itibaren yeniden kur.
      // ignore: discarded_futures
      NotificationService.rescheduleExerciseReminders(todayComplete: true);
    }

    final ok = await ExerciseRepo.push(next);
    if (ok) {
      final synced = next.copyWith(synced: true);
      await ExerciseProgressStore.save(synced);
      if (mounted && state.completed == synced.completed) state = synced;
    }
  }
}

final exerciseTodayProvider =
    StateNotifierProvider.autoDispose<ExerciseTodayNotifier, ExerciseDayProgress>(
  (ref) => ExerciseTodayNotifier(),
);

// ── Rapor / istatistik ────────────────────────────────────────────────

class ExerciseDayStat {
  const ExerciseDayStat({
    required this.date,
    required this.stepsCompleted,
    required this.totalSteps,
    required this.status,
  });

  final DateTime date;
  final int stepsCompleted;
  final int totalSteps;

  /// complete | partial | missed | blocked | pending | untracked
  final String status;

  factory ExerciseDayStat.fromJson(Map<String, dynamic> j) => ExerciseDayStat(
        date: DateTime.parse(j['date'] as String),
        stepsCompleted: (j['steps_completed'] as num).toInt(),
        totalSteps: (j['total_steps'] as num).toInt(),
        status: j['status'] as String,
      );
}

class ExerciseStats {
  const ExerciseStats({
    required this.periodDays,
    required this.daysComplete,
    required this.daysPartial,
    required this.daysMissed,
    this.daysBlocked = 0,
    required this.adherencePct,
    required this.currentStreak,
    required this.longestStreak,
    required this.totalMinutes,
    required this.days,
    this.lastCompleteDate,
  });

  final int periodDays;
  final int daysComplete;
  final int daysPartial;
  final int daysMissed;
  final int daysBlocked;
  final double adherencePct;
  final int currentStreak;
  final int longestStreak;
  final int totalMinutes;
  final DateTime? lastCompleteDate;
  final List<ExerciseDayStat> days;

  factory ExerciseStats.fromJson(Map<String, dynamic> j) => ExerciseStats(
        periodDays: (j['period_days'] as num).toInt(),
        daysComplete: (j['days_complete'] as num).toInt(),
        daysPartial: (j['days_partial'] as num).toInt(),
        daysMissed: (j['days_missed'] as num).toInt(),
        daysBlocked: (j['days_blocked'] as num?)?.toInt() ?? 0,
        adherencePct: (j['adherence_pct'] as num).toDouble(),
        currentStreak: (j['current_streak'] as num).toInt(),
        longestStreak: (j['longest_streak'] as num).toInt(),
        totalMinutes: (j['total_minutes'] as num).toInt(),
        lastCompleteDate: j['last_complete_date'] == null
            ? null
            : DateTime.parse(j['last_complete_date'] as String),
        days: ((j['days'] as List?) ?? const [])
            .map((e) => ExerciseDayStat.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
      );
}

final exerciseStatsProvider =
    FutureProvider.autoDispose.family<ExerciseStats?, int>((ref, days) async {
  // Bugünkü ilerleme değişince rapor da tazelensin
  ref.watch(exerciseTodayProvider.select((s) => s.completed));
  return ExerciseRepo.stats(days);
});
