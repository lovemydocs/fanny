import 'dart:async';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import 'package:fanny_example/app/app.dart';
import 'package:fanny_example/main.dart';

/// The device gate: the same catalog, in a real browser.
///
/// `test/flow_gate_test.dart` runs these flows under `flutter test` in
/// seconds, and that is the gate every pull request pays for. What it cannot
/// do is a real clock: a widget test's clock is fake, so a frame capture never
/// completes there and the gate has to run in `UiFlowPace.fast` with
/// `captureFailureScreenshots` off. Which leaves the parts of Fanny that only
/// exist on a real device untested — the filmstrip before a tap, the
/// screenshot attached to a failure, the real network, the real renderer.
///
/// This covers exactly those. The clock is real, so the captures complete and
/// nothing here is faked:
///
/// - the flows run in **Follow** pace, which captures a PNG before every tap;
/// - a failure captures its screenshot, with the flag left at its default;
/// - requests leave the browser for the real API, which is also why this runs
///   nightly and not on every pull request.
///
/// Run it with chromedriver listening on 4444:
///
///   flutter drive --driver test_driver/integration_test.dart \
///     --target integration_test/flow_device_test.dart -d chrome
///
/// One thing carries over from the widget gate, against expectation: the
/// harness still has to pump. A real clock is not a real vsync — frames
/// happen when the tester asks for one, and the driver's waits hang on
/// `endOfFrame`, so the first version of this file awaited the run with
/// nothing pumping and sat there with a browser open doing nothing. The
/// difference from the widget gate is that here the pumped frames are real
/// frames: they paint, and a capture of one completes.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late List<FlowDefinition> flows;

  setUpAll(() async {
    wireFanny();
    // Follow, not Fast: the pace a person uses, and the one the widget gate
    // cannot run. Leaving captureFailureScreenshots at its default (true) is
    // the point of this file.
    UiFlowConfig.pace.value = UiFlowPace.follow;
    flows = (await FlowCatalogLoader.load()).flows;
  });

  /// Runs [flow] to a terminal state and returns it.
  Future<FlowRunnerState> runFlow(
    WidgetTester tester,
    FlowDefinition flow, {
    Duration budget = const Duration(seconds: 120),
  }) async {
    await tester.pumpWidget(const FannyExampleApp());
    await tester.pump(const Duration(milliseconds: 200));

    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);
    final expanded = FlowStepExpander.tryExpand(flow);
    void record() {
      final state = cubit.state;
      debugPrint(switch (state) {
        FlowRunnerStateRunning(:final currentStepIndex) =>
          '  run  ${currentStepIndex + 1}/${expanded.steps.length} '
              '${expanded.steps[currentStepIndex].action} '
              '${expanded.steps[currentStepIndex].params}',
        FlowRunnerStateStepCompleted(:final completedStepIndex) =>
          '  done ${completedStepIndex + 1}',
        FlowRunnerStateError(:final failedStepIndex, :final errorMessage) =>
          '  FAIL ${failedStepIndex + 1}: $errorMessage',
        FlowRunnerStateFlowCompleted() => '  completed',
        _ => '  ${state.runtimeType}',
      });
    }

    cubit.addListener(record);
    unawaited(cubit.runFlow(flow));

    final clock = Stopwatch()..start();
    while (clock.elapsed < budget) {
      await tester.pump(const Duration(milliseconds: 16));
      final state = cubit.state;
      if (state is FlowRunnerStateFlowCompleted ||
          state is FlowRunnerStateError) {
        break;
      }
    }
    cubit.removeListener(record);
    return cubit.state;
  }

  /// The steps that failed or were blocked, as lines a reader can act on.
  List<String> failures(FlowRunnerState state) => switch (state) {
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

  testWidgets('every Run All flow passes in a real browser', (tester) async {
    final runnable = [
      for (final flow in flows)
        if (!flow.hidden && !flow.excludeFromRunAll) flow,
    ]..sort((a, b) => a.id.compareTo(b.id));
    expect(runnable, isNotEmpty, reason: 'the catalog reached the build');

    final broken = <String>[];
    for (final flow in runnable) {
      final watch = Stopwatch()..start();
      final state = await runFlow(tester, flow);
      final problems = failures(state);
      debugPrint(
        '${problems.isEmpty ? 'ok  ' : 'FAIL'} ${flow.id} '
        '(${flow.steps.length} steps, ${watch.elapsed.inSeconds}s)',
      );
      broken.addAll(problems);
    }

    expect(broken, isEmpty, reason: broken.join('\n'));
  });

  testWidgets('a failed step captures the screen it failed on', (tester) async {
    // The example ships a flow that fails on purpose, and this is the only
    // harness that can check what it leaves behind: under `flutter test` the
    // capture never completes, which is why the widget gate turns it off.
    final demo = flows.firstWhere((f) => f.id == 'cucumber_failure_demo');

    final state = await runFlow(tester, demo);

    final shots = switch (state) {
      FlowRunnerStateError(:final completedSteps) ||
      FlowRunnerStateFlowCompleted(:final completedSteps) => [
        for (final step in completedSteps)
          if (step.outcome == StepOutcome.failed && step.screenshot != null)
            step.screenshot!,
      ],
      _ => const <Object>[],
    };

    expect(
      shots,
      isNotEmpty,
      reason:
          'the flow that fails on purpose produced no failure screenshot — '
          'a Cucumber report exported from a device would have nothing to '
          'show for the step that broke',
    );
  });
}
