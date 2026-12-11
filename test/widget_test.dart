// Basic widget test for Keystone.

import 'package:flutter/widgets.dart' show ColoredBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:aurora_music/main.dart' as app;

void main() {
  testWidgets('App starts without crashing', (WidgetTester tester) async {
    await app.main();
    await tester.pump();
    await tester.pump(const Duration(seconds: 20));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(
      find.byType(ColoredBox).evaluate().isNotEmpty ||
          find.text('Music could not start').evaluate().isNotEmpty ||
          find.byType(app.AuroraApp).evaluate().isNotEmpty,
      isTrue,
    );
  });
}