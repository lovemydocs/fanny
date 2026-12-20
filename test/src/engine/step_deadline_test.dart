import 'dart:async';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// A host handler that never returns wedges the flow, the HUD, the batch and
/// the gate, and the report says nothing because no step ever finished.
/// `UiFlowConfig.stepTimeout` and a step's own `timeoutSeconds` put a
/// ceiling on that — opt in, since by default nothing has one.
///
/// Every case here runs on the real clock. A widget test's clock is fake, so
/// a timer-based budget would fire a few hundred pumps into a step that has
/// taken no real time, and a gate would fail every slow step for no reason.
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
    await tester.pump(const Duration(milliseconds: 25));
  }
  fail(
    'the flow never finished in ${budget.inSeconds}s; it is still '
    '${cubit.state.runtimeType}',
  );
}

/// Waits [span] of **real** time while leaving the event loop free.
///
/// `Future.delayed` inside a widget test is fake time: a 400 ms delay is 16
/// pumps, which cost a couple of real milliseconds, so a handler built on it
/// never passes a real-clock deadline and the test proves nothing. Each hop
/// here resolves on the next pump, so the driving loop keeps pumping and the
/// clock on the wall actually moves.
Future<void> _realWait(Duration span) async {
  final watch = Stopwatch()..start();
  while (watch.elapsed < span) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
}

FlowDefinition _flow(String action, {num? timeoutSeconds}) => FlowDefinition(
  id: 'slow',
  name: 'Slow',
  steps: [
    FlowStep(
      id: 'wait',
      name: 'Wait',
      action: action,
      params: const {'message': 'anything'},
      timeoutSeconds: timeoutSeconds,
    ),
  ],
);

void main() {
  late Completer<Map<String, dynamic>> never;

  setUp(() {
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiFlowConfig.captureFailureScreenshots = false;
    FlowHandlerRegistry.instance.clear();
    never = Completer<Map<String, dynamic>>();
  });

  tearDown(() {
    UiFlowConfig.stepTimeout = null;
    UiFlowConfig.captureFailureScreenshots = true;
    UiFlowConfig.resetPace();
    FlowHandlerRegistry.instance.clear();
    if (!never.isCompleted) never.complete(const {});
  });

  testWidgets('a handler that never returns fails the step by name', (
    tester,
  ) async {
    UiFlowConfig.stepTimeout = const Duration(milliseconds: 300);
    FlowHandlerRegistry.instance.register('app.hang', (_) => never.future);
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);

    await _drive(tester, cubit, _flow('app.hang'));

    final state = cubit.state;
    expect(state, isA<FlowRunnerStateError>());
    final message = (state as FlowRunnerStateError).errorMessage;
    expect(message, contains('"wait"'));
    expect(message, contains('app.hang'));
    expect(
      message,
      contains('0.3s'),
      reason: 'the message has to name the budget it passed',
    );
    expect(
      message,
      contains('timeoutSeconds'),
      reason: 'and how to raise it',
    );
  });

  testWidgets('the step says how long it may take, over the app default', (
    tester,
  ) async {
    UiFlowConfig.stepTimeout = const Duration(milliseconds: 100);
    var started = 0;
    FlowHandlerRegistry.instance.register('app.slow', (_) async {
      started++;
      await _realWait(const Duration(milliseconds: 400));
      return const {'ok': true};
    });
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);

    await _drive(tester, cubit, _flow('app.slow', timeoutSeconds: 5));

    expect(started, 1);
    expect(
      cubit.state,
      isA<FlowRunnerStateFlowCompleted>(),
      reason: 'the step asked for 5s and took 0.4s',
    );
  });

  testWidgets('nothing has a deadline unless somebody asks for one', (
    tester,
  ) async {
    FlowHandlerRegistry.instance.register('app.slow', (_) async {
      await _realWait(const Duration(milliseconds: 150));
      return const {'ok': true};
    });
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);

    expect(UiFlowConfig.stepTimeout, isNull);
    await _drive(tester, cubit, _flow('app.slow'));

    expect(cubit.state, isA<FlowRunnerStateFlowCompleted>());
  });

  testWidgets('a step that waits for a person keeps waiting', (tester) async {
    UiFlowConfig.stepTimeout = const Duration(milliseconds: 100);
    // The real ui.confirm needs the HUD; this stands in for it under the
    // same action name, which is what the exemption is keyed on.
    FlowHandlerRegistry.instance.register('ui.confirm', (_) async {
      await _realWait(const Duration(milliseconds: 400));
      return const {'confirmed': true};
    });
    await tester.pumpWidget(const MaterialApp(home: SizedBox()));
    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);

    await _drive(tester, cubit, _flow('ui.confirm'));

    expect(
      cubit.state,
      isA<FlowRunnerStateFlowCompleted>(),
      reason: 'a deadline on a question is a failure for the one reason '
          'that is not a bug',
    );
  });

  test('the exempt list is exactly the handlers that ask a person', () {
    final registry = FlowHandlerRegistry.instance;
    registry.clear();
    registerFannyUiHandlers(registry);
    addTearDown(registry.clear);

    expect(
      {
        for (final action in registry.registeredActions)
          if (identical(registry.get(action), HumanPrompt.confirm) ||
              identical(registry.get(action), HumanPrompt.ask))
            action,
      },
      fannyHumanGatedActions,
      reason:
          'a third question would silently get a deadline, or a handler '
          'that stopped asking would silently keep its exemption',
    );
  });
}
