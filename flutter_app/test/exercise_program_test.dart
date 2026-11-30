import 'package:flutter_test/flutter_test.dart';
import 'package:nefestal/domain/models/exercise_program.dart';
import 'package:nefestal/domain/providers/exercise_provider.dart';

void main() {
  test('program 7 adım, backend ile aynı sıra ve anahtarlar', () {
    expect(ExerciseProgram.steps.map((s) => s.key).toList(), [
      'pursed_lip_control',
      'pursed_lip_diaphragmatic',
      'acbt',
      'lower_thoracic_expansion',
      'wall_pectoral_stretch',
      'sit_to_stand',
      'bottle_shoulder_biceps',
    ]);
    for (var i = 0; i < ExerciseProgram.total; i++) {
      expect(ExerciseProgram.steps[i].number, i + 1);
    }
  });

  test('1. egzersiz tam 3 dakika kesintisiz', () {
    final tl = ExerciseProgram.byNumber(1).buildTimeline();
    expect(tl.last.end, 180);
    expect(tl.where((s) => s.isRest), isEmpty);
  });

  test('set/tekrar sayıları infografikle uyumlu', () {
    int reps(int n) {
      final st = ExerciseProgram.byNumber(n);
      return st
          .buildTimeline()
          .where((s) => !s.isRest && s.phaseIndex == 0)
          .length;
    }

    expect(reps(2), 10);
    expect(reps(3), 10);
    expect(reps(4), 10);
    expect(reps(5), 10);
    expect(reps(6), 10); // 2 set × 5
    expect(reps(7), 10); // 2 set × 5
    // setler arasında tek dinlenme
    expect(ExerciseProgram.byNumber(6).buildTimeline().where((s) => s.isRest).length, 1);
  });

  test('sıralı kilit: bir sonraki adım ancak öncekiler bitince açılır', () {
    StepRecord rec(int n) => StepRecord(
          step: n,
          key: ExerciseProgram.byNumber(n).key,
          completedAt: DateTime(2026, 10, 13, 18),
          durationSeconds: 60,
        );
    var p = const ExerciseDayProgress(date: '2026-10-13');
    expect(p.nextStep, 1);
    expect(p.isUnlocked(1), isTrue);
    expect(p.isUnlocked(2), isFalse);

    p = p.copyWith(steps: [rec(1), rec(2)]);
    expect(p.nextStep, 3);
    expect(p.isUnlocked(3), isTrue);
    expect(p.isUnlocked(4), isFalse);
    expect(p.isDone(2), isTrue);

    p = p.copyWith(steps: [for (var i = 1; i <= 7; i++) rec(i)]);
    expect(p.isComplete, isTrue);
    expect(p.nextStep, isNull);
  });

  test('ilerleme JSON gidiş-dönüşü', () {
    final p = ExerciseDayProgress(
      date: '2026-10-13',
      steps: [
        StepRecord(
          step: 1,
          key: 'pursed_lip_control',
          completedAt: DateTime.utc(2026, 10, 13, 15),
          durationSeconds: 180,
        ),
      ],
      synced: false,
    );
    final back = ExerciseDayProgress.fromJson(p.toJson());
    expect(back.completed, 1);
    expect(back.synced, isFalse);
    expect(back.steps.first.durationSeconds, 180);
  });

  test('dayKey sıfır dolgulu yerel tarih', () {
    expect(dayKey(DateTime(2026, 3, 7, 23, 59)), '2026-03-07');
  });
}
