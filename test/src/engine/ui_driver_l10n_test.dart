import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const table = <String, String>{
    'action.markDone': 'Mark done',
    'field.note': 'Note',
  };

  setUp(() {
    UiTextResolver.lookup = (key) {
      final value = table[key];
      if (value == null) throw StateError('Unknown key "$key"');
      return value;
    };
  });

  tearDown(() {
    UiTextResolver.lookup = null;
  });

  testWidgets('ui.readText finds the match by l10n key', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Center(child: Text('Mark done')))),
    );
    await tester.pump();

    final result = await UiDriver.readText({'l10n': 'action.markDone'});

    expect(result['text'], 'Mark done');
    expect(result['matched'], contains('Mark done'));
  });

  testWidgets('a finder by l10n key reaches a design-system field', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Text('Note'),
              TextField(key: ValueKey('noteField')),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    // Same key the failing flow used: resolved through the host table.
    final result = await UiDriver.waitFor({'l10n': 'field.note'});

    expect(result['status'], 'ok');
  });

  testWidgets('ui.enterText resolves its finder through the l10n table', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: TextField())),
    );
    await tester.pump();

    // An unknown key must fail in the resolver, which only runs when
    // enterText resolves its finder at all.
    await expectLater(
      UiDriver.enterText({'l10n': 'field.missing', 'text': 'x'}),
      throwsA(isA<StateError>()),
    );
  });
}
