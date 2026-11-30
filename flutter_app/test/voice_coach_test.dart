import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:nefestal/core/platform/voice_coach.dart';
import 'package:nefestal/domain/models/exercise_program.dart';

void main() {
  test('her yönergenin kayıtlı sesi var', () {
    final cues = <String>{
      for (final st in ExerciseProgram.steps)
        for (final seg in st.buildTimeline()) seg.phase.cue,
    };
    final missing = cues.where((c) => !VoiceCoach.clips.containsKey(c)).toList();
    expect(missing, isEmpty, reason: 'Sesi olmayan yönergeler: $missing');
    for (final f in [...VoiceCoach.clips.values, VoiceCoach.doneClip]) {
      expect(File('assets/voice/$f.mp3').existsSync(), isTrue, reason: f);
    }
  });
}
