import 'dart:convert';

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

void _applyPatch(Map<String, dynamic> catalog, List<dynamic> patch) {
  for (final operation in patch.cast<Map<String, dynamic>>()) {
    final segments = (operation['path'] as String).split('/').skip(1).toList();
    final parent =
        segments
                .take(segments.length - 1)
                .fold<dynamic>(
                  catalog,
                  (node, key) =>
                      node is List ? node[int.parse(key)] : node[key],
                )
            as Map<String, dynamic>;
    final key = segments.last;
    switch (operation['op']) {
      case 'test':
        if (parent[key] != operation['value']) {
          throw StateError('Test failed at ${operation['path']}');
        }
      case 'replace':
        if (!parent.containsKey(key)) throw StateError('Missing key: $key');
        parent[key] = operation['value'];
      default:
        throw UnsupportedError('${operation['op']}');
    }
  }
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
    expect(failed.selectorRepair, isNull);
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

  testWidgets(
    'a missing key reports an asset patch that can fix the failed flow',
    (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: ElevatedButton(
                key: const ValueKey('saveButton'),
                onPressed: () => taps++,
                child: const Text('Save'),
              ),
            ),
          ),
        ),
      );

      const asset = 'assets/flows/checkout.json';
      const json = '''
        {"flows":[null,{"id":"checkout","name":"Checkout","layer":"ui",
          "steps":[{"id":"save","name":"Save changes","action":"ui.tap",
                    "params":{"key":"saveBtn","timeoutSeconds":0}}]}]}
      ''';
      final load = await FlowCatalogLoader.readCatalogs([
        asset,
      ], (_) async => json);
      final flow = load.flows.single;
      FlowCatalog.replace(load.flows);

      final cubit = FlowRunnerCubit();
      addTearDown(cubit.close);
      await _drive(tester, cubit, flow);

      final state = cubit.state as FlowRunnerStateError;
      final result = state.completedSteps.single;
      expect(result.outcome, StepOutcome.failed);
      expect(taps, 0, reason: 'Auto-heal must never retry the action');

      FlowRunArchive.record(state);
      addTearDown(FlowRunArchive.clear);
      final body = await FannyService.handle('report', const {});
      expect(body['ok'], isTrue);
      final report = jsonDecode(body['report']! as String) as Map;
      final step = (report['steps'] as List).single as Map;
      expect(
        step['selectorRepair'],
        isA<Map>(),
        reason:
            '${step['error']}\n${result.screenLines}\n${result.visibleKeys}',
      );
      final repair = step['selectorRepair'] as Map;
      expect(repair['target'], asset);
      expect(repair['replacement'], 'saveButton');
      expect(repair['patch'], [
        {'op': 'test', 'path': '/flows/1/id', 'value': 'checkout'},
        {'op': 'test', 'path': '/flows/1/steps/0/id', 'value': 'save'},
        {'op': 'test', 'path': '/flows/1/steps/0/action', 'value': 'ui.tap'},
        {
          'op': 'test',
          'path': '/flows/1/steps/0/params/key',
          'value': 'saveBtn',
        },
        {
          'op': 'replace',
          'path': '/flows/1/steps/0/params/key',
          'value': 'saveButton',
        },
      ]);
      expect(FlowFailureReport.forRun(state.flow, state), contains(asset));
      final copied = flow.copyWith(steps: [flow.steps.single.copyWith()]);
      final copiedReport = jsonDecode(FlowRunReport.forRun(copied, state)!);
      final copiedRepair = copiedReport['steps'][0]['selectorRepair'] as Map;
      expect(copiedRepair['replacement'], 'saveButton');
      expect(copiedRepair.containsKey('patch'), isFalse);

      final patch = repair['patch'] as List<dynamic>;
      final stale =
          jsonDecode(json.replaceFirst('saveBtn', 'otherKey'))
              as Map<String, dynamic>;
      expect(() => _applyPatch(stale, patch), throwsStateError);
      final catalog = jsonDecode(json) as Map<String, dynamic>;
      _applyPatch(catalog, patch);
      final fixed = FlowDefinitionJson.fromJson(catalog['flows'][1]);
      final fixedCubit = FlowRunnerCubit();
      addTearDown(fixedCubit.close);
      await _drive(tester, fixedCubit, fixed);
      expect(fixedCubit.state, isA<FlowRunnerStateFlowCompleted>());
      expect(taps, 1);
    },
  );

  for (final (name, candidate) in [
    (
      'duplicate',
      const Row(
        children: [
          Padding(
            padding: EdgeInsets.all(8),
            child: Text('Save', key: ValueKey('saveButton')),
          ),
          Padding(
            padding: EdgeInsets.all(8),
            child: Text('Save', key: ValueKey('saveButton')),
          ),
        ],
      ),
    ),
    (
      'hidden',
      const Offstage(child: Text('Save', key: ValueKey('saveButton'))),
    ),
    (
      'disabled',
      const ElevatedButton(
        key: ValueKey('saveButton'),
        onPressed: null,
        child: Text('Save'),
      ),
    ),
  ]) {
    testWidgets('a $name replacement does not produce a repair', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: candidate)),
        ),
      );
      const flow = FlowDefinition(
        id: 'checkout',
        name: 'Checkout',
        layer: FlowLayer.ui,
        steps: [
          FlowStep(
            id: 'save',
            name: 'Save changes',
            action: 'ui.waitFor',
            params: {'key': 'saveBtn', 'timeoutSeconds': 0},
          ),
        ],
      );
      final cubit = FlowRunnerCubit();
      addTearDown(cubit.close);
      await _drive(tester, cubit, flow);
      final state = cubit.state as FlowRunnerStateError;
      expect(state.completedSteps.single.selectorRepair, isNull);
    });
  }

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
