import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny_example/app/app.dart';
import 'package:fanny_example/app/app_state.dart';
import 'package:fanny_example/features/demo/break_the_app.dart';
import 'package:fanny_example/features/demo/demo_launch_feedback.dart';
import 'package:fanny_example/features/demo/demo_start.dart';
import 'package:fanny_example/main.dart';

void main() {
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    wireFanny();
    await FlowCatalogLoader.load();
  });

  setUp(() {
    DemoStartSession.consume();
    DemoLaunchFeedback.reset();
    AppState.reset();
    resetLabFaultSwitches();
    AppState.darkMode.value = true;
    // Avoid loadHostCatalog's 400ms simulated delay scheduling a FakeTimer
    // when FlowRunnerPage reopens at the end of a flow under test.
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
    resetLabFaultSwitches();
    DemoLaunchFeedback.reset();
    AppState.labHostCatalog.value = true;
  });

  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
    bool signedIn = false,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    AppState.signedIn.value = signedIn;
    await tester.pumpWidget(const FannyExampleApp());
    await tester.pumpAndSettle();
  }

  void stubFlow(String id) {
    final catalog = List<FlowDefinition>.of(FlowCatalog.all);
    expect(FlowCatalog.byId(id), isNotNull);
    FlowCatalog.replace([
      for (final flow in catalog)
        if (flow.id == id)
          FlowDefinition(
            id: id,
            name: flow.name,
            layer: FlowLayer.ui,
            steps: const [],
          )
        else
          flow,
    ]);
    addTearDown(() => FlowCatalog.replace(catalog));
  }

  Future<void> openSheetFromHeader(WidgetTester tester) async {
    await tester.tap(find.byKey(BreakTheAppButton.buttonKey));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('breakTheAppSheet')), findsOneWidget);
  }

  testWidgets(
    'Break the app on Watch Fanny work card opens faults and dismisses card',
    (tester) async {
      DemoStartSession.reset();
      await pumpApp(tester);

      expect(find.byKey(DemoStartBanner.cardKey), findsOneWidget);
      expect(find.byKey(DemoStartBanner.breakKey), findsOneWidget);
      expect(find.byKey(DemoStartBanner.watchKey), findsOneWidget);
      expect(find.text('Break the app'), findsOneWidget);
      expect(find.text('Watch Fanny work'), findsWidgets);
      expect(find.byKey(BreakTheAppButton.buttonKey), findsNothing);
      expect(find.text('Open Fanny'), findsNothing);
      expect(
        find.byKey(const ValueKey('openAutomationsButton')),
        findsNothing,
      );

      await tester.tap(find.byKey(DemoStartBanner.breakKey));
      await tester.pumpAndSettle();

      expect(DemoStartSession.isAvailable, isFalse);
      expect(find.byKey(DemoStartBanner.cardKey), findsNothing);
      expect(find.byKey(const ValueKey('breakTheAppSheet')), findsOneWidget);
      expect(find.text('Broken layout'), findsOneWidget);
      expect(find.text('Flaky sync'), findsOneWidget);
      expect(find.text('Offline'), findsOneWidget);
      expect(
        find.byKey(const ValueKey('breakFaultBrokenLayout')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('breakFaultFlakySync')),
        findsOneWidget,
      );
      expect(
        find.byKey(const ValueKey('breakFaultOffline')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Break the app trigger renders in the signed-in shell header',
    (tester) async {
      await pumpApp(tester, signedIn: true, size: const Size(1200, 900));

      expect(find.byKey(BreakTheAppButton.buttonKey), findsOneWidget);
      expect(find.text('Break the app'), findsOneWidget);
      expect(find.byKey(const ValueKey('flowsButton')), findsOneWidget);

      await openSheetFromHeader(tester);
      expect(find.text('Broken layout'), findsOneWidget);
    },
  );

  testWidgets(
    'Broken layout arms the lab switch and launches audit_overflow',
    (tester) async {
      stubFlow('audit_overflow');
      await pumpApp(tester, signedIn: true, size: const Size(1200, 900));
      await openSheetFromHeader(tester);

      await tester.tap(
        find.byKey(const ValueKey('breakFaultBrokenLayout')),
      );
      await tester.pump();

      expect(AppState.labBrokenLayout.value, isTrue);
      expect(AppState.labFlakySync.value, isFalse);
      expect(AppState.labOffline.value, isFalse);
      expect(UiFlowConfig.pace.value, UiFlowPace.follow);
      expect(UiFlowConfig.showGhostFinger.value, isTrue);
      expect(UiFlowLauncher.isActive, isTrue);

      UiFlowConfig.pace.value = UiFlowPace.fast;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (!UiFlowLauncher.isActive) break;
      }
      if (UiFlowLauncher.isActive) {
        UiFlowLauncher.dispose();
      }
    },
  );

  testWidgets(
    'Flaky sync arms the lab switch and launches flaky_sync',
    (tester) async {
      stubFlow('flaky_sync');
      await pumpApp(tester, signedIn: true, size: const Size(1200, 900));
      await openSheetFromHeader(tester);

      await tester.tap(find.byKey(const ValueKey('breakFaultFlakySync')));
      await tester.pump();

      expect(AppState.labFlakySync.value, isTrue);
      expect(AppState.labBrokenLayout.value, isFalse);
      expect(AppState.labOffline.value, isFalse);
      expect(UiFlowConfig.pace.value, UiFlowPace.follow);
      expect(UiFlowLauncher.isActive, isTrue);

      UiFlowConfig.pace.value = UiFlowPace.fast;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (!UiFlowLauncher.isActive) break;
      }
      if (UiFlowLauncher.isActive) {
        UiFlowLauncher.dispose();
      }
    },
  );

  testWidgets(
    'Offline arms the lab switch and launches offline_recovery',
    (tester) async {
      stubFlow('offline_recovery');
      await pumpApp(tester, signedIn: true, size: const Size(1200, 900));
      await openSheetFromHeader(tester);

      await tester.tap(find.byKey(const ValueKey('breakFaultOffline')));
      await tester.pump();

      expect(AppState.labOffline.value, isTrue);
      expect(AppState.labBrokenLayout.value, isFalse);
      expect(AppState.labFlakySync.value, isFalse);
      expect(UiFlowConfig.pace.value, UiFlowPace.follow);
      expect(UiFlowLauncher.isActive, isTrue);

      UiFlowConfig.pace.value = UiFlowPace.fast;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (!UiFlowLauncher.isActive) break;
      }
      if (UiFlowLauncher.isActive) {
        UiFlowLauncher.dispose();
      }
    },
  );

  testWidgets('Reset lab switches turns active faults back off', (
    tester,
  ) async {
    AppState.labBrokenLayout.value = true;
    AppState.labFlakySync.value = true;
    AppState.labOffline.value = true;
    AppState.labHostCatalog.value = true;

    await pumpApp(tester, signedIn: true, size: const Size(1200, 900));
    await openSheetFromHeader(tester);

    expect(find.byKey(const ValueKey('breakLabReset')), findsOneWidget);
    expect(find.text('Reset lab switches'), findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('breakLabReset')));
    await tester.pumpAndSettle();

    expect(AppState.labBrokenLayout.value, isFalse);
    expect(AppState.labFlakySync.value, isFalse);
    expect(AppState.labOffline.value, isFalse);
    expect(
      AppState.labHostCatalog.value,
      isTrue,
      reason: 'host catalog is a preference, not a fault switch',
    );
    expect(find.byKey(const ValueKey('breakTheAppSheet')), findsNothing);
  });

  testWidgets(
    'Break the app option mounts the HUD without a blank freeze gap',
    (tester) async {
      stubFlow('audit_overflow');
      await pumpApp(tester, signedIn: true, size: const Size(1200, 900));
      await openSheetFromHeader(tester);

      await tester.tap(find.byKey(const ValueKey('breakFaultBrokenLayout')));
      // launch() now inserts the HUD before leave/reset waits.
      await tester.pump();

      expect(AppState.labBrokenLayout.value, isTrue);
      expect(UiFlowLauncher.isActive, isTrue);

      UiFlowConfig.pace.value = UiFlowPace.fast;
      for (var i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (!UiFlowLauncher.isActive) break;
      }
      if (UiFlowLauncher.isActive) {
        UiFlowLauncher.dispose();
      }
    },
  );
}
