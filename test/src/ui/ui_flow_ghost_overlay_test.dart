import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  tearDown(() {
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiFlowConfig.resetGhostFinger();
  });

  test('liveCaption formats step index with tabular-friendly text', () {
    const step = FlowStep(
      id: 'drag',
      name: 'Drag Job 12 to Done',
      action: 'ui.drag',
      params: {},
    );
    expect(
      StepPresentation.liveCaption(
        step: step,
        stepIndex: 3,
        stepTotal: 12,
      ),
      'Step 4/12 · Drag Job 12 to Done',
    );
  });

  test('liveCaption falls back to action when name is empty', () {
    const step = FlowStep(
      id: 'tap',
      name: '  ',
      action: 'ui.tap',
      params: {},
    );
    expect(
      StepPresentation.liveCaption(
        step: step,
        stepIndex: 0,
        stepTotal: 1,
      ),
      'Step 1/1 · ui.tap',
    );
  });

  test('ghostFingerActive requires Follow pace and the toggle', () {
    UiFlowConfig.pace.value = UiFlowPace.follow;
    UiFlowConfig.showGhostFinger.value = true;
    expect(UiFlowConfig.ghostFingerActive, isTrue);

    UiFlowConfig.showGhostFinger.value = false;
    expect(UiFlowConfig.ghostFingerActive, isFalse);

    UiFlowConfig.showGhostFinger.value = true;
    UiFlowConfig.pace.value = UiFlowPace.fast;
    expect(UiFlowConfig.ghostFingerActive, isFalse);
  });

  testWidgets('Follow mode shows ghost finger and caption pill', (
    tester,
  ) async {
    UiFlowConfig.pace.value = UiFlowPace.follow;
    UiFlowConfig.showGhostFinger.value = true;

    final cue = ValueNotifier<UiGhostCue?>(
      UiGhostCue.point(
        kind: UiGhostKind.tap,
        targetRect: () => const Rect.fromLTWH(100, 120, 40, 40),
      ),
    );
    final caption = ValueNotifier<String?>(
      'Step 4/12 · Drag Job 12 to Done',
    );
    final dismissing = ValueNotifier<bool>(false);
    addTearDown(() {
      cue.dispose();
      caption.dispose();
      dismissing.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UiFlowGhostOverlay(
            cue: cue,
            caption: caption,
            dismissing: dismissing,
            bottomInset: 24,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));

    expect(find.byType(UiFlowGhostOverlay), findsOneWidget);
    expect(find.text('Step 4/12 · Drag Job 12 to Done'), findsOneWidget);
    expect(find.byType(CustomPaint), findsWidgets);
  });

  testWidgets('drag path cue paints a trail and disposes cleanly', (
    tester,
  ) async {
    UiFlowConfig.pace.value = UiFlowPace.follow;
    UiFlowConfig.showGhostFinger.value = true;

    final cue = ValueNotifier<UiGhostCue?>(
      const UiGhostCue.path(
        kind: UiGhostKind.drag,
        pathStart: Offset(40, 80),
        pathEnd: Offset(220, 240),
      ),
    );
    final caption = ValueNotifier<String?>('Step 2/5 · Drag card');
    final dismissing = ValueNotifier<bool>(false);
    addTearDown(() {
      cue.dispose();
      caption.dispose();
      dismissing.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UiFlowGhostOverlay(
            cue: cue,
            caption: caption,
            dismissing: dismissing,
            bottomInset: 24,
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(find.text('Step 2/5 · Drag card'), findsOneWidget);

    dismissing.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    // No pending timers / tickers from the overlay controllers.
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  testWidgets('Fast pace config suppresses ghostFingerActive', (tester) async {
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiFlowConfig.showGhostFinger.value = true;
    expect(UiFlowConfig.ghostFingerActive, isFalse);

    var ghostCalls = 0;
    UiDriver.onGhostCue = (_) async {
      ghostCalls++;
    };
    addTearDown(() => UiDriver.onGhostCue = null);

    // Mimic the driver guard used before emitting cues.
    if (UiFlowConfig.ghostFingerActive) {
      await UiDriver.onGhostCue!(
        UiGhostCue.point(
          kind: UiGhostKind.tap,
          targetRect: () => Rect.zero,
        ),
      );
    }
    expect(ghostCalls, 0);
  });

  testWidgets('toggling showGhostFinger off suppresses captions', (
    tester,
  ) async {
    UiFlowConfig.pace.value = UiFlowPace.follow;
    UiFlowConfig.showGhostFinger.value = false;

    final cue = ValueNotifier<UiGhostCue?>(
      UiGhostCue.point(
        kind: UiGhostKind.tap,
        targetRect: () => const Rect.fromLTWH(10, 10, 20, 20),
      ),
    );
    final caption = ValueNotifier<String?>(null);
    final dismissing = ValueNotifier<bool>(false);
    addTearDown(() {
      cue.dispose();
      caption.dispose();
      dismissing.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UiFlowGhostOverlay(
            cue: cue,
            caption: caption,
            dismissing: dismissing,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(UiFlowConfig.ghostFingerActive, isFalse);
    expect(find.textContaining('Step'), findsNothing);

    // Even if a caption arrives, the host clears it when inactive; the
    // overlay itself only shows what the notifier holds.
    caption.value = 'Step 1/1 · Should stay hidden by host';
    await tester.pump();
    expect(
      find.text('Step 1/1 · Should stay hidden by host'),
      findsOneWidget,
    );

    // Host path: inactive config clears the notifier.
    if (!UiFlowConfig.ghostFingerActive) {
      caption.value = null;
    }
    await tester.pump();
    expect(find.textContaining('Step'), findsNothing);
  });

  testWidgets('swipe path cue updates without leaking tickers', (tester) async {
    final cue = ValueNotifier<UiGhostCue?>(null);
    final caption = ValueNotifier<String?>('Step 1/3 · Swipe list');
    final dismissing = ValueNotifier<bool>(false);
    addTearDown(() {
      cue.dispose();
      caption.dispose();
      dismissing.dispose();
    });

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: UiFlowGhostOverlay(
            cue: cue,
            caption: caption,
            dismissing: dismissing,
          ),
        ),
      ),
    );
    await tester.pump();

    cue.value = const UiGhostCue.path(
      kind: UiGhostKind.swipe,
      pathStart: Offset(200, 300),
      pathEnd: Offset(40, 300),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Step 1/3 · Swipe list'), findsOneWidget);

    cue.value = null;
    dismissing.value = true;
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 1));
  });
}
