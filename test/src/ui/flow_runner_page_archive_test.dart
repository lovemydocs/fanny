@TestOn('vm')
// The web test harness does not serve this package's flow assets, so the
// page never loads a catalog there and the execution panel never renders.
// CI runs `flutter test` on the VM; keep this file there rather than
// leaving a red test for anyone who tries `--platform chrome`.
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

const _flow = FlowDefinition(
  id: 'checkout_ui',
  name: 'Checkout',
  domain: 'checkout',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(id: 'pay', name: 'Tap Checkout', action: 'ui.tap', params: {}),
  ],
);

const _otherFlow = FlowDefinition(
  id: 'login_ui',
  name: 'Login',
  domain: 'login',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(id: 'submit', name: 'Submit login', action: 'ui.tap', params: {}),
  ],
);

/// The page only renders the execution panel for a flow it has loaded, so
/// the archived flow has to exist in the catalog, as it does in a real app.
String _catalogJson() => jsonEncode({
  'flows': [
    {
      'id': _flow.id,
      'name': _flow.name,
      'domain': _flow.domain,
      'layer': 'ui',
      'steps': [
        for (final step in _flow.steps)
          {
            'id': step.id,
            'name': step.name,
            'action': step.action,
            'params': step.params,
          },
      ],
    },
    {
      'id': _otherFlow.id,
      'name': _otherFlow.name,
      'domain': _otherFlow.domain,
      'layer': 'ui',
      'steps': [
        for (final step in _otherFlow.steps)
          {
            'id': step.id,
            'name': step.name,
            'action': step.action,
            'params': step.params,
          },
      ],
    },
  ],
});

Future<void> _pumpPage(
  WidgetTester tester, {
  Widget home = const FlowRunnerPage(),
}) async {
  tester.view.physicalSize = const Size(1600, 1200);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: home));
  // Bounded pumps, not pumpAndSettle: something on this page keeps
  // animating, so settling never completes under the web harness.
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Pumps until [finder] matches, or gives up. The catalog loads
/// asynchronously and the web harness schedules that noticeably slower
/// than the VM, so a fixed pump count is not enough.
Future<void> _pumpUntilFound(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 60 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// Only type errors matter here; a RenderFlex overflow is layout noise.
void _expectNoTypeError(WidgetTester tester) {
  final error = tester.takeException();
  if (error == null) return;
  expect(error, isNot(isA<TypeError>()), reason: '$error');
}

Finder get _headerMoreActions => find.byWidgetPredicate(
  (widget) =>
      widget is PopupMenuButton && widget.tooltip == 'More actions',
);

/// Header overflow menu (first "More actions"); dock menu is second when shown.
Finder get _headerMoreButton => _headerMoreActions.first;

void main() {
  setUp(() {
    FlowRunArchive.clear();
    UiFlowConfig.exportRunFile = null;
    FannyAssets.extraCatalog = () async => _catalogJson();
  });
  tearDown(() {
    FlowRunArchive.clear();
    UiFlowConfig.exportRunFile = null;
    FannyAssets.extraCatalog = null;
    FannyAssets.extraCatalogLabel = 'Host';
  });

  /// Where the catalog came from is the host's business — it hands Fanny a
  /// string — so the list says what the host told it to say. A catalog
  /// fetched from a URL reads `Remote`, and nothing else in the app changes.
  testWidgets('flows from the host catalog carry the tag the host chose', (
    tester,
  ) async {
    FannyAssets.extraCatalogLabel = 'Remote';

    await _pumpPage(tester);
    await _pumpUntilFound(tester, find.text(_flow.name));

    expect(find.text(_flow.name), findsWidgets);
    expect(find.text('Remote'), findsWidgets);
    expect(find.text('Host'), findsNothing);
  });

  testWidgets('opens with an archived run without blowing up', (tester) async {
    FlowRunArchive.record(
      const FlowRunnerState.flowCompleted(
        flow: _flow,
        completedSteps: [StepResult(rawResult: {}, extracted: {})],
      ),
    );

    await _pumpPage(tester);
    _expectNoTypeError(tester);
  });

  testWidgets('renders the archived run in the execution panel', (
    tester,
  ) async {
    FlowRunArchive.record(
      const FlowRunnerState.error(
        flow: _flow,
        failedStepIndex: 0,
        errorMessage: 'payment screen never appeared',
        completedSteps: [
          StepResult(
            rawResult: {},
            extracted: {},
            outcome: StepOutcome.failed,
            errorMessage: 'payment screen never appeared',
          ),
        ],
      ),
    );

    await _pumpPage(tester);
    await _pumpUntilFound(tester, find.text('JUnit'));
    // The archived run is on screen, so its exports are reachable.
    expect(find.text('JUnit'), findsOneWidget);
    _expectNoTypeError(tester);
  });

  testWidgets('opens clean with an empty archive', (tester) async {
    await _pumpPage(tester);
    _expectNoTypeError(tester);
  });

  testWidgets('host actions are available after a completed run', (
    tester,
  ) async {
    const finished = FlowRunnerState.flowCompleted(
      flow: _flow,
      completedSteps: [StepResult(rawResult: {}, extracted: {})],
    );
    FlowRunArchive.record(finished);
    await _pumpPage(
      tester,
      home: Builder(
        builder: (context) => Scaffold(
          body: TextButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const FlowRunnerPage()),
            ),
            child: const Text('Open Fanny'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open Fanny'));
    // Sidebar is 360px, so the compact "App" label is used.
    final backLabel = find.text('App');
    final checkout = find.widgetWithText(ListTile, _flow.name);
    await _pumpUntilFound(tester, checkout);
    expect(checkout, findsOneWidget);
    expect(tester.takeException(), isNull);
    expect(find.text('Fanny'), findsWidgets);
    expect(find.text('Record'), findsOneWidget);
    final headerMore = tester.widget<PopupMenuButton<dynamic>>(
      _headerMoreButton,
    );
    expect(headerMore.enabled, isTrue);
    expect(
      tester.getCenter(backLabel).dy,
      closeTo(tester.getCenter(_headerMoreButton).dy, 2),
    );

    await tester.tap(_headerMoreButton);
    await tester.pumpAndSettle();
    expect(find.text('Copy screen outline'), findsOneWidget);
    expect(find.text('Paste'), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    final back = find.ancestor(
      of: backLabel,
      matching: find.byWidgetPredicate((widget) => widget is TextButton),
    );
    await tester.tap(back);
    await tester.pumpAndSettle();

    expect(backLabel, findsNothing);
    expect(find.text('Open Fanny'), findsOneWidget);
    expect(FlowRunArchive.forFlow(_flow.id), same(finished));
  });

  testWidgets('host actions stay disabled between running steps', (
    tester,
  ) async {
    var leaveCalls = 0;
    UiFlowConfig.leaveRunnerShell = (_) async {
      leaveCalls++;
    };
    addTearDown(() => UiFlowConfig.leaveRunnerShell = null);
    FlowRunArchive.record(
      const FlowRunnerState.stepCompleted(
        flow: _flow,
        completedStepIndex: 0,
        completedSteps: [StepResult(rawResult: {}, extracted: {})],
      ),
    );
    await _pumpPage(tester);
    _expectNoTypeError(tester);

    final back = find.ancestor(
      of: find.text('App'),
      matching: find.byWidgetPredicate((widget) => widget is TextButton),
    );
    expect(tester.widget<TextButton>(back).onPressed, isNull);
    expect(
      tester.widget<PopupMenuButton<dynamic>>(_headerMoreButton).enabled,
      isFalse,
    );
    expect(leaveCalls, 0);
  });

  testWidgets('exports only filtered visible runs with results', (
    tester,
  ) async {
    String? fileName;
    String? contents;
    UiFlowConfig.exportRunFile = (name, bytes) async {
      fileName = name;
      contents = utf8.decode(bytes);
    };
    FlowRunArchive.recordBatch({
      _flow.id: const FlowRunnerState.flowCompleted(
        flow: _flow,
        completedSteps: [StepResult(rawResult: {}, extracted: {})],
      ),
      _otherFlow.id: const FlowRunnerState.flowCompleted(
        flow: _otherFlow,
        completedSteps: [StepResult(rawResult: {}, extracted: {})],
      ),
    });

    await _pumpPage(tester);

    final dockMore = _headerMoreActions.last;
    await tester.tap(dockMore);
    await tester.pumpAndSettle();
    expect(find.text('Export Cucumber (2)'), findsOneWidget);
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();

    // Domain chips render label and count separately; the filter rail is first.
    await tester.tap(find.text('Checkout').first);
    await tester.pump();

    await tester.tap(dockMore);
    await tester.pumpAndSettle();
    final exportButton = find.text('Export Cucumber (1)');
    expect(exportButton, findsOneWidget);

    await tester.tap(exportButton);
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      _expectNoTypeError(tester);
    }

    expect(fileName, startsWith('fanny-run-all-'));
    final envelopes = const LineSplitter()
        .convert(contents!)
        .map((line) => jsonDecode(line) as Map<String, dynamic>);
    expect(
      envelopes.where((envelope) => envelope.containsKey('gherkinDocument')),
      hasLength(1),
    );
  });
}
