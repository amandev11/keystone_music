import 'package:aurora_music/ui/widgets/page_header.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('A pushed page header returns to the previous page', (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Builder(builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: PageHeader('Downloads')),
          )),
          child: const Text('Open downloads'),
        ),
      )),
    ));
    await tester.tap(find.text('Open downloads'));
    await tester.pumpAndSettle();
    expect(find.text('Downloads'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.arrow_back_ios_new_rounded));
    await tester.pumpAndSettle();
    expect(find.text('Open downloads'), findsOneWidget);
  });
}
