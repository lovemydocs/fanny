import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

/// Bytes stand in for PNGs: the report only base64s them.
final _before = Uint8List.fromList([137, 80, 78, 71, 1, 2, 3]);
final _after = Uint8List.fromList([137, 80, 78, 71, 9, 8, 7]);
final _filmstrip = Uint8List.fromList([137, 80, 78, 71, 4, 4, 4]);

const _flow = FlowDefinition(
  id: 'checkout_ui',
  name: 'Checkout',
  description: 'Buy one thing.',
  domain: 'checkout',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(id: 'open', name: 'Open the cart', action: 'ui.tap', params: {}),
    FlowStep(id: 'retry', name: 'Nudge the list', action: 'ui.tap', params: {}),
    FlowStep(id: 'pay', name: 'Tap Checkout', action: 'ui.tap', params: {}),
    FlowStep(id: 'sync', name: 'Sync the order', action: 'mw.call', params: {}),
    FlowStep(
      id: 'receipt',
      name: 'Wait for the receipt',
      action: 'ui.waitFor',
      params: {},
    ),
    FlowStep(id: 'never', name: 'Never ran', action: 'ui.tap', params: {}),
  ],
);

StepResult _result(
  StepOutcome outcome, {
  Duration duration = const Duration(milliseconds: 250),
  String? errorMessage,
  Uint8List? screenshot,
  Uint8List? beforeScreenshot,
  List<String> curlCommands = const [],
}) {
  return StepResult(
    rawResult: const {},
    extracted: const {},
    outcome: outcome,
    duration: duration,
    errorMessage: errorMessage,
    screenshot: screenshot,
    beforeScreenshot: beforeScreenshot,
    curlCommands: curlCommands,
  );
}

FlowRunnerState _failedRun() {
  return FlowRunnerState.error(
    flow: _flow,
    failedStepIndex: 2,
    errorMessage: 'payment screen never appeared',
    completedSteps: [
      // A passing UI step still carries a filmstrip PNG in Follow pace.
      _result(StepOutcome.success, screenshot: _filmstrip),
      _result(StepOutcome.flaky, errorMessage: 'first attempt missed'),
      _result(
        StepOutcome.failed,
        errorMessage: 'payment screen never appeared',
        beforeScreenshot: _before,
        screenshot: _after,
      ),
      _result(StepOutcome.blocked, errorMessage: 'precondition failed'),
      _result(StepOutcome.skipped, duration: Duration.zero),
    ],
  );
}

final _startedAt = DateTime.utc(2026, 2, 16, 15, 42, 33);

List<Map<String, dynamic>> _envelopes(String ndjson) => [
  for (final line in const LineSplitter().convert(ndjson))
    jsonDecode(line) as Map<String, dynamic>,
];

Iterable<Map<String, dynamic>> _ofType(
  List<Map<String, dynamic>> envelopes,
  String type,
) => envelopes
    .where((e) => e.containsKey(type))
    .map((e) => e[type] as Map<String, dynamic>);

void main() {
  group('FlowCucumberReport.forRun', () {
    test('returns null before anything has run', () {
      expect(
        FlowCucumberReport.forRun(_flow, const FlowRunnerState.idle()),
        isNull,
      );
    });

    test('every line is one envelope with exactly one payload key', () {
      final report = FlowCucumberReport.forRun(
        _flow,
        _failedRun(),
        startedAt: _startedAt,
      )!;

      expect(report.endsWith('\n'), isTrue);
      final envelopes = _envelopes(report);
      expect(envelopes, isNotEmpty);
      for (final envelope in envelopes) {
        expect(envelope.keys, hasLength(1));
      }

      // meta first, testRunFinished last, nothing stray in between.
      expect(envelopes.first.keys.single, 'meta');
      expect(envelopes.last.keys.single, 'testRunFinished');
      expect(
        _ofType(envelopes, 'meta').single['protocolVersion'],
        FlowCucumberReport.protocolVersion,
      );
    });

    test('ids resolve: pickle, AST, test case and attachments all agree', () {
      final envelopes = _envelopes(
        FlowCucumberReport.forRun(_flow, _failedRun(), startedAt: _startedAt)!,
      );

      final document = _ofType(envelopes, 'gherkinDocument').single;
      final feature = document['feature'] as Map<String, dynamic>;
      final scenario =
          (feature['children'] as List).single['scenario']
              as Map<String, dynamic>;
      final astStepIds = {
        for (final step in scenario['steps'] as List)
          (step as Map<String, dynamic>)['id'] as String,
      };
      expect(astStepIds, hasLength(_flow.steps.length));

      final pickle = _ofType(envelopes, 'pickle').single;
      expect(pickle['astNodeIds'], [scenario['id']]);
      final pickleStepIds = <String>[];
      for (final step in pickle['steps'] as List) {
        final pickleStep = step as Map<String, dynamic>;
        pickleStepIds.add(pickleStep['id'] as String);
        expect(astStepIds, contains((pickleStep['astNodeIds'] as List).single));
      }

      final testCase = _ofType(envelopes, 'testCase').single;
      expect(testCase['pickleId'], pickle['id']);
      final testStepIds = <String>[];
      for (final step in testCase['testSteps'] as List) {
        final testStep = step as Map<String, dynamic>;
        testStepIds.add(testStep['id'] as String);
        expect(pickleStepIds, contains(testStep['pickleStepId']));
      }
      expect(testStepIds, hasLength(_flow.steps.length));

      final started = _ofType(envelopes, 'testCaseStarted').single;
      expect(started['testCaseId'], testCase['id']);

      for (final type in ['testStepStarted', 'testStepFinished']) {
        for (final message in _ofType(envelopes, type)) {
          expect(message['testCaseStartedId'], started['id']);
          expect(testStepIds, contains(message['testStepId']));
        }
      }
      for (final attachment in _ofType(envelopes, 'attachment')) {
        expect(attachment['testCaseStartedId'], started['id']);
        expect(testStepIds, contains(attachment['testStepId']));
      }

      // Every id is unique across the whole stream.
      final allIds = [
        ...astStepIds,
        ...pickleStepIds,
        ...testStepIds,
        scenario['id'] as String,
        pickle['id'] as String,
        testCase['id'] as String,
        started['id'] as String,
      ];
      expect(allIds.toSet(), hasLength(allIds.length));
    });

    test('each step location points at its own line in the source', () {
      final envelopes = _envelopes(
        FlowCucumberReport.forRun(_flow, _failedRun(), startedAt: _startedAt)!,
      );
      final source = _ofType(envelopes, 'source').single;
      final document = _ofType(envelopes, 'gherkinDocument').single;
      expect(source['uri'], document['uri']);
      expect(source['mediaType'], 'text/x.cucumber.gherkin+plain');

      final lines = (source['data'] as String).split('\n');
      final feature = document['feature'] as Map<String, dynamic>;
      final featureLine =
          (feature['location'] as Map<String, dynamic>)['line'] as int;
      expect(lines[featureLine - 1], 'Feature: Checkout');

      final scenario =
          (feature['children'] as List).single['scenario']
              as Map<String, dynamic>;
      final scenarioLine =
          (scenario['location'] as Map<String, dynamic>)['line'] as int;
      expect(lines[scenarioLine - 1], '  Scenario: Checkout');

      for (final raw in scenario['steps'] as List) {
        final step = raw as Map<String, dynamic>;
        final line = (step['location'] as Map<String, dynamic>)['line'] as int;
        expect(
          lines[line - 1],
          '    ${step['keyword']}${step['text']}',
          reason: 'step ${step['text']} should sit on line $line',
        );
      }
    });

    test('keywords read as a scenario: given, when, then', () {
      final envelopes = _envelopes(
        FlowCucumberReport.forRun(_flow, _failedRun(), startedAt: _startedAt)!,
      );
      final feature =
          _ofType(envelopes, 'gherkinDocument').single['feature']
              as Map<String, dynamic>;
      final scenario =
          (feature['children'] as List).single['scenario']
              as Map<String, dynamic>;
      final keywords = [
        for (final step in scenario['steps'] as List)
          (step as Map<String, dynamic>)['keyword'] as String,
      ];
      expect(keywords.first, 'Given ');
      expect(keywords[1], 'When ');
      // ui.waitFor reads as an outcome.
      expect(keywords[4], 'Then ');
    });

    test('attachments carry failure PNGs only', () {
      final envelopes = _envelopes(
        FlowCucumberReport.forRun(_flow, _failedRun(), startedAt: _startedAt)!,
      );
      final attachments = _ofType(envelopes, 'attachment').toList();

      // The failed step contributes before+after. The passing step's
      // filmstrip PNG and the blocked step (no PNGs) contribute nothing.
      expect(attachments, hasLength(2));
      expect(attachments.map((a) => a['fileName']), [
        'pay-before.png',
        'pay-after.png',
      ]);
      for (final attachment in attachments) {
        expect(attachment['mediaType'], 'image/png');
        expect(attachment['contentEncoding'], 'BASE64');
      }
      expect(base64Decode(attachments[0]['body'] as String), _before);
      expect(base64Decode(attachments[1]['body'] as String), _after);
      expect(
        attachments.map((a) => a['testStepId']).toSet(),
        hasLength(1),
        reason: 'both images belong to the same failed step',
      );
    });

    test('the calls a step made ride along as text, passing or not', () {
      // The screenshots are triage; the calls are the thing you can replay,
      // so they are not reserved for the step that broke.
      const signIn = "curl -X POST 'https://api.example.com/sessions'";
      const pay = "curl -X POST 'https://api.example.com/pay'";
      final run = FlowRunnerState.error(
        flow: _flow,
        failedStepIndex: 2,
        errorMessage: 'payment screen never appeared',
        completedSteps: [
          _result(StepOutcome.success, curlCommands: const [signIn]),
          _result(StepOutcome.success),
          _result(
            StepOutcome.failed,
            errorMessage: 'payment screen never appeared',
            screenshot: _after,
            curlCommands: const [pay, '$pay --retry'],
          ),
        ],
      );

      final attachments = _ofType(
        _envelopes(
          FlowCucumberReport.forRun(_flow, run, startedAt: _startedAt)!,
        ),
        'attachment',
      ).toList();

      final text = attachments
          .where((a) => a['mediaType'] == 'text/plain')
          .toList();
      expect(text, hasLength(2), reason: 'one per step that made a call');
      expect(text.map((a) => a['fileName']), [
        'open-requests.sh',
        'pay-requests.sh',
      ]);
      for (final attachment in text) {
        expect(
          attachment['contentEncoding'],
          'IDENTITY',
          reason: 'plain text, so the formatter shows it as text',
        );
      }
      expect(text.first['body'], signIn);
      expect(
        text.last['body'],
        '$pay\n\n$pay --retry',
        reason: 'a step can make more than one call',
      );

      expect(
        attachments.where((a) => a['mediaType'] == 'image/png'),
        hasLength(1),
        reason: 'the PNG is still only the failed step',
      );
    });

    test('outcomes map onto Cucumber statuses', () {
      final envelopes = _envelopes(
        FlowCucumberReport.forRun(_flow, _failedRun(), startedAt: _startedAt)!,
      );
      final results = [
        for (final finished in _ofType(envelopes, 'testStepFinished'))
          finished['testStepResult'] as Map<String, dynamic>,
      ];

      expect(results.map((r) => r['status']), [
        'PASSED', // success
        'PASSED', // flaky
        'FAILED', // failed
        'FAILED', // blocked
        'SKIPPED', // skipped
        'SKIPPED', // never ran
      ]);
      expect(results[1]['message'], contains('Passed after a retry'));
      expect(results[2]['message'], 'payment screen never appeared');
      expect(results[3]['message'], startsWith('blocked:'));
      expect(results[0]['duration'], {'seconds': 0, 'nanos': 250000000});

      expect(_ofType(envelopes, 'testRunFinished').single['success'], isFalse);
    });

    test('a clean run reports success', () {
      final state = FlowRunnerState.flowCompleted(
        flow: _flow,
        completedSteps: [
          for (var i = 0; i < _flow.steps.length; i++)
            _result(StepOutcome.success),
        ],
      );
      final envelopes = _envelopes(
        FlowCucumberReport.forRun(_flow, state, startedAt: _startedAt)!,
      );
      expect(_ofType(envelopes, 'testRunFinished').single['success'], isTrue);
      expect(_ofType(envelopes, 'attachment'), isEmpty);
    });

    test('same input, same bytes', () {
      String build() => FlowCucumberReport.forRun(
        _flow,
        _failedRun(),
        startedAt: _startedAt,
      )!;
      expect(build(), build());
    });

    test('a flow whose steps carry params can key the report', () {
      const flow = FlowDefinition(
        id: 'search_ui',
        name: 'Search',
        description: 'Find one thing.',
        domain: 'search',
        layer: FlowLayer.ui,
        steps: [
          FlowStep(
            id: 'type',
            name: 'Type a query',
            action: 'ui.enterText',
            params: {'key': 'search', 'text': 'shoes'},
            extract: {'query': 'text'},
            when: FlowStepWhen(visible: {'key': 'search'}),
          ),
        ],
      );
      expect(flow.hashCode, flow.hashCode);
      final state = FlowRunnerState.flowCompleted(
        flow: flow,
        completedSteps: [_result(StepOutcome.success)],
      );
      expect(
        FlowCucumberReport.forRun(flow, state, startedAt: _startedAt),
        isNotNull,
      );
    });
  });

  group('FlowCucumberReport.forBatch', () {
    const other = FlowDefinition(
      id: 'login_ui',
      name: 'Login',
      layer: FlowLayer.ui,
      steps: [
        FlowStep(id: 'tap', name: 'Tap Sign in', action: 'ui.tap', params: {}),
      ],
    );

    test('writes one feature per flow into a single stream', () {
      final report = FlowCucumberReport.forBatch(
        {
          _flow: _failedRun(),
          other: FlowRunnerState.flowCompleted(
            flow: other,
            completedSteps: [_result(StepOutcome.success)],
          ),
        },
        startedAt: _startedAt,
        elapsed: const Duration(seconds: 12),
      )!;

      final envelopes = _envelopes(report);
      expect(_ofType(envelopes, 'meta'), hasLength(1));
      expect(_ofType(envelopes, 'testRunStarted'), hasLength(1));
      expect(_ofType(envelopes, 'testRunFinished'), hasLength(1));
      expect(_ofType(envelopes, 'gherkinDocument'), hasLength(2));
      expect(_ofType(envelopes, 'pickle'), hasLength(2));
      expect(_ofType(envelopes, 'testCase'), hasLength(2));

      expect(_ofType(envelopes, 'source').map((s) => s['uri']), [
        'fanny/checkout_ui.feature',
        'fanny/login_ui.feature',
      ]);

      // Every test case is tied to the one test run.
      final runId = _ofType(envelopes, 'testRunStarted').single['id'];
      for (final testCase in _ofType(envelopes, 'testCase')) {
        expect(testCase['testRunStartedId'], runId);
      }

      // One failing flow sinks the batch.
      expect(_ofType(envelopes, 'testRunFinished').single['success'], isFalse);
    });

    test('ignores flows that never ran', () {
      expect(
        FlowCucumberReport.forBatch({_flow: const FlowRunnerState.idle()}),
        isNull,
      );
    });
  });

  group('file names', () {
    test('are stamped and slugged', () {
      expect(
        FlowCucumberReport.fileNameFor(_flow, at: _startedAt),
        'fanny-checkout_ui-20260216-154233.ndjson',
      );
      expect(
        FlowCucumberReport.batchFileName(at: _startedAt),
        'fanny-run-all-20260216-154233.ndjson',
      );
    });
  });
}
