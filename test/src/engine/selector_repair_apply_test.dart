import 'package:fanny/fanny.dart';
import 'package:fanny/src/engine/flow_source_location.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const flow = FlowDefinition(
    id: 'checkout',
    name: 'Checkout',
    layer: FlowLayer.ui,
    steps: [
      FlowStep(
        id: 'save',
        name: 'Save changes',
        action: 'ui.tap',
        params: {'key': 'saveBtn', 'timeoutSeconds': 0},
      ),
      FlowStep(
        id: 'done',
        name: 'Done',
        action: 'ui.waitFor',
        params: {'key': 'doneBtn'},
      ),
    ],
  );

  const repair = SelectorRepair(
    finder: 'key',
    previousValue: 'saveBtn',
    replacement: 'saveButton',
    candidateKey: 'saveButton',
    score: 0.85,
    signals: ['similar-key'],
  );

  final patch = <Map<String, Object>>[
    {'op': 'test', 'path': '/flows/1/id', 'value': 'checkout'},
    {'op': 'test', 'path': '/flows/1/steps/0/id', 'value': 'save'},
    {'op': 'test', 'path': '/flows/1/steps/0/action', 'value': 'ui.tap'},
    {'op': 'test', 'path': '/flows/1/steps/0/params/key', 'value': 'saveBtn'},
    {
      'op': 'replace',
      'path': '/flows/1/steps/0/params/key',
      'value': 'saveButton',
    },
  ];

  setUp(() {
    FlowSourceLocation.attach(
      flow,
      'assets/flows/checkout.json',
      1,
    );
  });

  test('summary is plain and scannable', () {
    expect(
      SelectorRepairApply.summary(repair),
      'Use saveButton instead of saveBtn',
    );
    expect(
      SelectorRepairApply.detail(repair),
      'key: saveBtn → saveButton',
    );
  });

  test('applies a direct finder replace without mutating the original', () {
    final originalKey = flow.steps.first.params['key'];
    final result = SelectorRepairApply.applyToFlow(
      flow: flow,
      stepIndex: 0,
      repair: repair,
    );

    expect(result, isA<SelectorRepairApplyOk>());
    final ok = result as SelectorRepairApplyOk;
    expect(ok.alreadyApplied, isFalse);
    expect(ok.flow.steps.first.params['key'], 'saveButton');
    expect(flow.steps.first.params['key'], originalKey);
    expect(identical(ok.flow, flow), isFalse);
    expect(ok.flow.steps[1].params['key'], 'doneBtn');
  });

  test('applies a guarded RFC 6902 patch to an in-memory catalog copy', () {
    final catalog = <String, dynamic>{
      'flows': [
        null,
        {
          'id': 'checkout',
          'name': 'Checkout',
          'layer': 'ui',
          'steps': [
            {
              'id': 'save',
              'name': 'Save changes',
              'action': 'ui.tap',
              'params': {'key': 'saveBtn', 'timeoutSeconds': 0},
            },
          ],
        },
      ],
    };
    final original = JsonPatch.deepCopy(catalog) as Map<String, dynamic>;

    final patched = SelectorRepairApply.applyPatchToCatalog(catalog, patch);
    expect(
      (patched['flows'] as List)[1]['steps'][0]['params']['key'],
      'saveButton',
    );
    expect(
      (catalog['flows'] as List)[1]['steps'][0]['params']['key'],
      'saveBtn',
      reason: 'applyPatchToCatalog must deep-copy before mutating',
    );
    expect(catalog, original);

    expect(
      () => SelectorRepairApply.applyPatchToCatalog(
        {
          'flows': [
            null,
            {
              'id': 'checkout',
              'steps': [
                {
                  'id': 'save',
                  'action': 'ui.tap',
                  'params': {'key': 'otherKey'},
                },
              ],
            },
          ],
        },
        patch,
      ),
      throwsA(isA<JsonPatchException>()),
    );
  });

  test('applies the RFC 6902 patch onto a flow with source location', () {
    final result = SelectorRepairApply.applyToFlow(
      flow: flow,
      stepIndex: 0,
      repair: repair,
      patch: patch,
    );

    expect(result, isA<SelectorRepairApplyOk>());
    final ok = result as SelectorRepairApplyOk;
    expect(ok.flow.steps.first.params['key'], 'saveButton');
    expect(flow.steps.first.params['key'], 'saveBtn');
  });

  test('guards invalid patches and out-of-range steps', () {
    expect(
      SelectorRepairApply.applyToFlow(
        flow: flow,
        stepIndex: 99,
        repair: repair,
      ),
      isA<SelectorRepairApplyError>(),
    );

    final stale = SelectorRepairApply.applyToFlow(
      flow: flow,
      stepIndex: 0,
      repair: repair,
      patch: [
        {'op': 'test', 'path': '/flows/1/steps/0/params/key', 'value': 'nope'},
        {
          'op': 'replace',
          'path': '/flows/1/steps/0/params/key',
          'value': 'saveButton',
        },
      ],
    );
    expect(stale, isA<SelectorRepairApplyError>());
    expect(flow.steps.first.params['key'], 'saveBtn');
  });

  test('reports already applied without changing the flow', () {
    final once = SelectorRepairApply.applyToFlow(
      flow: flow,
      stepIndex: 0,
      repair: repair,
    ) as SelectorRepairApplyOk;

    final again = SelectorRepairApply.applyToFlow(
      flow: once.flow,
      stepIndex: 0,
      repair: repair,
    );

    expect(again, isA<SelectorRepairApplyOk>());
    expect((again as SelectorRepairApplyOk).alreadyApplied, isTrue);
    expect(identical(again.flow, once.flow), isTrue);
  });

  test('rejects a finder that no longer matches', () {
    final result = SelectorRepairApply.applyToFlow(
      flow: flow,
      stepIndex: 1,
      repair: repair,
    );
    expect(result, isA<SelectorRepairApplyError>());
  });
}
