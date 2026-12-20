import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// What a failed step says it saw.
///
/// `UiDriver` remembers the rect it hit and the candidates it weighed in
/// statics, and `captureFailContext` hands them to the `StepResult` as the
/// evidence for the step that just failed. Nothing cleared them between
/// steps, so a `ui.*` step that threw *before* it looked for anything — a
/// required param missing, a framework error — reported the **previous**
/// step's ring and the previous step's candidates. The HUD drew it, the JSON
/// report printed it, the Cucumber export attached it.
/// Pumps until the run reaches a terminal state, on the real clock.
///
/// The driver deadlines on `DateTime.now()` while waking on `endOfFrame`, so
/// counting pumped ticks gives a step about three real seconds. A loop that
/// stops pumping before the run is over wedges instead: the run waits for a
/// frame nobody is producing, and the harness kills the test ten minutes
/// later having said nothing about it.
Future<void> _drive(
  WidgetTester tester,
  FlowRunnerCubit cubit,
  FlowDefinition flow, {
  Duration budget = const Duration(seconds: 20),
}) async {
  final run = cubit.runFlow(flow);
  final watch = Stopwatch()..start();
  while (watch.elapsed < budget) {
    final state = cubit.state;
    if (state is FlowRunnerStateFlowCompleted ||
        state is FlowRunnerStateError) {
      await run;
      return;
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail(
    'the flow never finished in ${budget.inSeconds}s; it is still '
    '${cubit.state.runtimeType}',
  );
}

void main() {
  setUp(() {
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiFlowConfig.captureFailureScreenshots = false;
    FlowHandlerRegistry.instance.clear();
    registerFannyUiHandlers(FlowHandlerRegistry.instance);
  });

  tearDown(() {
    FlowHandlerRegistry.instance.clear();
    FlowCatalog.replace(const []);
    UiFlowConfig.captureFailureScreenshots = true;
    UiFlowConfig.resetPace();
    UiDriver.resetRunState();
  });

  testWidgets('a step that throws before it looks reports no evidence', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Center(
            child: ElevatedButton(
              key: const ValueKey('realButton'),
              onPressed: () {},
              child: const Text('Tap me'),
            ),
          ),
        ),
      ),
    );

    const flow = FlowDefinition(
      id: 'evidence',
      name: 'Evidence',
      layer: FlowLayer.ui,
      steps: [
        FlowStep(
          id: 'tap_real',
          name: 'Tap the button that is there',
          action: 'ui.tap',
          params: {'key': 'realButton'},
        ),
        // ui.enterText throws on a null text before it resolves a finder, so
        // nothing about this step was ever looked at.
        FlowStep(
          id: 'no_text',
          name: 'Type with no text',
          action: 'ui.enterText',
          params: {'key': 'realButton'},
        ),
      ],
    );

    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);
    await _drive(tester, cubit, flow);

    final state = cubit.state;
    expect(state, isA<FlowRunnerStateError>());
    final steps = (state as FlowRunnerStateError).completedSteps;
    expect(steps.first.outcome, StepOutcome.success);

    final failed = steps.last;
    expect(failed.outcome, StepOutcome.failed);
    expect(
      failed.targetRect,
      isNull,
      reason: 'the ring would be drawn around the button the last step tapped',
    );
    expect(
      failed.matchCandidates,
      isEmpty,
      reason: 'and the candidates would be the ones that step weighed',
    );
    expect(
      steps.first.targetRect,
      isNotNull,
      reason: 'the step that did find something still reports it',
    );
  });

  /// `_withoutLastEnteredField` drops a match whose text is what was just
  /// typed, so a waiter keeps polling for a result row instead of matching
  /// the field it was typed into. That memory outlived the flow: in a Run All
  /// the field filled in flow 3 could suppress a legitimate match in flow 7,
  /// for as long as that field stayed mounted.
  testWidgets('the next run does not inherit the field the last one filled', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Padding(
            padding: EdgeInsets.all(8),
            child: TextField(key: ValueKey('searchField')),
          ),
        ),
      ),
    );

    const typing = FlowDefinition(
      id: 'typing',
      name: 'Types a city',
      layer: FlowLayer.ui,
      steps: [
        FlowStep(
          id: 'type',
          name: 'Type Madrid',
          action: 'ui.enterText',
          params: {'key': 'searchField', 'text': 'Madrid'},
        ),
      ],
    );
    const reading = FlowDefinition(
      id: 'reading',
      name: 'Reads it back',
      layer: FlowLayer.ui,
      steps: [
        FlowStep(
          id: 'wait',
          name: 'Wait for Madrid',
          action: 'ui.waitFor',
          params: {'text': 'Madrid', 'timeoutSeconds': 2},
        ),
      ],
    );

    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);

    await _drive(tester, cubit, typing);
    expect(cubit.state, isA<FlowRunnerStateFlowCompleted>());

    await _drive(tester, cubit, reading);
    expect(
      cubit.state,
      isA<FlowRunnerStateFlowCompleted>(),
      reason:
          'the text is on screen; only the last run\'s memory of having '
          'typed it would hide it',
    );
  });
}
