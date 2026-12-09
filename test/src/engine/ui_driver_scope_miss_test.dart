import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  tearDown(() {
    UiDriver.widgetTypes.clear();
  });

  testWidgets('timeout lists keys and texts under withinKey', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Container(
            key: const ValueKey('cardScope'),
            child: const Column(
              children: [
                Text('Other label'),
                SizedBox(key: ValueKey('siblingKey'), height: 8),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    late Object error;
    try {
      await UiDriver.waitFor({
        'text': 'Liberar',
        'withinKey': 'cardScope',
        'timeoutSeconds': 0,
      });
    } catch (e) {
      error = e;
    }

    expect(error, isA<TimeoutException>());
    final message = (error as TimeoutException).message!;
    expect(message, contains('nearMiss=no match'));
    expect(message, contains('scope=['));
    expect(message, contains('cardScope'));
    expect(message, contains('Other label'));
    expect(message, contains('siblingKey'));
  });

  testWidgets('timeout says scope missing when parent is absent', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: Text('orphan')),
      ),
    );
    await tester.pump();

    late Object error;
    try {
      await UiDriver.waitFor({
        'text': 'Liberar',
        'withinKey': 'missingCard',
        'timeoutSeconds': 0,
      });
    } catch (e) {
      error = e;
    }

    expect(error, isA<TimeoutException>());
    final message = (error as TimeoutException).message!;
    expect(message, contains('scope missing (withinKey=missingCard)'));
  });

  testWidgets('timeout uses registered type name in ancestors', (tester) async {
    UiDriver.registerWidgetType(
      'DemoCard',
      (widget) => widget is _DemoCard,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              const _DemoCard(
                child: Text('Liberar'),
              ),
              Positioned.fill(
                child: ColoredBox(color: Colors.black.withValues(alpha: 0.5)),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    late Object error;
    try {
      await UiDriver.waitFor({
        'text': 'Liberar',
        'visible': true,
        'timeoutSeconds': 0,
      });
    } catch (e) {
      error = e;
    }

    expect(error, isA<TimeoutException>());
    final message = (error as TimeoutException).message!;
    expect(message, contains('DemoCard'));
    expect(message, isNot(contains('_DemoCard')));
  });

  testWidgets('visible text matches after NBSP and ZWSP normalize', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Text('Liberar\u00A0plaza\u200B'),
        ),
      ),
    );
    await tester.pump();

    final result = await UiDriver.waitFor({
      'text': 'Liberar plaza',
      'timeoutSeconds': 0,
    });
    expect(result['status'], 'ok');
  });

  testWidgets('exact text does not normalize NBSP', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Text('Liberar\u00A0plaza'),
        ),
      ),
    );
    await tester.pump();

    late Object error;
    try {
      await UiDriver.waitFor({
        'text': 'Liberar plaza',
        'exactText': true,
        'timeoutSeconds': 0,
      });
    } catch (e) {
      error = e;
    }

    expect(error, isA<TimeoutException>());
  });
}

class _DemoCard extends StatelessWidget {
  const _DemoCard({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}
