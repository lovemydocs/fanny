import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  tearDown(UiFlowHandoff.openFresh);

  testWidgets('batch handoff shows elapsed time and final status', (
    tester,
  ) async {
    final flow = FlowDefinition(
      id: 'desk',
      name: 'Book desk',
      layer: FlowLayer.ui,
      steps: const [
        FlowStep(id: 'open', name: 'Open', action: 'ui.tap', params: {}),
      ],
    );
    UiFlowHandoff.openWithBatch({
      flow.id: FlowRunnerState.flowCompleted(
        flow: flow,
        completedSteps: const [],
      ),
    }, elapsed: const Duration(seconds: 12));

    await tester.pumpWidget(const MaterialApp(home: FlowRunnerPage()));
    await tester.pump();

    expect(find.text('Run All summary'), findsOneWidget);
    expect(find.text('Elapsed 12s'), findsOneWidget);
    expect(find.text('All runnable flows passed.'), findsOneWidget);
  });
}
