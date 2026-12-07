import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  final singleStepFlow = FlowDefinition(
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

  final twoStepFlow = FlowDefinition(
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
      'single-step success: emits running → stepCompleted → flowCompleted',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.noop',
          (_) async => {'value': 'done'},
        );
      },
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(singleStepFlow),
      expect: () => [
        FlowRunnerState.running(
          flow: singleStepFlow,
          currentStepIndex: 0,
          completedSteps: const [],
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(twoStepFlow),
      verify: (c) {
        final completed =
            (c.state as FlowRunnerStateFlowCompleted).completedSteps;
        expect(completed[1].rawResult['echo'], 'hello');
      },
    );

    blocTest<FlowRunnerCubit, FlowRunnerState>(
      'emits error state when handler throws, stops execution',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.noop',
          (_) async => throw Exception('MW 500 error'),
        );
      },
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(singleStepFlow),
      expect: () => [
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
      'emits error state for unregistered action',
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(singleStepFlow),
      expect: () => [
        isA<FlowRunnerStateRunning>(),
        isA<FlowRunnerStateError>().having(
          (s) => s.errorMessage,
          'errorMessage',
          contains('test.noop'),
        ),
      ],
    );

    blocTest<FlowRunnerCubit, FlowRunnerState>(
      'resetFlow emits idle',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.noop',
          (_) async => {'value': 'done'},
        );
      },
      build: () => FlowRunnerCubit(),
      act: (c) async {
        await c.runFlow(singleStepFlow);
        c.resetFlow();
      },
      expect: () => [
        isA<FlowRunnerStateRunning>(),
        isA<FlowRunnerStateStepCompleted>(),
        isA<FlowRunnerStateFlowCompleted>(),
        const FlowRunnerState.idle(),
      ],
    );

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(
        FlowDefinition(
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
              require: const [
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
      'fails step when expect does not match result',
      setUp: () {
        FlowHandlerRegistry.instance.register(
          'test.noop',
          (_) async => {
            'data': {'privacy': 'Public'},
          },
        );
      },
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(
        FlowDefinition(
          id: 'expect-fail',
          name: 'Expect Fail',
          steps: [
            FlowStep(
              id: 'step_0',
              name: 'Get privacy',
              action: 'test.noop',
              params: {},
              expect: const [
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
      expect: () => [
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(
        FlowDefinition(
          id: 'continue-fail',
          name: 'Continue On Fail',
          steps: const [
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(
        FlowDefinition(
          id: 'continue-blocked',
          name: 'Continue On Blocked',
          steps: const [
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(
        FlowDefinition(
          id: 'cleanup-on-fail',
          name: 'Cleanup On Fail',
          steps: const [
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
      act: (c) async {
        final run = c.runFlow(
          FlowDefinition(
            id: 'cleanup-on-stop',
            name: 'Cleanup On Stop',
            steps: const [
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(
        FlowDefinition(
          id: 'skip-group',
          name: 'Skip Group',
          steps: const [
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

    blocTest<FlowRunnerCubit, FlowRunnerState>(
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
      build: () => FlowRunnerCubit(),
      act: (c) => c.runFlow(
        FlowDefinition(
          id: 'skip-group-drain',
          name: 'Skip Group Drain',
          steps: const [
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
