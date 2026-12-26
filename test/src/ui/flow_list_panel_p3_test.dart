@TestOn('vm')
library;

import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';
import 'package:fanny/src/ui/flow_runner_scope.dart';

const _checkout = FlowDefinition(
  id: 'checkout_ui',
  name: 'Checkout',
  domain: 'checkout',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(id: 'pay', name: 'Tap Checkout', action: 'ui.tap', params: {}),
  ],
);

const _login = FlowDefinition(
  id: 'login_ui',
  name: 'Login',
  domain: 'auth',
  layer: FlowLayer.ui,
  description: 'Sign-in happy path',
  steps: [
    FlowStep(id: 'submit', name: 'Submit', action: 'ui.tap', params: {}),
  ],
);

const _manual = FlowDefinition(
  id: 'note_ui',
  name: 'Ask for note',
  domain: 'auth',
  layer: FlowLayer.ui,
  excludeFromRunAll: true,
  steps: [
    FlowStep(id: 'open', name: 'Open note', action: 'ui.tap', params: {}),
  ],
);

FlowRunnerCubit _idleCubit() {
  final cubit = FlowRunnerCubit();
  return cubit;
}

Future<void> _pumpList(
  WidgetTester tester, {
  required List<FlowDefinition> flows,
  Map<String, FlowRunnerState> states = const {},
  String searchQuery = '',
  VoidCallback? onClearSearch,
  Size size = const Size(390, 844),
  Brightness brightness = Brightness.light,
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(
        size: size,
        platformBrightness: brightness,
      ),
      child: MaterialApp(
        theme: FannyPalette.chromeFor(brightness),
        home: Scaffold(
          body: FlowRunnerScope(
            cubit: _idleCubit(),
            child: FlowListPanel(
              flows: flows,
              flowStatesById: states,
              selectedFlow: null,
              onFlowSelected: (_) {},
              onRunAllFlows: (_) {},
              onResetAllData: () {},
              isRunningAllFlows: false,
              hasAnyFlowData: states.isNotEmpty,
              searchQuery: searchQuery,
              onClearSearch: onClearSearch,
            ),
          ),
        ),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  group('formatCompactDuration', () {
    test('formats ms, fractional seconds, and minutes', () {
      expect(
        FannyPalette.formatCompactDuration(const Duration(milliseconds: 420)),
        '420ms',
      );
      expect(
        FannyPalette.formatCompactDuration(const Duration(milliseconds: 1400)),
        '1.4s',
      );
      expect(
        FannyPalette.formatCompactDuration(const Duration(seconds: 12)),
        '12s',
      );
      expect(
        FannyPalette.formatCompactDuration(const Duration(seconds: 72)),
        '1m 12s',
      );
    });
  });

  Finder flowTitle(String name) => find.descendant(
        of: find.byType(ListTile),
        matching: find.text(name),
      );

  testWidgets('search filters by name, id, domain, and tags', (tester) async {
    await _pumpList(
      tester,
      flows: const [_checkout, _login, _manual],
      searchQuery: 'manual',
    );

    expect(flowTitle('Ask for note'), findsOneWidget);
    expect(flowTitle('Checkout'), findsNothing);
    expect(flowTitle('Login'), findsNothing);

    await _pumpList(
      tester,
      flows: const [_checkout, _login, _manual],
      searchQuery: 'checkout_ui',
    );
    expect(flowTitle('Checkout'), findsOneWidget);
    expect(flowTitle('Login'), findsNothing);

    await _pumpList(
      tester,
      flows: const [_checkout, _login, _manual],
      searchQuery: 'auth',
    );
    expect(flowTitle('Login'), findsOneWidget);
    expect(flowTitle('Ask for note'), findsOneWidget);
    expect(flowTitle('Checkout'), findsNothing);
  });

  testWidgets('empty search shows clear search & filters action', (
    tester,
  ) async {
    var cleared = false;
    await _pumpList(
      tester,
      flows: const [_checkout, _login],
      searchQuery: 'zzzz-no-match',
      onClearSearch: () => cleared = true,
    );

    expect(find.text('No flows match search or filters.'), findsOneWidget);
    expect(find.text('Clear search & filters'), findsOneWidget);

    await tester.tap(find.text('Clear search & filters'));
    await tester.pump();
    expect(cleared, isTrue);
  });

  testWidgets('shows compact total run duration with tabular figures', (
    tester,
  ) async {
    const completed = FlowRunnerState.flowCompleted(
      flow: _checkout,
      completedSteps: [
        StepResult(
          rawResult: {},
          extracted: {},
          duration: Duration(milliseconds: 400),
        ),
        StepResult(
          rawResult: {},
          extracted: {},
          duration: Duration(milliseconds: 1000),
        ),
      ],
    );

    await _pumpList(
      tester,
      flows: const [_checkout, _login],
      states: {_checkout.id: completed},
    );

    expect(find.text('1.4s'), findsOneWidget);

    final durationText = tester.widget<Text>(find.text('1.4s'));
    expect(
      durationText.style?.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
  });

  testWidgets('Not run outcome filter isolates unexecuted flows', (
    tester,
  ) async {
    const passed = FlowRunnerState.flowCompleted(
      flow: _checkout,
      completedSteps: [
        StepResult(rawResult: {}, extracted: {}),
      ],
    );
    const failed = FlowRunnerState.error(
      flow: _login,
      failedStepIndex: 0,
      errorMessage: 'boom',
      completedSteps: [
        StepResult(
          rawResult: {},
          extracted: {},
          outcome: StepOutcome.failed,
          errorMessage: 'boom',
        ),
      ],
    );

    await _pumpList(
      tester,
      flows: const [_checkout, _login, _manual],
      states: {
        _checkout.id: passed,
        _login.id: failed,
      },
    );

    final notRun = find.text('Not run');
    expect(notRun, findsOneWidget);
    await tester.ensureVisible(notRun);
    await tester.pumpAndSettle();
    await tester.tap(notRun);
    await tester.pumpAndSettle();

    expect(flowTitle('Ask for note'), findsOneWidget);
    expect(flowTitle('Checkout'), findsNothing);
    expect(flowTitle('Login'), findsNothing);
  });

  testWidgets('outcome chips stay within 390px width', (tester) async {
    await _pumpList(
      tester,
      flows: const [_checkout, _login, _manual],
      size: const Size(390, 844),
    );

    expect(find.text('All'), findsWidgets);
    expect(find.text('Passed'), findsOneWidget);
    expect(find.text('Failed'), findsOneWidget);
    expect(find.text('Not run'), findsOneWidget);

    final error = tester.takeException();
    expect(error, isNull);
  });

  testWidgets('dark palette paints paper/ink for list chrome', (tester) async {
    await _pumpList(
      tester,
      flows: const [_checkout, _login],
      brightness: Brightness.dark,
    );

    final materials = tester.widgetList<Material>(find.byType(Material));
    expect(
      materials.any((m) => m.color == FannyColors.dark.paper),
      isTrue,
      reason: 'dock or header should use dark paper',
    );

    final title = tester.widgetList<Text>(find.text('Checkout')).first;
    expect(title.style?.color, FannyColors.dark.ink);
  });

  testWidgets('FlowRunnerPage header toggles inline search', (tester) async {
    FannyAssets.extraCatalog = () async => jsonEncode({
          'flows': [
            {
              'id': _checkout.id,
              'name': _checkout.name,
              'domain': _checkout.domain,
              'layer': 'ui',
              'steps': [
                {
                  'id': 'pay',
                  'name': 'Tap Checkout',
                  'action': 'ui.tap',
                  'params': {},
                },
              ],
            },
            {
              'id': _login.id,
              'name': _login.name,
              'domain': _login.domain,
              'layer': 'ui',
              'steps': [
                {
                  'id': 'submit',
                  'name': 'Submit',
                  'action': 'ui.tap',
                  'params': {},
                },
              ],
            },
          ],
        });
    addTearDown(() => FannyAssets.extraCatalog = null);

    tester.view.physicalSize = const Size(1600, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      const MaterialApp(home: FlowRunnerPage()),
    );
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (find.text(_checkout.name).evaluate().isNotEmpty) break;
    }

    expect(find.byTooltip('Search flows'), findsOneWidget);
    await tester.tap(find.byTooltip('Search flows'));
    await tester.pump();

    expect(find.byType(TextField), findsOneWidget);
    expect(find.text('Search flows...'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'login');
    await tester.pump();

    expect(flowTitle('Login'), findsOneWidget);
    expect(flowTitle('Checkout'), findsNothing);

    await tester.tap(find.byTooltip('Close search'));
    await tester.pump();
    expect(find.byType(TextField), findsNothing);
    expect(flowTitle('Checkout'), findsOneWidget);
  });
}
