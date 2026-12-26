import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny_example/app/app.dart';
import 'package:fanny_example/app/app_state.dart';
import 'package:fanny_example/features/demo/demo_start.dart';
import 'package:fanny_example/main.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    wireFanny();
    // Catalog I/O is real; load it outside the fake clock.
    await FlowCatalogLoader.load();
  });

  setUp(() {
    DemoStartSession.reset();
    AppState.reset();
    AppState.darkMode.value = true;
    UiFlowConfig.pace.value = UiFlowPace.follow;
    UiFlowConfig.showGhostFinger.value = true;
    UiFlowConfig.captureFailureScreenshots = false;
    if (UiFlowLauncher.isActive) {
      UiFlowLauncher.dispose();
    }
  });

  tearDown(() {
    if (UiFlowLauncher.isActive) {
      UiFlowLauncher.dispose();
    }
    DemoStartSession.consume();
  });

  Future<void> pumpApp(WidgetTester tester, {Size size = const Size(390, 844)}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const FannyExampleApp());
    await tester.pumpAndSettle();
  }

  testWidgets('starter card shows Watch Fanny work and dismiss on first open', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byKey(DemoStartBanner.cardKey), findsOneWidget);
    expect(find.byKey(DemoStartBanner.watchKey), findsOneWidget);
    expect(find.byKey(DemoStartBanner.dismissKey), findsOneWidget);
    expect(find.text('Watch Fanny work'), findsWidgets);
    expect(find.text('Not now'), findsOneWidget);

    // Login controls stay reachable beside the floating card.
    expect(find.byKey(const ValueKey('emailField')), findsOneWidget);
    expect(find.byKey(const ValueKey('signInButton')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('openAutomationsButton')),
      findsOneWidget,
    );
  });

  testWidgets('dismiss hides the card for the rest of the session', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(DemoStartBanner.dismissKey));
    await tester.pumpAndSettle();

    expect(find.byKey(DemoStartBanner.cardKey), findsNothing);
    expect(DemoStartSession.isAvailable, isFalse);

    // A rebuild must not bring it back.
    await tester.pumpWidget(const FannyExampleApp());
    await tester.pumpAndSettle();
    expect(find.byKey(DemoStartBanner.cardKey), findsNothing);
  });

  testWidgets(
    'Watch Fanny work dismisses the card and launches Finish job in Follow',
    (tester) async {
      // Swap finish_job for a no-op UI flow so the launcher hand-off is
      // real (HUD + Follow) without driving the full board under Follow's
      // filmstrip, which never completes on a fake clock.
      final catalog = List<FlowDefinition>.of(FlowCatalog.all);
      expect(FlowCatalog.byId('finish_job'), isNotNull);
      FlowCatalog.replace([
        for (final flow in catalog)
          if (flow.id == 'finish_job')
            const FlowDefinition(
              id: 'finish_job',
              name: 'Finish job',
              layer: FlowLayer.ui,
              steps: [],
            )
          else
            flow,
      ]);
      addTearDown(() => FlowCatalog.replace(catalog));

      await pumpApp(tester);

      await tester.tap(find.byKey(DemoStartBanner.watchKey));
      // One frame: consume() + launch sets isActive synchronously before its
      // first await. Do not advance durations yet or the no-op finishes and
      // clears the launcher before we can assert.
      await tester.pump();

      expect(DemoStartSession.isAvailable, isFalse);
      expect(find.byKey(DemoStartBanner.cardKey), findsNothing);
      expect(UiFlowConfig.pace.value, UiFlowPace.follow);
      expect(UiFlowConfig.showGhostFinger.value, isTrue);
      expect(
        UiFlowLauncher.isActive,
        isTrue,
        reason: 'Finish job should start via UiFlowLauncher without '
            'opening Automations or signing in manually',
      );

      // Finish under Fast so Follow filmstrip / idle waits do not linger.
      UiFlowConfig.pace.value = UiFlowPace.fast;
      var sawFinishJobHud = false;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.text('Finish job').evaluate().isNotEmpty) {
          sawFinishJobHud = true;
        }
        if (!UiFlowLauncher.isActive) break;
      }
      expect(
        sawFinishJobHud || FlowRunArchive.forFlow('finish_job') != null,
        isTrue,
        reason: 'the live HUD run is Finish job',
      );

      if (UiFlowLauncher.isActive) {
        UiFlowLauncher.dispose();
      }
      await tester.pump(const Duration(milliseconds: 300));
    },
  );

  testWidgets('Not now keeps login usable without launching a flow', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();

    expect(UiFlowLauncher.isActive, isFalse);
    expect(find.byKey(const ValueKey('emailField')), findsOneWidget);
    expect(find.byKey(const ValueKey('signInButton')), findsOneWidget);
  });
}
