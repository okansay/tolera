import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nefestal/domain/models/exercise_program.dart';
import 'package:nefestal/presentation/widgets/exercise/exercise_animation.dart';
import 'package:nefestal/presentation/widgets/exercise/kid_rig.dart';

void main() {
  test('karakter önizleme', () async {
    final out = Platform.environment['KID_OUT'];
    if (out == null) return;
    for (final look in KidLook.values) {
      for (final st in ExerciseProgram.steps) {
        final tl = st.buildTimeline();
        final seg = tl.firstWhere((s) => !s.isRest);
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec);
        const sz = Size(640, 500);
        canvas.drawRect(Offset.zero & sz, Paint()..color = Colors.white);
        ExerciseScenePainter(stepKey: st.key, segment: seg, t: 0.5, clock: 1.2, look: look)
            .paint(canvas, sz);
        final img = await rec.endRecording().toImage(640, 500);
        final png = await img.toByteData(format: ui.ImageByteFormat.png);
        File('$out/${look.name}_${st.number}.png').writeAsBytesSync(png!.buffer.asUint8List());
      }
    }
  });
}
