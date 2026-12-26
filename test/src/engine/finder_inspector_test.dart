import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() {
    UiDriver.widgetTypes.clear();
    UiTextResolver.lookup = null;
    UiTextResolver.keyForText = null;
  });

  testWidgets('candidatesFor ranks unique key first', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const ValueKey('saveBtn'),
              onPressed: () {},
              child: const Text('Save'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final element = tester.element(find.byKey(const ValueKey('saveBtn')));
    final candidates = FinderInspector.candidatesFor(element);

    expect(candidates, isNotEmpty);
    expect(candidates.first.kind, FinderKind.key);
    expect(candidates.first.params['key'], 'saveBtn');
    expect(candidates.first.isUnique, isTrue);
    expect(candidates.first.uniquenessLabel, 'Unique');
    expect(
      candidates.any((c) => c.kind == FinderKind.text && c.params['text'] == 'Save'),
      isTrue,
    );
  });

  testWidgets('non-unique text gets match count and index', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              TextButton(onPressed: () {}, child: const Text('Open')),
              TextButton(onPressed: () {}, child: const Text('Open')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final element = tester.element(find.text('Open').first);
    final candidates = FinderInspector.candidatesFor(element);
    final text = candidates.firstWhere((c) => c.kind == FinderKind.text);

    expect(text.matchCount, greaterThan(1));
    expect(text.uniquenessLabel, endsWith('matches'));
    expect(text.isUnique, isFalse);
    expect(text.params['index'], isA<int>());
  });

  testWidgets('l10n candidate appears when keyForText is wired', (tester) async {
    UiTextResolver.lookup = (key) => switch (key) {
      'action.save' => 'Save',
      _ => throw StateError(key),
    };
    UiTextResolver.keyForText = (text) => text == 'Save' ? 'action.save' : null;

    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Center(child: Text('Save'))),
      ),
    );
    await tester.pumpAndSettle();

    final element = tester.element(find.text('Save'));
    final candidates = FinderInspector.candidatesFor(element);
    final l10n = candidates.where((c) => c.kind == FinderKind.l10n).single;

    expect(l10n.params['l10n'], 'action.save');
    expect(l10n.kindLabel, 'l10n');
  });

  testWidgets('registered type is offered as a candidate', (tester) async {
    UiDriver.registerWidgetType(
      'DemoCard',
      (widget) => widget is Card,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Card(
            key: const ValueKey('jobCard'),
            child: TextButton(
              onPressed: () {},
              child: const Text('Details'),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final element = tester.element(find.byType(Card));
    final candidates = FinderInspector.candidatesFor(element);

    expect(
      candidates.any(
        (c) => c.kind == FinderKind.type && c.params['type'] == 'DemoCard',
      ),
      isTrue,
    );
  });

  test('stepJson builds tap waitFor and readText snippets', () {
    const params = {'key': 'saveBtn'};
    final tap = FinderInspector.stepJson(action: 'ui.tap', params: params);
    final wait = FinderInspector.stepJson(
      action: 'ui.waitFor',
      params: params,
    );
    final read = FinderInspector.stepJson(
      action: 'ui.readText',
      params: params,
    );

    expect(tap, contains('"action": "ui.tap"'));
    expect(tap, contains('"key": "saveBtn"'));
    expect(wait, contains('"action": "ui.waitFor"'));
    expect(wait, contains('"id": "wait_inspect"'));
    expect(read, contains('"action": "ui.readText"'));
    expect(read, contains('"id": "read_inspect"'));
  });

  testWidgets('countVisibleMatches uses the live resolver', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              Text('A', key: ValueKey('a')),
              Text('B', key: ValueKey('b')),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(UiDriver.countVisibleMatches({'key': 'a'}), 1);
    expect(UiDriver.countVisibleMatches({'text': 'missing'}), 0);
  });
}
