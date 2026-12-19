import 'dart:async';
import 'dart:convert';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The two halves of starting a flow from outside the app, which only meet in
/// a live tree: Fanny walks for an Overlay with no host context to start from,
/// and the launcher has to accept what that walk found.
///
/// 1.3.0 shipped them mismatched. `ext.fanny.run` answered `started: true` and
/// the launch threw "No Overlay widget found" one microtask later, because
/// `Overlay.of` looks at ancestors and the context it was handed *was* the
/// Overlay.
void main() {
  testWidgets('the context Fanny finds resolves to an Overlay', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );

    final context = FannyService.overlayContext();
    expect(context, isNotNull, reason: 'a MaterialApp has a Navigator');

    expect(
      Overlay.maybeOf(context!),
      isNull,
      reason: 'the ancestor lookup cannot see the Overlay it is standing on',
    );
    expect(UiFlowLauncher.overlayFor(context), isNotNull);
    expect(UiFlowLauncher.overlayFor(context).mounted, isTrue);
  });

  testWidgets('a context below an Overlay still resolves to the nearest one', (
    tester,
  ) async {
    late BuildContext inner;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              inner = context;
              return const Text('Home');
            },
          ),
        ),
      ),
    );

    expect(UiFlowLauncher.overlayFor(inner), same(Overlay.of(inner)));
  });

  testWidgets('with no Overlay at all, run says so instead of starting', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Text('No navigator here'),
      ),
    );

    FlowCatalog.replace(const [
      FlowDefinition(
        id: 'smoke',
        name: 'Smoke',
        layer: FlowLayer.ui,
        steps: [],
      ),
    ]);
    addTearDown(() => FlowCatalog.replace(const []));

    final body = await FannyService.handle('run', const {'flowId': 'smoke'});

    expect(body['ok'], isFalse);
    expect(body['started'], isNull);
    expect('${body['error']}', contains('No Overlay'));
  });

  /// A failed run keeps the HUD up so a tester can read it, which used to put
  /// that run out of a script's reach entirely: the archive is written when
  /// the HUD goes away, so `report` answered "nothing has run yet" about the
  /// failure it was looking at, and `ping.isRunning` stayed true for ever.
  /// Those two together are a gate that waits out its budget and then exits
  /// green on a red flow.
  testWidgets('a failed run is readable, and close lets the next one start', (
    tester,
  ) async {
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiFlowConfig.captureFailureScreenshots = false;
    FlowHandlerRegistry.instance.clear();
    registerFannyUiHandlers(FlowHandlerRegistry.instance);
    FlowCatalog.replace(const [
      FlowDefinition(
        id: 'misses',
        name: 'Taps what is not there',
        layer: FlowLayer.ui,
        steps: [
          FlowStep(
            id: 'tap',
            name: 'Tap a widget that does not exist',
            action: 'ui.tap',
            params: {'key': 'nope', 'timeoutSeconds': 1},
          ),
        ],
      ),
    ]);
    addTearDown(() {
      if (UiFlowLauncher.isActive) UiFlowLauncher.dispose();
      FlowCatalog.replace(const []);
      FlowRunArchive.clear();
      FlowHandlerRegistry.instance.clear();
      UiFlowConfig.captureFailureScreenshots = true;
      UiFlowConfig.resetPace();
    });

    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );

    // Not awaited here: the launch waits on real delays, and nothing advances
    // a widget test's clock but a pump.
    unawaited(FannyService.handle('run', const {'flowId': 'misses'}));

    Map<String, Object?> body = const {};
    final watch = Stopwatch()..start();
    while (watch.elapsed < const Duration(seconds: 20)) {
      await tester.pump(const Duration(milliseconds: 50));
      body = await FannyService.handle('report', const {'flowId': 'misses'});
      if (body['ok'] == true) {
        final status = (jsonDecode('${body['report']}') as Map)['status'];
        if (status == 'error') break;
      }
    }

    expect(
      FlowRunArchive.isEmpty,
      isTrue,
      reason: 'the HUD is still up, so nothing has been archived',
    );
    expect(body['ok'], isTrue, reason: 'the live run is readable anyway');
    final report = jsonDecode('${body['report']}') as Map<String, Object?>;
    expect(report['status'], 'error');
    expect(
      '${(report['steps'] as List).first}',
      contains('nope'),
      reason: 'and it names the step that failed',
    );

    // The HUD is up and the launcher refuses a second run while it is.
    expect(UiFlowLauncher.isActive, isTrue);
    final blocked = await FannyService.handle('run', const {
      'flowId': 'misses',
    });
    expect(blocked['ok'], isFalse);

    final closed = await FannyService.handle('close', const {});
    await tester.pump();

    expect(closed['closed'], isTrue);
    expect(UiFlowLauncher.isActive, isFalse);
    expect(
      FlowRunArchive.isEmpty,
      isFalse,
      reason: 'closing archives the run, so the report still answers',
    );
    final after = await FannyService.handle('report', const {
      'flowId': 'misses',
    });
    expect(after['ok'], isTrue);
  });

  testWidgets('close with no HUD up is an answer, not an error', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );

    final body = await FannyService.handle('close', const {});

    expect(body['ok'], isTrue);
    expect(body['closed'], isFalse);
    expect(body['wasActive'], isFalse);
  });
}
