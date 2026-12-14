import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  tearDown(UiFlowHandoff.openFresh);

  testWidgets('batch handoff shows elapsed time and final status', (
    tester,
  ) async {
    const flow = FlowDefinition(
      id: 'desk',
      name: 'Book desk',
      layer: FlowLayer.ui,
      domain: 'board',
      steps: [
        FlowStep(id: 'open', name: 'Open', action: 'ui.tap', params: {}),
      ],
    );
    UiFlowHandoff.openWithBatch({
      flow.id: const FlowRunnerState.flowCompleted(
        flow: flow,
        completedSteps: [
          StepResult(
            rawResult: {'status': 'ok'},
            extracted: {},
            duration: Duration(milliseconds: 420),
          ),
        ],
      ),
    }, elapsed: const Duration(seconds: 12));

    await tester.pumpWidget(const MaterialApp(home: FlowRunnerPage()));
    await tester.pump();

    expect(find.text('Run All summary'), findsOneWidget);
    expect(find.textContaining('All passed'), findsOneWidget);
    expect(find.textContaining('12s'), findsOneWidget);
    expect(find.textContaining('1 passed'), findsOneWidget);
    expect(find.text('Book desk'), findsOneWidget);
    expect(find.textContaining('UI · board'), findsOneWidget);
    expect(find.textContaining('1 step'), findsOneWidget);
  });
}
