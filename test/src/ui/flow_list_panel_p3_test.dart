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

const _network = FlowDefinition(
  id: 'pay_mw',
  name: 'Charge card',
  domain: 'checkout',
  layer: FlowLayer.mw,
  mutates: true,
  steps: [
    FlowStep(
      id: 'charge',
      name: 'POST /charge',
      action: 'http.request',
      params: {},
    ),
  ],
);

const _hostFlow = FlowDefinition(
  id: 'remote_smoke',
  name: 'Remote smoke',
  domain: 'general',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(id: 'open', name: 'Open home', action: 'ui.tap', params: {}),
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
  Set<String> hostFlowIds = const {},
  String hostFlowLabel = 'Host',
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
              hostFlowIds: hostFlowIds,
              hostFlowLabel: hostFlowLabel,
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

  testWidgets(
    'layer filter is a single-line equal-width segmented control',
    (tester) async {
      await _pumpList(
        tester,
        flows: const [_checkout, _login, _network],
        size: const Size(390, 844),
      );

      expect(find.text('All 3'), findsOneWidget);
      expect(find.text('Network 1'), findsOneWidget);
      expect(find.text('UI 2'), findsOneWidget);

      Rect segmentRect(String label) {
        final material = find
            .ancestor(
              of: find.text(label),
              matching: find.byType(Material),
            )
            .first;
        return tester.getRect(material);
      }

      final allSegment = segmentRect('All 3');
      final networkSegment = segmentRect('Network 1');
      final uiSegment = segmentRect('UI 2');

      // Single-line control: segment materials sit inside the 30px track.
      expect(allSegment.height, lessThanOrEqualTo(30));
      expect(networkSegment.height, lessThanOrEqualTo(30));
      expect(uiSegment.height, lessThanOrEqualTo(30));

      expect(
        (allSegment.width - networkSegment.width).abs(),
        lessThan(1.5),
        reason: 'All and Network segments should share equal width',
      );
      expect(
        (networkSegment.width - uiSegment.width).abs(),
        lessThan(1.5),
        reason: 'Network and UI segments should share equal width',
      );

      // Full-width track: the three segments span nearly the filter row.
      final span = uiSegment.right - allSegment.left;
      expect(span, greaterThan(350));

      final allText = tester.widget<Text>(find.text('All 3'));
      final rootSpan = allText.textSpan! as TextSpan;
      expect(rootSpan.toPlainText(), 'All 3');
      final countStyle = rootSpan.children!.whereType<TextSpan>().last.style;
      expect(
        countStyle?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      await tester.tap(find.text('Network 1'));
      await tester.pumpAndSettle();
      expect(flowTitle('Charge card'), findsOneWidget);
      expect(flowTitle('Checkout'), findsNothing);
    },
  );

  testWidgets(
    'selected layer segment uses elevated fill in light and dark',
    (tester) async {
      Future<Color?> selectedFill(Brightness brightness) async {
        await _pumpList(
          tester,
          flows: const [_checkout, _network],
          brightness: brightness,
        );
        // Default selection is All; its Material is the elevated segment.
        return tester
            .widget<Material>(
              find
                  .ancestor(
                    of: find.text('All 2'),
                    matching: find.byType(Material),
                  )
                  .first,
            )
            .color;
      }

      final lightFill = await selectedFill(Brightness.light);
      expect(lightFill, FannyColors.light.paper);

      final darkFill = await selectedFill(Brightness.dark);
      expect(darkFill, isNotNull);
      expect(
        darkFill!.computeLuminance(),
        greaterThan(FannyColors.dark.inset.computeLuminance()),
        reason: 'dark selected fill must read elevated vs inset track',
      );
    },
  );

  testWidgets(
    'host pill matches Manual/Write meta geometry in light and dark',
    (tester) async {
      Future<void> expectHostMatchesManual(Brightness brightness) async {
        await _pumpList(
          tester,
          flows: const [_manual, _hostFlow, _network],
          hostFlowIds: {_hostFlow.id},
          hostFlowLabel: 'Remote',
          brightness: brightness,
        );

        final colors = FannyPalette.forBrightness(brightness);
        final remote = tester.widget<Text>(find.text('Remote'));
        final manual = tester.widget<Text>(find.text('Manual'));
        final write = tester.widget<Text>(find.text('Write'));

        expect(remote.style?.fontSize, manual.style?.fontSize);
        expect(remote.style?.fontWeight, manual.style?.fontWeight);
        expect(remote.style?.fontSize, 10);
        expect(remote.style?.fontWeight, FontWeight.w600);
        expect(remote.style?.color, colors.mutedStrong);
        expect(write.style?.fontSize, 10);

        final remoteBox = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('Remote'),
                matching: find.byType(Container),
              )
              .first,
        );
        final manualBox = tester.widget<Container>(
          find
              .ancestor(
                of: find.text('Manual'),
                matching: find.byType(Container),
              )
              .first,
        );

        final remoteDeco = remoteBox.decoration! as BoxDecoration;
        final manualDeco = manualBox.decoration! as BoxDecoration;
        expect(remoteDeco.borderRadius, manualDeco.borderRadius);
        expect(remoteBox.padding, manualBox.padding);
        expect(remoteDeco.color, colors.paper);
        expect(manualDeco.color, colors.paper);
        expect(remoteDeco.border, isNotNull);
        expect(manualDeco.border, isNotNull);

        // Host no longer uses the info source chip (icon + square radius).
        expect(
          find.descendant(
            of: find.ancestor(
              of: find.text('Remote'),
              matching: find.byType(Row),
            ),
            matching: find.byIcon(Icons.cloud_outlined),
          ),
          findsNothing,
        );
      }

      await expectHostMatchesManual(Brightness.light);
      await expectHostMatchesManual(Brightness.dark);
    },
  );

  testWidgets('FlowRunnerPage header toggles inline search', (tester) async {
    await _pumpFlowRunnerPage(tester, size: const Size(1600, 1200));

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

  testWidgets(
    'header keeps actions on the right with compact back under 480px',
    (tester) async {
      await _pumpFlowRunnerPage(
        tester,
        size: const Size(390, 844),
        withHost: true,
      );

      expect(find.byTooltip('Back to app'), findsOneWidget);
      expect(find.text('Back to app'), findsNothing);
      expect(find.text('App'), findsNothing);
      expect(
        find.widgetWithIcon(IconButton, Icons.chevron_left),
        findsOneWidget,
      );

      final back = tester.getRect(
        find.widgetWithIcon(IconButton, Icons.chevron_left),
      );
      final title = tester.getRect(find.text('Fanny').first);
      final search = tester.getRect(find.byTooltip('Search flows'));
      final record = tester.getRect(find.text('Record'));
      // Header overflow first; dock may also expose "More actions".
      final more = tester.getRect(find.byTooltip('More actions').first);

      expect(back.left, lessThan(title.left));
      expect(title.right, lessThan(search.left));
      expect(search.right, lessThanOrEqualTo(record.left + 1));
      expect(record.right, lessThanOrEqualTo(more.left + 1));
      // Spacer pushes actions toward the right edge (not packed with title).
      expect(search.left - title.right, greaterThan(40));
      expect(390 - more.right, lessThan(16));

      final overflow = tester.takeException();
      expect(overflow, isNull);
    },
  );

  testWidgets(
    'header shows labeled Back to app when pane is 480px or wider',
    (tester) async {
      // Padding trims ~12px; 520 keeps LayoutBuilder width >= 480.
      await _pumpFlowRunnerPage(
        tester,
        size: const Size(520, 844),
        withHost: true,
      );

      expect(find.text('Back to app'), findsOneWidget);
      expect(find.byTooltip('Back to app'), findsNothing);
      expect(find.text('App'), findsNothing);

      final backLabel = tester.getRect(find.text('Back to app'));
      final title = tester.getRect(find.text('Fanny').first);
      final search = tester.getRect(find.byTooltip('Search flows'));
      final more = tester.getRect(find.byTooltip('More actions').first);

      expect(backLabel.left, lessThan(title.left));
      expect(title.right, lessThan(search.left));
      expect(search.left - title.right, greaterThan(40));
      expect(520 - more.right, lessThan(16));
    },
  );

  testWidgets(
    'inline search spans header width on 390px without overflow',
    (tester) async {
      await _pumpFlowRunnerPage(
        tester,
        size: const Size(390, 844),
        withHost: true,
      );

      await tester.tap(find.byTooltip('Search flows'));
      await tester.pump();

      expect(find.byType(TextField), findsOneWidget);
      expect(find.text('Search flows...'), findsOneWidget);

      final field = tester.getRect(find.byType(TextField));
      expect(field.width, greaterThan(250));
      expect(field.right, lessThanOrEqualTo(390));
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('Close search'));
      await tester.pump();
      expect(find.byType(TextField), findsNothing);
    },
  );

  testWidgets(
    'header chrome uses paper/ink in light and dark',
    (tester) async {
      for (final brightness in [Brightness.light, Brightness.dark]) {
        final colors = FannyPalette.forBrightness(brightness);
        await _pumpFlowRunnerPage(
          tester,
          size: const Size(390, 844),
          withHost: true,
          brightness: brightness,
        );

        final materials = tester.widgetList<Material>(find.byType(Material));
        expect(
          materials.any((m) => m.color == colors.paper),
          isTrue,
          reason: '$brightness header should use paper',
        );

        final title = tester.widget<Text>(find.text('Fanny').first);
        expect(title.style?.color, colors.ink);

        final searchIcon = tester.widget<Icon>(
          find.descendant(
            of: find.byTooltip('Search flows'),
            matching: find.byIcon(Icons.search),
          ),
        );
        expect(searchIcon.color, colors.ink);
      }
    },
  );
}

Future<void> _pumpFlowRunnerPage(
  WidgetTester tester, {
  required Size size,
  bool withHost = false,
  Brightness brightness = Brightness.light,
}) async {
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

  if (withHost) {
    UiFlowConfig.leaveRunnerShell = (_) async {};
    addTearDown(() => UiFlowConfig.leaveRunnerShell = null);
  }

  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);

  await tester.pumpWidget(
    MediaQuery(
      data: MediaQueryData(size: size, platformBrightness: brightness),
      child: MaterialApp(
        theme: FannyPalette.chromeFor(brightness),
        home: const FlowRunnerPage(),
      ),
    ),
  );
  for (var i = 0; i < 20; i++) {
    await tester.pump(const Duration(milliseconds: 50));
    if (find.text(_checkout.name).evaluate().isNotEmpty) break;
  }
}
