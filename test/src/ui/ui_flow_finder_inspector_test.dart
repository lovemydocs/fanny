import 'dart:async';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

const _flow = FlowDefinition(
  id: 'inspect_demo',
  name: 'Inspect demo',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(
      id: 'hold',
      name: 'Hold',
      action: 'test.hold',
      params: {},
    ),
  ],
);

void main() {
  late Completer<Map<String, dynamic>> hold;
  final clipboard = <String>[];

  setUp(() {
    hold = Completer<Map<String, dynamic>>();
    clipboard.clear();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        final args = call.arguments as Map<dynamic, dynamic>;
        clipboard.add(args['text'] as String);
      }
      return null;
    });
    FlowHandlerRegistry.instance.clear();
    FlowHandlerRegistry.instance.register(
      'test.hold',
      (_) => hold.future,
    );
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiDriver.widgetTypes.clear();
    UiTextResolver.lookup = null;
    UiTextResolver.keyForText = null;
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    if (!hold.isCompleted) {
      hold.complete(const <String, dynamic>{});
    }
    FlowHandlerRegistry.instance.clear();
    UiFlowConfig.pace.value = UiFlowPace.fast;
    UiDriver.widgetTypes.clear();
  });

  Future<FlowRunnerCubit> mountHud(
    WidgetTester tester, {
    required VoidCallback onTargetTap,
    Size screen = const Size(390, 844),
  }) async {
    final cubit = FlowRunnerCubit();
    tester.view.physicalSize = screen;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Stack(
            children: [
              Center(
                child: ElevatedButton(
                  key: const ValueKey('targetBtn'),
                  onPressed: onTargetTap,
                  child: const Text('Target'),
                ),
              ),
              Overlay(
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
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    unawaited(cubit.runFlow(_flow));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));
    return cubit;
  }

  testWidgets(
    'Inspect mode toggles, absorbs taps, shows candidates, copies, exits',
    (tester) async {
      var targetTaps = 0;
      final cubit = await mountHud(
        tester,
        onTargetTap: () => targetTaps += 1,
      );
      addTearDown(cubit.close);

      expect(find.byKey(UiFlowHud.inspectToggleKey), findsOneWidget);
      expect(
        find.byKey(UiFlowFinderInspectorOverlay.panelKey),
        findsNothing,
      );

      await tester.tap(find.byKey(UiFlowHud.inspectToggleKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      expect(
        find.byKey(UiFlowFinderInspectorOverlay.panelKey),
        findsOneWidget,
      );
      expect(find.text('Tap a widget to inspect'), findsOneWidget);

      // Opaque inspect overlay absorbs the pointer; tapAt hits it, not the
      // button, and geometric hit-testing still resolves the target.
      final targetCenter = tester.getCenter(
        find.byKey(const ValueKey('targetBtn')),
      );
      await tester.tapAt(targetCenter);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      expect(targetTaps, 0);
      expect(
        find.byKey(UiFlowFinderInspectorOverlay.highlightKey),
        findsOneWidget,
      );
      expect(find.text('Finder candidates'), findsOneWidget);
      expect(find.text('Unique'), findsWidgets);
      expect(find.text('key'), findsWidgets);

      expect(find.text('tap'), findsOneWidget);
      await tester.tap(find.text('tap'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      expect(clipboard, isNotEmpty);
      expect(clipboard.last, contains('"action": "ui.tap"'));
      expect(clipboard.last, contains('"key": "targetBtn"'));
      expect(find.text('Copied'), findsOneWidget);

      await tester.tap(find.byKey(UiFlowFinderInspectorOverlay.exitKey));
      await tester.pump();
      // Flush the "Copied" chip timer before the tree is disposed.
      await tester.pump(const Duration(milliseconds: 1300));

      expect(
        find.byKey(UiFlowFinderInspectorOverlay.panelKey),
        findsNothing,
      );
      expect(find.byKey(UiFlowHud.inspectToggleKey), findsOneWidget);

      hold.complete(const <String, dynamic>{});
      await tester.pump();
    },
  );

  testWidgets('Inspect toggle fits on a narrow 360px header', (tester) async {
    var targetTaps = 0;
    final cubit = await mountHud(
      tester,
      onTargetTap: () => targetTaps += 1,
      screen: const Size(360, 640),
    );
    addTearDown(cubit.close);

    expect(find.byKey(UiFlowHud.inspectToggleKey), findsOneWidget);
    await tester.tap(find.byKey(UiFlowHud.inspectToggleKey));
    await tester.pump();

    expect(
      find.byKey(UiFlowFinderInspectorOverlay.panelKey),
      findsOneWidget,
    );
    expect(targetTaps, 0);

    hold.complete(const <String, dynamic>{});
    await tester.pump();
  });
}
