import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tolera/presentation/widgets/common/brand_mark.dart';

void main() {
  testWidgets('AiTakip logo yazısı çizilir', (t) async {
    final l = FontLoader('PlusJakartaSans')
      ..addFont(Future.value(ByteData.view(File('assets/fonts/PlusJakartaSans-ExtraBold.ttf').readAsBytesSync().buffer)));
    await l.load();
    t.view.physicalSize = const Size(420, 200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    final key = GlobalKey();
    await t.pumpWidget(MaterialApp(
      home: Scaffold(
        backgroundColor: const Color(0xFFFAF8F5),
        body: Center(
          child: RepaintBoundary(
            key: key,
            child: Container(
              color: const Color(0xFFFAF8F5),
              padding: const EdgeInsets.all(12),
              child: const Column(mainAxisSize: MainAxisSize.min, children: [
                BrandWordmark(size: 56),
                SizedBox(height: 10),
                BrandWordmark(size: 22),
              ]),
            ),
          ),
        ),
      ),
    ));
    for (var i = 0; i < 5; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 200)));
      await t.pump();
    }
    expect(t.takeException(), isNull);
    if (Platform.environment['SCREENSHOTS'] == '1') {
      await t.runAsync(() async {
        final b = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await b.toImage(pixelRatio: 2);
        final bytes = await img.toByteData(format: ui.ImageByteFormat.png);
        Directory('build/screens').createSync(recursive: true);
        File('build/screens/wordmark.png').writeAsBytesSync(bytes!.buffer.asUint8List());
      });
    }
  });
}
