import 'package:flutter_test/flutter_test.dart';
import 'package:nefestal/domain/models/exercise_safety.dart';

void main() {
  final now = DateTime(2026, 10, 13, 18);
  const noSymptoms = {'wheeze': false, 'reliever': false, 'chest_pain': false};

  test('belirti yok, yeşil, ACT kontrollü → ok', () {
    final r = evaluateSafety(
      answers: noSymptoms, pefZone: 'green', pefAt: now, actControlLevel: 'controlled',
      actAt: now.subtract(const Duration(days: 5)), now: now,
    );
    expect(r.tier, SafetyTier.ok);
    expect(r.allowsExercise, isTrue);
    expect(r.actStale, isFalse);
  });

  test('herhangi bir soruya evet → sert durdurma', () {
    for (final k in ['wheeze', 'reliever', 'chest_pain']) {
      final r = evaluateSafety(answers: {...noSymptoms, k: true}, now: now);
      expect(r.tier, SafetyTier.hard, reason: k);
      expect(r.reasons, contains('q_$k'));
      expect(r.allowsExercise, isFalse);
    }
  });

  test('bugün PEF kırmızı → sert; dünkü kırmızı → etkisiz', () {
    expect(evaluateSafety(answers: noSymptoms, pefZone: 'red', pefAt: now, now: now).tier,
        SafetyTier.hard);
    expect(
        evaluateSafety(answers: noSymptoms, pefZone: 'red',
                pefAt: now.subtract(const Duration(days: 1)), now: now)
            .tier,
        SafetyTier.ok);
  });

  test('PEF sarı ya da yakın tarihli kontrolsüz ACT → yumuşak, ebeveyn onayı gerekir', () {
    final y = evaluateSafety(answers: noSymptoms, pefZone: 'yellow', pefAt: now, now: now);
    expect(y.tier, SafetyTier.soft);
    expect(y.allowsExercise, isFalse);
    expect(y.copyWith(parentConfirmed: true).allowsExercise, isTrue);

    final a = evaluateSafety(answers: noSymptoms, actControlLevel: 'uncontrolled',
        actAt: now.subtract(const Duration(days: 10)), now: now);
    expect(a.tier, SafetyTier.soft);
    expect(a.reasons, ['act_uncontrolled']);
  });

  test('eski (≥28 gün) kontrolsüz ACT engellemez, yalnızca bilgi', () {
    final r = evaluateSafety(answers: noSymptoms, actControlLevel: 'uncontrolled',
        actAt: now.subtract(const Duration(days: 40)), now: now);
    expect(r.tier, SafetyTier.ok);
    expect(r.actStale, isTrue);
  });

  test('sert, yumuşağa baskın gelir', () {
    final r = evaluateSafety(answers: {...noSymptoms, 'wheeze': true}, pefZone: 'yellow',
        pefAt: now, now: now);
    expect(r.tier, SafetyTier.hard);
  });

  test('JSON gidiş-dönüş', () {
    final r = evaluateSafety(answers: noSymptoms, now: now).copyWith(parentConfirmed: true);
    final back = SafetyResult.fromJson(r.toJson());
    expect(back.tier, r.tier);
    expect(back.actStale, isTrue);
    expect(back.parentConfirmed, isTrue);
  });
}
