import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nefestal/domain/legal/consent_texts.dart';
import 'package:nefestal/presentation/widgets/common/app_button.dart';
import 'package:nefestal/presentation/widgets/common/consent_reader.dart';

void main() {
  testWidgets('kabul düğmesi metin sonuna kadar okunmadan çalışmaz', (t) async {
    t.view.physicalSize = const Size(400, 700);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    bool? result;
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () async => result = await openConsentReader(ctx, kvkkDoc),
          child: const Text('aç'),
        ),
      ),
    ));
    await t.tap(find.text('aç'));
    await t.pumpAndSettle();
    AppButton btn() => t.widget<AppButton>(find.byType(AppButton));
    expect(btn().onPressed, isNull);
    expect(find.text('Onaylamak için metni sonuna kadar okuyun'), findsOneWidget);

    await t.drag(find.byType(SingleChildScrollView), const Offset(0, -20000));
    await t.pumpAndSettle();
    expect(btn().onPressed, isNotNull);
    await t.tap(find.text(kvkkDoc.acceptLabel));
    await t.pumpAndSettle();
    expect(result, isTrue);
  });
}
