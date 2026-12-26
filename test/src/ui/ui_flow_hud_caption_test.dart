import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

const _flow = FlowDefinition(
  id: 'caption_demo',
  name: 'Caption demo',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(
      id: 'drag',
      name: 'Drag Job 12 to Done',
      action: 'test.hold',
      params: {},
    ),
    FlowStep(
      id: 'tap',
      name: 'Tap confirm',
      action: 'test.hold',
      params: {},
    ),
  ],
);

void main() {
  late Completer<Map<String, dynamic>> hold;

  setUp(() {
    hold = Completer<Map<String, dynamic>>();
    FlowHandlerRegistry.instance.clear();
    FlowHandlerRegistry.instance.register(
      'test.hold',
      (_) => hold.future,
    );
    UiFlowConfig.pace.value = UiFlowPace.follow;
    UiFlowConfig.showGhostFinger.value = true;
  });

  tearDown(() {
    if (!hold.isCompleted) {
      hold.complete(const <String, dynamic>{});
    }
    FlowHandlerRegistry.instance.clear();
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiFlowConfig.resetGhostFinger();
  });

  Future<FlowRunnerCubit> mountRunningHud(
    WidgetTester tester, {
    Size screen = const Size(390, 844),
  }) async {
    final cubit = FlowRunnerCubit();
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (_) => UiFlowHud(
                  cubit: cubit,
                  flow: _flow,
                  onStop: () {},
                  onClose: () {},
                  onOpenFannyFlow: () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();

    // Compact screens start collapsed; keep Follow so the caption shows.
    unawaited(cubit.runFlow(_flow));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    return cubit;
  }

  testWidgets(
    'collapsed Follow HUD shows liveCaption inside the Material chip',
    (tester) async {
      final cubit = await mountRunningHud(tester);
      addTearDown(cubit.close);

      expect(find.byKey(UiFlowHud.liveCaptionKey), findsOneWidget);
      expect(
        find.text('Step 1/2 · Drag Job 12 to Done'),
        findsOneWidget,
      );

      final captionText = tester.widget<Text>(
        find.descendant(
          of: find.byKey(UiFlowHud.liveCaptionKey),
          matching: find.byType(Text),
        ),
      );
      expect(captionText.style?.decoration, TextDecoration.none);
      expect(
        captionText.style?.fontFeatures,
        contains(const FontFeature.tabularFigures()),
      );

      // Caption sits under the transparent Material ancestor (no yellow
      // underline from a bare OverlayEntry Text).
      expect(
        find.ancestor(
          of: find.byKey(UiFlowHud.liveCaptionKey),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Material &&
                widget.type == MaterialType.transparency,
          ),
        ),
        findsOneWidget,
      );

      hold.complete(const <String, dynamic>{});
      await tester.pump();
    },
  );

  testWidgets('expanded HUD hides the compact live caption', (tester) async {
    final cubit = await mountRunningHud(tester);
    addTearDown(cubit.close);

    expect(find.byKey(UiFlowHud.liveCaptionKey), findsOneWidget);

    // Collapsed chip shows expand_less; tap the chevron to open the panel.
    expect(find.byIcon(Icons.expand_less), findsOneWidget);
    await tester.tap(find.byIcon(Icons.expand_less));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    expect(find.byKey(UiFlowHud.liveCaptionKey), findsNothing);
    expect(find.byIcon(Icons.expand_more), findsOneWidget);
    // Full step list is visible while expanded.
    expect(find.text('Drag Job 12 to Done'), findsWidgets);

    hold.complete(const <String, dynamic>{});
    await tester.pump();
  });

  testWidgets('Fast pace hides the HUD live caption', (tester) async {
    final cubit = await mountRunningHud(tester);
    addTearDown(cubit.close);

    expect(find.byKey(UiFlowHud.liveCaptionKey), findsOneWidget);

    UiFlowConfig.pace.value = UiFlowPace.fast;
    await tester.pump();

    expect(find.byKey(UiFlowHud.liveCaptionKey), findsNothing);

    hold.complete(const <String, dynamic>{});
    await tester.pump();
  });

  testWidgets('ghost finger off hides the HUD live caption', (tester) async {
    final cubit = await mountRunningHud(tester);
    addTearDown(cubit.close);

    expect(find.byKey(UiFlowHud.liveCaptionKey), findsOneWidget);

    UiFlowConfig.showGhostFinger.value = false;
    await tester.pump();

    expect(find.byKey(UiFlowHud.liveCaptionKey), findsNothing);

    hold.complete(const <String, dynamic>{});
    await tester.pump();
  });
}
