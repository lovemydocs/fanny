import 'package:fanny/fanny.dart';
import 'package:fanny/src/engine/flow_source_location.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const repair = SelectorRepair(
    finder: 'key',
    previousValue: 'saveBtn',
    replacement: 'saveButton',
    candidateKey: 'saveButton',
    score: 0.9,
    signals: ['similar-key'],
  );

  const step = FlowStep(
    id: 'save',
    name: 'Save changes',
    action: 'ui.tap',
    params: {'key': 'saveBtn', 'timeoutSeconds': 0},
  );

  const flow = FlowDefinition(
    id: 'checkout',
    name: 'Checkout',
    layer: FlowLayer.ui,
    steps: [step],
  );

  const failed = StepResult(
    rawResult: {},
    extracted: {},
    outcome: StepOutcome.failed,
    errorMessage: 'ui.tap key=saveBtn: exists=0',
    selectorRepair: repair,
  );

  final errorState = FlowRunnerState.error(
    flow: flow,
    failedStepIndex: 0,
    completedSteps: [failed],
    errorMessage: failed.errorMessage!,
  );

  setUp(() {
    FlowCatalog.replace([flow]);
    FlowSessionOverrides.clear();
    FlowSourceLocation.attach(flow, 'assets/flows/checkout.json', 1);
  });

  tearDown(() {
    FlowSessionOverrides.clear();
    FlowCatalog.replace(const []);
  });

  testWidgets('failure inspector shows the suggested repair', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: FannyPalette.chrome,
        home: Scaffold(
          body: FlowStepDetailPanel(
            step: step,
            stepIndex: 0,
            state: errorState,
            onRerunFrom: (_) {},
            onClose: () {},
          ),
        ),
      ),
    );

    expect(find.text('Suggested repair'), findsOneWidget);
    expect(find.text('Use saveButton instead of saveBtn'), findsOneWidget);
    expect(find.text('key: saveBtn → saveButton'), findsOneWidget);
  });

  testWidgets(
    'Apply only updates the session catalog without mutating the original',
    (tester) async {
      FlowDefinition? adopted;
      var applyCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: FannyPalette.chrome,
          home: Scaffold(
            body: FlowStepDetailPanel(
              step: step,
              stepIndex: 0,
              state: errorState,
              onRerunFrom: (_) {},
              onApplySelectorRepair: (index) async {
                applyCalls++;
                final applied = SelectorRepairSession.apply(
                  displayFlow: flow,
                  stepIndex: index,
                  result: failed,
                );
                expect(applied.ok, isTrue);
                adopted = applied.displayFlow;
              },
              onClose: () {},
            ),
          ),
        ),
      );

      await tester.tap(find.text('Apply only'));
      await tester.pump();

      expect(applyCalls, 1);
      expect(adopted, isNotNull);
      expect(adopted!.steps.first.params['key'], 'saveButton');
      expect(flow.steps.first.params['key'], 'saveBtn');
      expect(FlowSessionOverrides.contains('checkout'), isTrue);
      expect(
        FlowCatalog.byId('checkout')!.steps.first.params['key'],
        'saveButton',
      );
      expect(
        FlowSessionOverrides.labelFor('checkout'),
        FlowSessionOverrides.repairedLabel,
      );
    },
  );

  testWidgets('Apply & rerun applies the repair then reruns from the step', (
    tester,
  ) async {
    final cubit = FlowRunnerCubit();
    addTearDown(cubit.close);
    cubit.adopt(errorState);

    var rerunIndex = -1;

    await tester.pumpWidget(
      MaterialApp(
        theme: FannyPalette.chrome,
        home: Scaffold(
          body: FlowStepDetailPanel(
            step: step,
            stepIndex: 0,
            state: errorState,
            onRerunFrom: (_) {},
            onApplySelectorRepairAndRerun: (index) async {
              final applied = SelectorRepairSession.apply(
                displayFlow: flow,
                stepIndex: index,
                result: failed,
              );
              expect(applied.ok, isTrue);
              cubit.adoptSessionFlow(applied.displayFlow!);
              rerunIndex = applied.rerunIndex ?? index;
              // Do not call cubit.rerunFrom here: it would drive the UI
              // driver. Assert the session hand-off instead.
            },
            onClose: () {},
          ),
        ),
      ),
    );

    await tester.tap(find.text('Apply & rerun'));
    await tester.pump();

    expect(rerunIndex, 0);
    final state = cubit.state;
    expect(state, isA<FlowRunnerStateError>());
    expect(
      (state as FlowRunnerStateError).flow.steps.first.params['key'],
      'saveButton',
    );
  });
}
