import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void runnerTest(
  String description, {
  void Function()? setUp,
  required Future<void> Function(FlowRunnerCubit cubit) act,
  List<dynamic> Function()? expected,
  void Function(FlowRunnerCubit cubit)? verify,
}) {
  test(description, () async {
    setUp?.call();
    final cubit = FlowRunnerCubit();
    final states = <FlowRunnerState>[];
    void onChange() => states.add(cubit.state);
    cubit.addListener(onChange);
    try {
      await act(cubit);
      if (expected != null) {
        expect(states, expected());
      }
      verify?.call(cubit);
    } finally {
      cubit.removeListener(onChange);
      await cubit.close();
    }
  });
}

void main() {
  const singleStepFlow = FlowDefinition(
    id: 'single',
    name: 'Single Step Flow',
    steps: [
      FlowStep(
        id: 'step_0',
        name: 'Step Zero',
        action: 'test.noop',
        params: {},
        extract: {'key': 'value'},
      ),
    ],
  );

  const twoStepFlow = FlowDefinition(
    id: 'two',
    name: 'Two Step Flow',
    steps: [
      FlowStep(
        id: 'step_0',
        name: 'Step Zero',
        action: 'test.first',
        params: {},
        extract: {'id': 'value'},
      ),
      FlowStep(
        id: 'step_1',
        name: 'Step One',
        action: 'test.second',
        params: {'refId': '\$steps[0].id'},
        extract: {},
      ),
    ],
  );

  setUp(() => FlowHandlerRegistry.instance.clear());
  tearDown(() => FlowHandlerRegistry.instance.clear());

  group('FlowRunnerCubit', () {
    test('initial state is idle', () {
      final cubit = FlowRunnerCubit();
      expect(cubit.state, const FlowRunnerState.idle());
      cubit.close();
    });

    runnerTest(
      'single-step success: emits running → stepCompleted → flowCompleted',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.noop',
          (_) async => {'value': 'done'},
        );
      },
      act: (c) => c.runFlow(singleStepFlow),
      expected: () => [
        const FlowRunnerState.running(
          flow: singleStepFlow,
          currentStepIndex: 0,
          completedSteps: [],
        ),
        isA<FlowRunnerStateStepCompleted>()
            .having((s) => s.completedStepIndex, 'completedStepIndex', 0)
            .having((s) => s.completedSteps, 'completedSteps', hasLength(1)),
        isA<FlowRunnerStateFlowCompleted>().having(
          (s) => s.completedSteps,
          'completedSteps',
          hasLength(1),
        ),
      ],
    );

    runnerTest(
      'step params are interpolated before calling handler',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.first',
          (_) async => {'value': 'hello'},
        );
        FlowHandlerRegistry.instance.register(
          'test.second',
          (params) async => {'echo': params['refId']},
        );
      },
      act: (c) => c.runFlow(twoStepFlow),
      verify: (c) {
        final completed =
            (c.state as FlowRunnerStateFlowCompleted).completedSteps;
        expect(completed[1].rawResult['echo'], 'hello');
      },
    );

    runnerTest(
      'emits error state when handler throws, stops execution',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.noop',
          (_) async => throw Exception('MW 500 error'),
        );
      },
      act: (c) => c.runFlow(singleStepFlow),
      expected: () => [
        isA<FlowRunnerStateRunning>(),
        isA<FlowRunnerStateError>()
            .having((s) => s.failedStepIndex, 'failedStepIndex', 0)
            .having(
              (s) => s.errorMessage,
              'errorMessage',
              contains('MW 500 error'),
            ),
      ],
    );

    runnerTest(
      'emits error state for unregistered action',
      act: (c) => c.runFlow(singleStepFlow),
      expected: () => [
        isA<FlowRunnerStateRunning>(),
        isA<FlowRunnerStateError>().having(
          (s) => s.errorMessage,
          'errorMessage',
          contains('test.noop'),
        ),
      ],
    );

    runnerTest(
      'a token resolves inside a longer string and keeps its type alone',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.first',
          (_) async => {
            'value': {'name': 'Ada', 'visits': 3},
          },
        );
        FlowHandlerRegistry.instance.register(
          'test.second',
          (params) async => {'seen': params},
        );
      },
      act: (c) async => c.runFlow(
        const FlowDefinition(
          id: 'tokens',
          name: 'Tokens',
          steps: [
            FlowStep(
              id: 'make',
              name: 'Make',
              action: 'test.first',
              params: {},
              extract: {'user': 'value'},
            ),
            FlowStep(
              id: 'use',
              name: 'Use',
              action: 'test.second',
              params: {
                'greeting': r'Hi $vars.user.name',
                'visits': r'$vars.user.visits',
              },
            ),
          ],
        ),
      ),
      verify: (c) {
        final state = c.state as FlowRunnerStateFlowCompleted;
        final seen =
            state.completedSteps.last.rawResult['seen']
                as Map<String, dynamic>;
        expect(seen['greeting'], 'Hi Ada');
        expect(
          seen['visits'],
          3,
          reason: 'a lone token keeps the value, a sentence stringifies it',
        );
      },
    );

    runnerTest(
      'resetFlow emits idle',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.noop',
          (_) async => {'value': 'done'},
        );
      },
      act: (c) async {
        await c.runFlow(singleStepFlow);
        c.resetFlow();
      },
      expected: () => [
        isA<FlowRunnerStateRunning>(),
        isA<FlowRunnerStateStepCompleted>(),
        isA<FlowRunnerStateFlowCompleted>(),
        const FlowRunnerState.idle(),
      ],
    );

    runnerTest(
      'blocks step on failed require and skips remaining steps',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.first',
          (_) async => {'value': 'usersByFilter'},
        );
        FlowHandlerRegistry.instance.register(
          'test.second',
          (_) async => {'should': 'not-run'},
        );
      },
      act: (c) => c.runFlow(
        const FlowDefinition(
          id: 'blocked',
          name: 'Blocked Flow',
          steps: [
            FlowStep(
              id: 'step_0',
              name: 'Resolve recipient',
              action: 'test.first',
              params: {},
              extract: {'recipientSource': 'value'},
            ),
            FlowStep(
              id: 'step_1',
              name: 'Share',
              action: 'test.second',
              params: {},
              require: [
                FlowStepRequire(
                  path: r'$steps[0].recipientSource',
                  equals: 'friendships',
                  message: 'No accepted friendships',
                ),
              ],
            ),
          ],
        ),
      ),
      verify: (c) {
        final completed =
            (c.state as FlowRunnerStateFlowCompleted).completedSteps;
        expect(completed, hasLength(2));
        expect(completed[0].outcome, StepOutcome.success);
        expect(completed[1].outcome, StepOutcome.blocked);
        expect(completed[1].errorMessage, 'No accepted friendships');
      },
    );

    runnerTest(
      'fails step when expect does not match result',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.noop',
          (_) async => {
            'data': {'privacy': 'Public'},
          },
        );
      },
      act: (c) => c.runFlow(
        const FlowDefinition(
          id: 'expect-fail',
          name: 'Expect Fail',
          steps: [
            FlowStep(
              id: 'step_0',
              name: 'Get privacy',
              action: 'test.noop',
              params: {},
              expect: [
                FlowStepRequire(
                  path: 'data.privacy',
                  equals: 'Private',
                  message: 'Expected privacy to be Private',
                ),
              ],
            ),
          ],
        ),
      ),
      expected: () => [
        isA<FlowRunnerStateRunning>(),
        isA<FlowRunnerStateError>()
            .having((s) => s.failedStepIndex, 'failedStepIndex', 0)
            .having(
              (s) => s.errorMessage,
              'errorMessage',
              'Expected privacy to be Private',
            ),
      ],
      verify: (c) {
        final completed = (c.state as FlowRunnerStateError).completedSteps;
        expect(completed.single.outcome, StepOutcome.failed);
        expect(completed.single.rawResult['data']['privacy'], 'Public');
      },
    );

    runnerTest(
      'stop skips remaining steps after current index',
      setUp: () {
        FlowHandlerRegistry.instance.register('test.first', (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          return {'value': 'a'};
        });
        FlowHandlerRegistry.instance.register(
          'test.second',
          (_) async => {'value': 'b'},
        );
      },
      act: (c) async {
        final run = c.runFlow(twoStepFlow);
        await Future<void>.delayed(const Duration(milliseconds: 5));
        c.stop();
        await run;
      },
      verify: (c) {
        final completed =
            (c.state as FlowRunnerStateFlowCompleted).completedSteps;
        expect(completed, hasLength(2));
        expect(completed.any((s) => s.outcome == StepOutcome.skipped), isTrue);
        expect(
          completed
              .where((s) => s.outcome == StepOutcome.skipped)
              .every((s) => s.errorMessage == 'Stopped by user'),
          isTrue,
        );
      },
    );

    runnerTest(
      'rerunFrom reuses prior step extracted values',
      setUp: () {
        var secondCalls = 0;
        FlowHandlerRegistry.instance.register(
          'test.first',
          (_) async => {'value': 'kept-id'},
        );
        FlowHandlerRegistry.instance.register('test.second', (params) async {
          secondCalls++;
          if (secondCalls == 1) {
            throw Exception('first attempt failed');
          }
          return {'echo': params['refId']};
        });
      },
      act: (c) async {
        await c.runFlow(twoStepFlow);
        await c.rerunFrom(1);
      },
      verify: (c) {
        final completed =
            (c.state as FlowRunnerStateFlowCompleted).completedSteps;
        expect(completed, hasLength(2));
        expect(completed[0].outcome, StepOutcome.success);
        expect(completed[0].extracted['id'], 'kept-id');
        expect(completed[1].outcome, StepOutcome.success);
        expect(completed[1].rawResult['echo'], 'kept-id');
      },
    );

    runnerTest(
      'continueOnFail records the failure and runs the next step',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.first',
          (_) async => {'value': 'ok'},
        );
        FlowHandlerRegistry.instance.register(
          'test.second',
          (_) async => throw Exception('step failed'),
        );
        FlowHandlerRegistry.instance.register(
          'test.third',
          (_) async => {'kept': true},
        );
      },
      act: (c) => c.runFlow(
        const FlowDefinition(
          id: 'continue-fail',
          name: 'Continue On Fail',
          steps: [
            FlowStep(
              id: 'step_0',
              name: 'First',
              action: 'test.first',
              params: {},
            ),
            FlowStep(
              id: 'step_1',
              name: 'Flaky',
              action: 'test.second',
              params: {},
              continueOnFail: true,
            ),
            FlowStep(
              id: 'step_2',
              name: 'Third',
              action: 'test.third',
              params: {},
            ),
          ],
        ),
      ),
      verify: (c) {
        final completed =
            (c.state as FlowRunnerStateFlowCompleted).completedSteps;
        expect(completed.map((step) => step.outcome), [
          StepOutcome.success,
          StepOutcome.failed,
          StepOutcome.success,
        ]);
        expect(completed[1].errorMessage, contains('step failed'));
        expect(completed[2].rawResult['kept'], true);
      },
    );

    runnerTest(
      'continueOnFail records a blocked step and runs the next step',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.first',
          (_) async => {'value': 'usersByFilter'},
        );
        FlowHandlerRegistry.instance.register(
          'test.second',
          (_) async => throw Exception('blocked step should not run'),
        );
        FlowHandlerRegistry.instance.register(
          'test.third',
          (_) async => {'kept': true},
        );
      },
      act: (c) => c.runFlow(
        const FlowDefinition(
          id: 'continue-blocked',
          name: 'Continue On Blocked',
          steps: [
            FlowStep(
              id: 'step_0',
              name: 'Resolve',
              action: 'test.first',
              params: {},
              extract: {'recipientSource': 'value'},
            ),
            FlowStep(
              id: 'step_1',
              name: 'Share',
              action: 'test.second',
              params: {},
              continueOnFail: true,
              require: [
                FlowStepRequire(
                  path: r'$steps[0].recipientSource',
                  equals: 'friendships',
                  message: 'No accepted friendships',
                ),
              ],
            ),
            FlowStep(
              id: 'step_2',
              name: 'Next',
              action: 'test.third',
              params: {},
            ),
          ],
        ),
      ),
      verify: (c) {
        final completed =
            (c.state as FlowRunnerStateFlowCompleted).completedSteps;
        expect(completed.map((step) => step.outcome), [
          StepOutcome.success,
          StepOutcome.blocked,
          StepOutcome.success,
        ]);
        expect(completed[1].errorMessage, 'No accepted friendships');
        expect(completed[2].rawResult['kept'], true);
      },
    );

    runnerTest(
      'alwaysRun executes after a hard failure and other steps are skipped',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.first',
          (_) async => throw Exception('boom'),
        );
        FlowHandlerRegistry.instance.register(
          'test.second',
          (_) async => throw Exception('middle should not run'),
        );
        FlowHandlerRegistry.instance.register(
          'test.cleanup',
          (_) async => {'cleaned': true},
        );
      },
      act: (c) => c.runFlow(
        const FlowDefinition(
          id: 'cleanup-on-fail',
          name: 'Cleanup On Fail',
          steps: [
            FlowStep(
              id: 'step_0',
              name: 'Create',
              action: 'test.first',
              params: {},
            ),
            FlowStep(
              id: 'step_1',
              name: 'Verify',
              action: 'test.second',
              params: {},
            ),
            FlowStep(
              id: 'step_2',
              name: 'Cleanup',
              action: 'test.cleanup',
              params: {},
              alwaysRun: true,
            ),
          ],
        ),
      ),
      verify: (c) {
        final state = c.state as FlowRunnerStateError;
        expect(state.failedStepIndex, 0);
        expect(state.errorMessage, contains('boom'));
        expect(state.completedSteps.map((step) => step.outcome), [
          StepOutcome.failed,
          StepOutcome.skipped,
          StepOutcome.success,
        ]);
        expect(state.completedSteps[1].errorMessage, contains('failed'));
        expect(state.completedSteps[2].rawResult['cleaned'], true);
      },
    );

    runnerTest(
      'alwaysRun executes after stop and other steps are skipped',
      setUp: () {
        FlowHandlerRegistry.instance.register('test.first', (_) async {
          await Future<void>.delayed(const Duration(milliseconds: 30));
          return {'value': 'a'};
        });
        FlowHandlerRegistry.instance.register(
          'test.second',
          (_) async => throw Exception('middle should not run'),
        );
        FlowHandlerRegistry.instance.register(
          'test.cleanup',
          (_) async => {'cleaned': true},
        );
      },
      act: (c) async {
        final run = c.runFlow(
          const FlowDefinition(
            id: 'cleanup-on-stop',
            name: 'Cleanup On Stop',
            steps: [
              FlowStep(
                id: 'step_0',
                name: 'Create',
                action: 'test.first',
                params: {},
              ),
              FlowStep(
                id: 'step_1',
                name: 'Verify',
                action: 'test.second',
                params: {},
              ),
              FlowStep(
                id: 'step_2',
                name: 'Cleanup',
                action: 'test.cleanup',
                params: {},
                alwaysRun: true,
              ),
            ],
          ),
        );
        await Future<void>.delayed(const Duration(milliseconds: 5));
        c.stop();
        await run;
      },
      verify: (c) {
        final completed =
            (c.state as FlowRunnerStateFlowCompleted).completedSteps;
        expect(completed.map((step) => step.outcome), [
          StepOutcome.success,
          StepOutcome.skipped,
          StepOutcome.success,
        ]);
        expect(completed[1].errorMessage, 'Stopped by user');
        expect(completed[2].rawResult['cleaned'], true);
      },
    );

    runnerTest(
      'skipGroup marks later steps in the same group as skipped',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.gate',
          (_) async => {'skipGroup': true},
        );
        FlowHandlerRegistry.instance.register(
          'test.open',
          (_) async => throw Exception('should not run'),
        );
        FlowHandlerRegistry.instance.register(
          'test.tap',
          (_) async => throw Exception('should not run'),
        );
        FlowHandlerRegistry.instance.register(
          'test.after',
          (_) async => {'ok': true},
        );
      },
      act: (c) => c.runFlow(
        const FlowDefinition(
          id: 'skip-group',
          name: 'Skip Group',
          steps: [
            FlowStep(
              id: 'step_0',
              name: 'Gate',
              action: 'test.gate',
              params: {},
              group: 'Switch',
            ),
            FlowStep(
              id: 'step_1',
              name: 'Open',
              action: 'test.open',
              params: {},
              group: 'Switch',
            ),
            FlowStep(
              id: 'step_2',
              name: 'Tap',
              action: 'test.tap',
              params: {},
              group: 'Switch',
            ),
            FlowStep(
              id: 'step_3',
              name: 'After',
              action: 'test.after',
              params: {},
            ),
          ],
        ),
      ),
      verify: (c) {
        final completed =
            (c.state as FlowRunnerStateFlowCompleted).completedSteps;
        expect(completed.map((step) => step.outcome), [
          StepOutcome.success,
          StepOutcome.skipped,
          StepOutcome.skipped,
          StepOutcome.success,
        ]);
        expect(
          completed[1].errorMessage,
          'Skipped: group "Switch" already satisfied',
        );
        expect(
          completed[2].errorMessage,
          'Skipped: group "Switch" already satisfied',
        );
        expect(completed[3].rawResult['ok'], true);
      },
    );

    runnerTest(
      'skipGroup skips alwaysRun peers during drain after a failure',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.fail',
          (_) async => throw Exception('boom'),
        );
        FlowHandlerRegistry.instance.register(
          'test.gate',
          (_) async => {'skipGroup': true},
        );
        FlowHandlerRegistry.instance.register(
          'test.restore_open',
          (_) async => throw Exception('should not run'),
        );
        FlowHandlerRegistry.instance.register(
          'test.restore_save',
          (_) async => throw Exception('should not run'),
        );
      },
      act: (c) => c.runFlow(
        const FlowDefinition(
          id: 'skip-group-drain',
          name: 'Skip Group Drain',
          steps: [
            FlowStep(
              id: 'step_0',
              name: 'Fail',
              action: 'test.fail',
              params: {},
            ),
            FlowStep(
              id: 'step_1',
              name: 'Gate',
              action: 'test.gate',
              params: {},
              group: 'Restore',
              alwaysRun: true,
            ),
            FlowStep(
              id: 'step_2',
              name: 'Open',
              action: 'test.restore_open',
              params: {},
              group: 'Restore',
              alwaysRun: true,
            ),
            FlowStep(
              id: 'step_3',
              name: 'Save',
              action: 'test.restore_save',
              params: {},
              group: 'Restore',
              alwaysRun: true,
            ),
          ],
        ),
      ),
      verify: (c) {
        final state = c.state as FlowRunnerStateError;
        expect(state.failedStepIndex, 0);
        expect(state.completedSteps.map((step) => step.outcome), [
          StepOutcome.failed,
          StepOutcome.success,
          StepOutcome.skipped,
          StepOutcome.skipped,
        ]);
        expect(
          state.completedSteps[2].errorMessage,
          'Skipped: group "Restore" already satisfied',
        );
        expect(
          state.completedSteps[3].errorMessage,
          'Skipped: group "Restore" already satisfied',
        );
      },
    );
  });
}
