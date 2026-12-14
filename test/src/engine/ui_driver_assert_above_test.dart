import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  setUp(() {
    registerFannyUiHandlers(FlowHandlerRegistry.instance);
    UiFlowConfig.configure(pace: UiFlowPace.fast);
  });

  tearDown(UiFlowConfig.resetPace);

  testWidgets('ui.assertAbove passes when key is higher than thanKey', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SizedBox(key: ValueKey('upper'), height: 40, width: 80),
              SizedBox(key: ValueKey('lower'), height: 40, width: 80),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    final result = await tester.runAsync(
      () => UiDriver.assertAbove({
        'key': 'upper',
        'thanKey': 'lower',
        'timeoutSeconds': 1,
      }),
    );

    expect(result, isNotNull);
    expect(result!['status'], 'ok');
    expect(result['upperY'], lessThan(result['lowerY'] as num));
  });

  testWidgets('ui.assertAbove fails when key is lower than thanKey', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              SizedBox(key: ValueKey('upper'), height: 40, width: 80),
              SizedBox(key: ValueKey('lower'), height: 40, width: 80),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    Object? error;
    await tester.runAsync(() async {
      try {
        await UiDriver.assertAbove({
          'key': 'lower',
          'thanKey': 'upper',
          'timeoutSeconds': 1,
        });
      } catch (e) {
        error = e;
      }
    });

    expect(error, isA<StateError>());
  });
}
