// Smoke test — verify the app shell builds without crashing.
// Screen-level golden tests come in a later phase.

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nefestal/app.dart';

void main() {
  testWidgets('App boots without throwing', (tester) async {
    await tester.pumpWidget(const ProviderScope(child: NefesAlApp()));
    // First frame is the splash screen — let it settle without forcing
    // navigation (router redirect needs a backend, which the test env lacks).
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
  });
}
