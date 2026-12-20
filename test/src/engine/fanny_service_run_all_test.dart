import 'dart:async';
import 'dart:convert';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// Run All driven from outside the app.
///
/// The thing that needs proving is not that the batch starts — `launchBatch`
/// already did that behind the button — but that a caller with no screen can
/// tell how far in it is. Nothing published that: the finished flows lived in
/// a local inside `launchBatch`, `FlowRunArchive` is cleared at the start and
/// written at the end, and `ping.isRunning` is "the HUD is up". A poller
/// watching a per-flow report would have seen `completed` once per flow and
/// stopped on the first one.

/// Passes anywhere: nothing has that key, so it is already gone.
FlowStep get _passes => const FlowStep(
  id: 'gone',
  name: 'Nothing to wait for',
  action: 'ui.waitUntilGone',
  params: {'key': 'nope', 'timeoutSeconds': 1},
);

/// Fails anywhere, for the same reason.
FlowStep get _fails => const FlowStep(
  id: 'tap',
  name: 'Tap a widget that does not exist',
  action: 'ui.tap',
  params: {'key': 'nope', 'timeoutSeconds': 1},
);

FlowDefinition _flow(
  String id,
  List<FlowStep> steps, {
  bool hidden = false,
  bool excludeFromRunAll = false,
  bool mutates = false,
}) => FlowDefinition(
  id: id,
  name: id,
  layer: FlowLayer.ui,
  hidden: hidden,
  excludeFromRunAll: excludeFromRunAll,
  mutates: mutates,
  steps: steps,
);

void _useCatalog(List<FlowDefinition> flows) {
  UiFlowConfig.pace.value = UiFlowPace.fast;
  UiFlowConfig.captureFailureScreenshots = false;
  // The default pops the only route out from under the test, and the default
  // reopen pushes the whole runner page over it.
  UiFlowConfig.leaveRunnerShell = (_) async {};
  UiFlowConfig.reopenFannyFlow = (_) {};
  FlowHandlerRegistry.instance.clear();
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  FlowCatalog.replace(flows);
  addTearDown(() {
    if (UiFlowLauncher.isActive) UiFlowLauncher.dispose();
    FlowCatalog.replace(const []);
    FlowRunArchive.clear();
    FlowHandlerRegistry.instance.clear();
    UiFlowConfig.leaveRunnerShell = null;
    UiFlowConfig.reopenFannyFlow = null;
    UiFlowConfig.captureFailureScreenshots = true;
    UiFlowConfig.resetPace();
  });
}

Map<String, Object?> _batch(Map<String, Object?> body) =>
    jsonDecode('${body['report']}') as Map<String, Object?>;

/// Makes a service call and pumps until it answers.
///
/// A launch reports itself started only after a real delay — `_startFailure`
/// waits 50ms before its first look — and nothing advances a widget test's
/// clock but a pump. So `await FannyService.handle('runAll', …)` with no pump
/// behind it is not a slow test, it is a deadlock: the call waits for a timer
/// and the test waits for the call.
Future<Map<String, Object?>> _callWhilePumping(
  WidgetTester tester,
  String method, [
  Map<String, String> params = const {},
]) async {
  Map<String, Object?>? answer;
  unawaited(FannyService.handle(method, params).then((body) => answer = body));
  final watch = Stopwatch()..start();
  while (answer == null && watch.elapsed < const Duration(seconds: 20)) {
    await tester.pump(const Duration(milliseconds: 50));
  }
  final body = answer;
  if (body == null) fail('$method never answered');
  return body;
}

/// Pumps until the batch report leaves `running`, and returns its last
/// reading. [onReading] sees every reading on the way.
///
/// A test that starts a batch and ends without draining it leaves a timer
/// pending and fails on the way out, which says nothing about the batch.
Future<Map<String, Object?>> _pumpUntilBatchEnds(
  WidgetTester tester, {
  void Function(Map<String, Object?> reading)? onReading,
}) async {
  Map<String, Object?> report = const {};
  final watch = Stopwatch()..start();
  while (watch.elapsed < const Duration(seconds: 30)) {
    await tester.pump(const Duration(milliseconds: 50));
    final body = await FannyService.handle('report', const {'format': 'batch'});
    if (body['ok'] != true) continue;
    report = _batch(body);
    onReading?.call(report);
    if (report['status'] != 'running') break;
  }
  return report;
}

void main() {
  testWidgets('runAll reports the batch while it runs, and names the failure', (
    tester,
  ) async {
    _useCatalog([
      _flow('first', [_passes]),
      _flow('misses', [_fails]),
      _flow('last', [_passes]),
      _flow('fragment', [_passes], hidden: true),
      _flow('manual', [_passes], excludeFromRunAll: true),
    ]);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );

    final started = await _callWhilePumping(tester, 'runAll');
    expect(started['ok'], isTrue);
    expect(
      started['flowIds'],
      ['first', 'misses', 'last'],
      reason: 'a hidden flow and an excludeFromRunAll one are not in Run All',
    );
    expect(started['count'], 3);

    var sawPartial = false;
    var sawRunningRow = false;
    final report = await _pumpUntilBatchEnds(
      tester,
      onReading: (reading) {
        if (reading['status'] == 'running' &&
            (reading['done'] as int) > 0 &&
            (reading['pending'] as List?)?.isNotEmpty == true) {
          sawPartial = true;
        }
        final rows = (reading['flows'] as List).cast<Map<String, Object?>>();
        if (rows.any((row) => row['status'] == 'running')) {
          sawRunningRow = true;
        }
      },
    );

    expect(
      sawPartial,
      isTrue,
      reason: 'the point of the batch report: done 1 of 3, with 2 to come',
    );
    expect(
      sawRunningRow,
      isTrue,
      reason: 'the flow on screen is a row of its own, not a gap in the list',
    );
    expect(report['status'], 'error');
    expect(report['total'], 3);
    expect(report['done'], 3);
    expect(report['passed'], 2);
    expect(report['failed'], 1);
    expect(report['pending'], isNull);

    final flows = (report['flows'] as List).cast<Map<String, Object?>>();
    expect(
      [for (final flow in flows) flow['flowId']],
      ['first', 'misses', 'last'],
    );
    final failed = flows.firstWhere((flow) => flow['flowId'] == 'misses');
    expect(failed['status'], 'error');
    expect('${(failed['failures'] as List).single}', contains('nope'));
  });

  testWidgets('a batch is readable after it ends, and close lets another run', (
    tester,
  ) async {
    _useCatalog([
      _flow('first', [_passes]),
      _flow('second', [_passes]),
    ]);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );

    await _callWhilePumping(tester, 'runAll');
    final report = await _pumpUntilBatchEnds(tester);

    expect(report['status'], 'completed');
    expect(report['passed'], 2);
    expect(report['elapsedMs'], isNotNull);

    // A batch hands its summary back and disposes its own HUD, so unlike a
    // single run that failed there is nothing left for `close` to do, and the
    // next batch can start straight away.
    expect(UiFlowLauncher.isActive, isFalse);
    final closed = await FannyService.handle('close', const {});
    expect(closed['wasActive'], isFalse);
    await tester.pump();

    final after = await FannyService.handle('report', const {
      'format': 'batch',
    });
    expect(after['ok'], isTrue, reason: 'closing does not lose the batch');
    expect(_batch(after)['status'], 'completed');
  });

  testWidgets('only= runs the ids it is given, in that order', (tester) async {
    _useCatalog([
      _flow('first', [_passes]),
      _flow('second', [_passes]),
      _flow('manual', [_passes], excludeFromRunAll: true),
    ]);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );

    final started = await _callWhilePumping(tester, 'runAll', const {
      'only': 'manual, first',
    });

    expect(started['ok'], isTrue);
    expect(started['flowIds'], [
      'manual',
      'first',
    ], reason: 'a caller that names a flow has already decided');
    expect(started['steps'], 2);

    final report = await _pumpUntilBatchEnds(tester);
    expect(
      [for (final flow in (report['flows'] as List)) flow['flowId']],
      ['manual', 'first'],
      reason: 'and that is the order it ran them in',
    );
  });

  testWidgets('an unknown id in only= is an answer, not a half batch', (
    tester,
  ) async {
    _useCatalog([
      _flow('first', [_passes]),
    ]);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );

    final body = await _callWhilePumping(tester, 'runAll', const {
      'only': 'first,typo',
    });

    expect(body['ok'], isFalse);
    expect('${body['error']}', contains('"typo"'));
    expect('${body['error']}', contains('Loaded: first'));
    expect(UiFlowLauncher.isActive, isFalse);
  });

  testWidgets('a mutating flow in the set needs confirm, as run does', (
    tester,
  ) async {
    _useCatalog([
      _flow('first', [_passes]),
      _flow('books_a_slot', [_passes], mutates: true),
    ]);

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );

    final refused = await _callWhilePumping(tester, 'runAll');
    expect(refused['ok'], isFalse);
    expect('${refused['error']}', contains('books_a_slot'));
    expect(UiFlowLauncher.isActive, isFalse);

    final started = await _callWhilePumping(tester, 'runAll', const {
      'confirm': 'true',
    });
    expect(started['ok'], isTrue);
    expect(started['count'], 2);

    final report = await _pumpUntilBatchEnds(tester);
    expect(report['status'], 'completed');
  });

  test('batch report with nothing run says so', () async {
    final body = await FannyService.handle('report', const {'format': 'batch'});
    expect(body['ok'], isFalse);
    expect('${body['error']}', contains('Nothing has run yet'));
  });

  test('runAll is in the handshake', () async {
    expect(FannyService.methods, contains('runAll'));
    final ping = await FannyService.handle('ping', const {});
    expect(ping['methods'], contains('runAll'));
  });
}
