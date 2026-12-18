import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The failure evidence a `flutter test` gate can afford to collect.
///
/// A failed step captures a PNG, and `layer.toImage` is real async that a
/// widget test's fake clock never completes — so in a gate the failing step,
/// the one case the gate exists for, used to hang until the harness timeout
/// and report nothing about itself. [UiFlowConfig.captureFailureScreenshots]
/// is how a host opts out of the PNG and keeps the rest.
///
/// This test hangs rather than fails if that regresses: completing at all is
/// the thing being asserted.
void main() {
  setUp(() {
    registerFannyUiHandlers(FlowHandlerRegistry.instance);
    UiFlowConfig.configure(pace: UiFlowPace.fast);
  });

  tearDown(() {
    UiFlowConfig.captureFailureScreenshots = true;
    UiFlowConfig.resetPace();
  });

  testWidgets('it is on by default, because a person is usually looking', (
    tester,
  ) async {
    expect(UiFlowConfig.captureFailureScreenshots, isTrue);
  });

  testWidgets('with it off the fail context still arrives, minus the PNG', (
    tester,
  ) async {
    UiFlowConfig.captureFailureScreenshots = false;
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(child: Text('Boiler', key: ValueKey('jobBoiler'))),
        ),
      ),
    );

    final context = await UiDriver.captureFailContext();

    expect(context.screenshot, isNull);
    expect(context.visibleKeys, contains('jobBoiler'));
    expect(context.screenLines, isNotEmpty);
  });
}
