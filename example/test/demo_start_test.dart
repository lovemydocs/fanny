import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny_example/app/app.dart';
import 'package:fanny_example/app/app_state.dart';
import 'package:fanny_example/features/demo/demo_launch_feedback.dart';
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
    DemoLaunchFeedback.reset();
    AppState.reset();
    AppState.darkMode.value = true;
    // Avoid loadHostCatalog's 400ms simulated delay scheduling a FakeTimer
    // when FlowRunnerPage reopens at the end of a batch under test.
    AppState.labHostCatalog.value = false;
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
    DemoLaunchFeedback.reset();
    AppState.labHostCatalog.value = true;
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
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
    expect(find.byKey(DemoStartBanner.breakKey), findsOneWidget);
    expect(find.byKey(DemoStartBanner.dismissKey), findsOneWidget);
    expect(find.text('Watch Fanny work'), findsWidgets);
    expect(find.text('Break the app'), findsOneWidget);
    expect(find.text('Not now'), findsNothing);
    expect(
      find.textContaining('Runs the demo flows live on this app'),
      findsOneWidget,
    );

    // Login controls stay reachable beside the floating card; Open Fanny
    // is gone — the Watch Fanny work card is the sole Fanny entry point.
    expect(find.byKey(const ValueKey('emailField')), findsOneWidget);
    expect(find.byKey(const ValueKey('signInButton')), findsOneWidget);
    expect(
      find.byKey(const ValueKey('openAutomationsButton')),
      findsNothing,
    );
    expect(find.text('Open Fanny'), findsNothing);
    expect(find.text('Abrir Fanny'), findsNothing);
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
    'Watch Fanny work dismisses the card and launches Run all in Follow',
    (tester) async {
      // Swap every Run all flow for a no-op UI flow so the launcher hand-off
      // is real (HUD + Follow + batch) without driving the full suite under
      // Follow's filmstrip, which never completes on a fake clock.
      final catalog = List<FlowDefinition>.of(FlowCatalog.all);
      final runAllIds = [
        for (final flow in catalog)
          if (!flow.hidden && !flow.excludeFromRunAll) flow.id,
      ];
      expect(runAllIds, isNotEmpty);
      expect(runAllIds.length, greaterThan(1));

      FlowCatalog.replace([
        for (final flow in catalog)
          if (!flow.hidden && !flow.excludeFromRunAll)
            FlowDefinition(
              id: flow.id,
              name: flow.name,
              layer: FlowLayer.ui,
              domain: flow.domain,
              steps: const [],
            )
          else
            flow,
      ]);
      addTearDown(() => FlowCatalog.replace(catalog));

      expect(demoRunAllFlows().map((f) => f.id), runAllIds);

      await pumpApp(tester);

      await tester.tap(find.byKey(DemoStartBanner.watchKey));
      // One frame: consume() + launchBatch sets isActive synchronously
      // before its first await. Do not advance durations yet or the no-op
      // batch finishes and clears the launcher before we can assert.
      await tester.pump();

      expect(DemoStartSession.isAvailable, isFalse);
      expect(find.byKey(DemoStartBanner.cardKey), findsNothing);
      expect(UiFlowConfig.pace.value, UiFlowPace.follow);
      expect(UiFlowConfig.showGhostFinger.value, isTrue);
      expect(
        UiFlowLauncher.isActive,
        isTrue,
        reason: 'Run all should start via UiFlowLauncher.launchBatch '
            'without opening Automations or signing in manually',
      );

      // Finish under Fast so Follow filmstrip / idle waits do not linger.
      UiFlowConfig.pace.value = UiFlowPace.fast;
      var sawBatchBadge = false;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.textContaining('/${runAllIds.length}').evaluate().isNotEmpty) {
          sawBatchBadge = true;
        }
        if (!UiFlowLauncher.isActive) break;
      }
      expect(
        sawBatchBadge ||
            runAllIds.any((id) => FlowRunArchive.forFlow(id) != null),
        isTrue,
        reason: 'the live HUD run is the Run all batch',
      );

      if (UiFlowLauncher.isActive) {
        UiFlowLauncher.dispose();
      }
      await tester.pump(const Duration(milliseconds: 500));
    },
  );

  testWidgets('dismiss keeps login usable without launching a flow', (
    tester,
  ) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(DemoStartBanner.dismissKey));
    await tester.pumpAndSettle();

    expect(UiFlowLauncher.isActive, isFalse);
    expect(find.byKey(const ValueKey('emailField')), findsOneWidget);
    expect(find.byKey(const ValueKey('signInButton')), findsOneWidget);
    expect(find.text('Open Fanny'), findsNothing);
    expect(
      find.byKey(const ValueKey('openAutomationsButton')),
      findsNothing,
    );
  });

  testWidgets('Starting demo banner appears while feedback is active', (
    tester,
  ) async {
    await pumpApp(tester);

    expect(find.byKey(DemoLaunchBusyBanner.bannerKey), findsNothing);

    DemoLaunchFeedback.show();
    await tester.pump();

    expect(find.byKey(DemoLaunchBusyBanner.bannerKey), findsOneWidget);
    expect(find.text('Starting demo…'), findsOneWidget);

    DemoLaunchFeedback.hide();
    await tester.pump();
    expect(find.byKey(DemoLaunchBusyBanner.bannerKey), findsNothing);
  });

  testWidgets(
    'Watch Fanny work mounts the HUD without a blank freeze gap',
    (tester) async {
      final catalog = List<FlowDefinition>.of(FlowCatalog.all);
      final runAllIds = [
        for (final flow in catalog)
          if (!flow.hidden && !flow.excludeFromRunAll) flow.id,
      ];
      FlowCatalog.replace([
        for (final flow in catalog)
          if (!flow.hidden && !flow.excludeFromRunAll)
            FlowDefinition(
              id: flow.id,
              name: flow.name,
              layer: FlowLayer.ui,
              domain: flow.domain,
              steps: const [],
            )
          else
            flow,
      ]);
      addTearDown(() => FlowCatalog.replace(catalog));

      await pumpApp(tester);

      await tester.tap(find.byKey(DemoStartBanner.watchKey));
      // One frame: feedback + consume + launchBatch mount the HUD before the
      // Follow leave/reset awaits, so the UI is never left blank.
      await tester.pump();

      expect(UiFlowLauncher.isActive, isTrue);
      expect(find.byKey(DemoStartBanner.cardKey), findsNothing);

      UiFlowConfig.pace.value = UiFlowPace.fast;
      for (var i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (!UiFlowLauncher.isActive) break;
      }
      if (UiFlowLauncher.isActive) {
        UiFlowLauncher.dispose();
      }
      await tester.pump(const Duration(milliseconds: 500));
      expect(runAllIds, isNotEmpty);
    },
  );
}
