@TestOn('vm')
library;

import 'dart:io';

import 'package:fanny/fanny.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny_example/app/app.dart';
import 'package:fanny_example/main.dart';

/// Runs the flows the HUD's **Run All** runs, and fails the build on a failed
/// step. Written by `dart run fanny:fanny_gate --install`; yours to edit.
///
/// Five things a widget test needs, all of them below:
///
/// 1. **Wiring a test can reach.** Handlers, host hooks and config usually
///    live inside `main()`, where a test cannot call them. Pull them into a
///    function — `wireFanny();` here — and call it from `setUpAll`.
/// 2. **Fast pace, not Follow.** Follow captures a filmstrip PNG before every
///    tap, and capturing a frame is real async that a fake clock never
///    finishes: the tap simply never returns.
/// 3. **No screenshot on failure**, for the same reason. Without this the one
///    step a gate exists to catch hangs instead of naming itself.
/// 4. **Load the catalog outside `testWidgets`.** Reading the asset bundle is
///    real I/O and the clock inside a test body is fake, so that Future never
///    completes. `setUpAll` runs outside it.
/// 5. **Pump while the flow runs, against the real clock.** Steps wait on
///    frames, and a widget test only produces one when the tester says so;
///    deadlines are measured on `DateTime.now()`, so counting pumped ticks
///    gives a flow a fraction of its budget and looks exactly like a wedge.
///
/// https://github.com/lovemydocs/fanny/blob/main/doc/ci-gate.md has the long
/// version, including what this does not cover.

/// Flows **Run All** would run, in the same order.
///
/// `FANNY_GATE_ONLY=smoke,sign_in` narrows it to a comma-separated list of
/// ids, which is how you debug one flow without paying for all of them.
List<FlowDefinition> _runnable(List<FlowDefinition> flows) {
  final only = (Platform.environment['FANNY_GATE_ONLY'] ?? '')
      .split(',')
      .map((id) => id.trim())
      .where((id) => id.isNotEmpty)
      .toSet();
  return [
    for (final flow in flows)
      if (!flow.hidden && !flow.excludeFromRunAll)
        if (only.isEmpty || only.contains(flow.id)) flow,
  ]..sort((a, b) => a.id.compareTo(b.id));
}

/// Drives [cubit] to a terminal state, pumping frames the whole way.
///
/// The run is deliberately not awaited on its own: that deadlocks, because
/// the thing it is waiting for is the frames this loop produces.
Future<FlowRunnerState?> _runToEnd(
  WidgetTester tester,
  FlowRunnerCubit cubit,
  FlowDefinition flow, {
  Duration budget = const Duration(seconds: 90),
}) async {
  Object? crash;
  // Labels come from the expanded flow: the runner inlines every
  // `ui.runFlow` before it starts, so indexing the file on disk mislabels
  // every step after the first fragment.
  final expanded = FlowStepExpander.tryExpand(flow);
  final trail = <String>[];
  void record() {
    final state = cubit.state;
    trail.add(switch (state) {
      FlowRunnerStateRunning(:final currentStepIndex) =>
        'run  ${currentStepIndex + 1}/${expanded.steps.length} '
            '${expanded.steps[currentStepIndex].action} '
            '${expanded.steps[currentStepIndex].params}',
      FlowRunnerStateStepCompleted(:final completedStepIndex) =>
        'done ${completedStepIndex + 1}',
      FlowRunnerStateError(:final failedStepIndex, :final errorMessage) =>
        'FAIL ${failedStepIndex + 1}: $errorMessage',
      FlowRunnerStateFlowCompleted() => 'completed',
      _ => state.runtimeType.toString(),
    });
  }

  cubit.addListener(record);
  final run = cubit.runFlow(flow).catchError((Object e) => crash = e);

  final clock = Stopwatch()..start();
  const tick = Duration(milliseconds: 50);
  var terminal = false;
  while (clock.elapsed < budget) {
    await tester.pump(tick);
    final state = cubit.state;
    if (state is FlowRunnerStateFlowCompleted ||
        state is FlowRunnerStateError) {
      terminal = true;
      break;
    }
  }
  cubit.removeListener(record);

  if (trail.isNotEmpty) debugPrint('  ${trail.join('\n  ')}');
  if (!terminal) {
    // Not awaited: the run is wedged, and awaiting it here is how a gate
    // turns into a silent timeout instead of a report.
    debugPrint('  (no terminal state after ${budget.inSeconds}s)');
    final outline = UiDriver.screenOutlineLines();
    debugPrint('  screen: ${outline.length} rows');
    for (final line in outline.take(12)) {
      debugPrint('    $line');
    }
    return null;
  }
  await run;
  if (crash != null) fail('${flow.id} threw outside the runner: $crash');
  return cubit.state;
}

/// The failed steps in a terminal state, as lines a reader can act on.
List<String> _failures(FlowRunnerState? state) => switch (state) {
  null => ['did not reach a terminal state inside the budget'],
  FlowRunnerStateError(
    :final flow,
    :final failedStepIndex,
    :final errorMessage,
  ) =>
    [
      '${flow.id} step ${failedStepIndex + 1} '
          '(${flow.steps[failedStepIndex].action}): $errorMessage',
    ],
  FlowRunnerStateFlowCompleted(:final flow, :final completedSteps) => [
    for (var i = 0; i < completedSteps.length; i++)
      if (completedSteps[i].outcome == StepOutcome.failed ||
          completedSteps[i].outcome == StepOutcome.blocked)
        '${flow.id} step ${i + 1} (${completedSteps[i].outcome.name}): '
            '${completedSteps[i].errorMessage ?? 'no message'}',
  ],
  _ => ['did not reach a terminal state: ${state.runtimeType}'],
};

void main() {
  late List<FlowDefinition> flows;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    wireFanny();
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiFlowConfig.captureFailureScreenshots = false;
    // TODO(fanny): stub anything that leaves the process. `flutter test`
    // answers every real HTTP request with 400 by design, so a flow that
    // calls your API fails for a reason that says nothing about the app.
    // Swap the client your handlers use for a fake one here.
    flows = (await FlowCatalogLoader.load()).flows;
  });

  test('the catalog loads from the asset bundle', () {
    expect(
      flows,
      isNotEmpty,
      reason:
          'no catalog reached the test bundle — check that the folder is '
          'listed under flutter: assets: and holds at least one .json',
    );
    expect(_runnable(flows), isNotEmpty);
    debugPrint(
      'catalog: ${flows.length} flows, ${_runnable(flows).length} runnable',
    );
  });

  testWidgets('every Run All flow passes', (tester) async {
    final broken = <String>[];
    for (final flow in _runnable(flows)) {
      await tester.pumpWidget(const FannyExampleApp());
      await tester.pump(const Duration(milliseconds: 100));

      final watch = Stopwatch()..start();
      final cubit = FlowRunnerCubit();
      final state = await _runToEnd(tester, cubit, flow);
      final failures = _failures(state);
      debugPrint(
        '${failures.isEmpty ? 'ok  ' : 'FAIL'} ${flow.id} '
        '(${flow.steps.length} steps, ${watch.elapsed.inSeconds}s)',
      );
      broken.addAll(failures);
      await cubit.close();
    }

    expect(broken, isEmpty, reason: broken.join('\n'));
  }, timeout: const Timeout(Duration(minutes: 6)));
}
