import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/src/cubit/flow_runner_cubit.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/ui/ui_flow_hud.dart';

void main() {
  testWidgets('HUD keeps the dragged origin when remounted', (tester) async {
    Offset? savedOrigin;
    final cubit = FlowRunnerCubit();
    const flow = FlowDefinition(
      id: 'demo',
      name: 'Demo flow',
      layer: FlowLayer.ui,
      steps: [],
    );

    Future<void> mountHud({Offset? initial}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Overlay(
              initialEntries: [
                OverlayEntry(
                  builder: (_) => UiFlowHud(
                    cubit: cubit,
                    flow: flow,
                    initialOrigin: initial,
                    onOriginChanged: (origin) => savedOrigin = origin,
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
      await tester.pump(const Duration(milliseconds: 16));
    }

    Finder chipMaterial() => find.descendant(
      of: find.byType(UiFlowHud),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Material && widget.type == MaterialType.transparency,
      ),
    );

    await mountHud();

    final handle = find.byTooltip('Drag');
    expect(handle, findsOneWidget);

    // UiFlowHud roots a full-screen Stack; measure the chip Material.
    final before = tester.getTopLeft(chipMaterial());
    await tester.drag(handle, const Offset(-120, -180));
    await tester.pump();

    expect(savedOrigin, isNotNull);
    expect(savedOrigin!.dx, lessThan(before.dx));
    expect(savedOrigin!.dy, lessThan(before.dy));

    final afterDrag = savedOrigin!;
    await mountHud(initial: afterDrag);
    await tester.pump();

    final remounted = tester.getTopLeft(chipMaterial());
    expect(remounted.dx, closeTo(afterDrag.dx, 1));
    expect(remounted.dy, closeTo(afterDrag.dy, 1));

    cubit.dispose();
  });

  testWidgets('HUD clamps to the overlay box, not MediaQuery.size', (
    tester,
  ) async {
    Offset? savedOrigin;
    final cubit = FlowRunnerCubit();
    const flow = FlowDefinition(
      id: 'demo',
      name: 'Demo flow',
      layer: FlowLayer.ui,
      steps: [],
    );
    const stage = Size(420, 320);

    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(size: Size(2000, 2000)),
          child: Center(
            child: SizedBox(
              key: const ValueKey('hudStage'),
              width: stage.width,
              height: stage.height,
              child: Overlay(
                initialEntries: [
                  OverlayEntry(
                    builder: (_) => UiFlowHud(
                      cubit: cubit,
                      flow: flow,
                      onOriginChanged: (origin) => savedOrigin = origin,
                      onStop: () {},
                      onClose: () {},
                      onOpenFannyFlow: () {},
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    final handle = find.byTooltip('Drag');
    expect(handle, findsOneWidget);

    final overlayTopLeft = tester.getTopLeft(
      find.byKey(const ValueKey('hudStage')),
    );
    final chip = find.descendant(
      of: find.byType(UiFlowHud),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Material && widget.type == MaterialType.transparency,
      ),
    );
    final chipTopLeft = tester.getTopLeft(chip);
    final chipSize = tester.getSize(chip);

    expect(chipTopLeft.dx, greaterThanOrEqualTo(overlayTopLeft.dx - 1));
    expect(chipTopLeft.dy, greaterThanOrEqualTo(overlayTopLeft.dy - 1));
    expect(
      chipTopLeft.dx + chipSize.width,
      lessThanOrEqualTo(overlayTopLeft.dx + stage.width + 1),
    );
    expect(
      chipTopLeft.dy + chipSize.height,
      lessThanOrEqualTo(overlayTopLeft.dy + stage.height + 1),
    );

    await tester.drag(handle, const Offset(2000, 2000));
    await tester.pump();

    expect(savedOrigin, isNotNull);
    expect(savedOrigin!.dx + chipSize.width, lessThanOrEqualTo(stage.width));
    expect(savedOrigin!.dx, greaterThanOrEqualTo(0));
    // Bottom of the chip stays on the stage (origin.dy may be negative
    // when an expanded panel is taller than the space above the bar).
    final bottom = stage.height - savedOrigin!.dy - chipSize.height;
    expect(bottom, greaterThanOrEqualTo(0));
    expect(bottom, lessThanOrEqualTo(stage.height));

    cubit.dispose();
  });

  testWidgets('expanded HUD can drag the control bar up to the top', (
    tester,
  ) async {
    final cubit = FlowRunnerCubit();
    final flow = FlowDefinition(
      id: 'demo',
      name: 'Demo flow',
      layer: FlowLayer.ui,
      steps: [
        for (var i = 0; i < 16; i++)
          FlowStep(
            id: 's$i',
            name: 'Step $i',
            action: 'ui.wait',
            params: const {'ms': 1},
          ),
      ],
    );
    // Non-compact so the HUD starts expanded.
    const stage = Size(800, 700);

    await tester.pumpWidget(
      MaterialApp(
        home: SizedBox(
          key: const ValueKey('hudStage'),
          width: stage.width,
          height: stage.height,
          child: Overlay(
            initialEntries: [
              OverlayEntry(
                builder: (_) => UiFlowHud(
                  cubit: cubit,
                  flow: flow,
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
    await tester.pump(const Duration(milliseconds: 16));

    final handle = find.byTooltip('Drag');
    expect(handle, findsOneWidget);

    final chip = find.descendant(
      of: find.byType(UiFlowHud),
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Material && widget.type == MaterialType.transparency,
      ),
    );

    final before = tester.getRect(chip);
    expect(before.height, greaterThan(120), reason: 'panel starts expanded');

    await tester.drag(handle, const Offset(0, -2000));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 16));

    final after = tester.getRect(chip);
    final stageTop = tester
        .getTopLeft(find.byKey(const ValueKey('hudStage')))
        .dy;
    // Control bar (chip bottom) can sit just under the stage top; the
    // steps panel shrinks instead of blocking the drag.
    expect(after.bottom - stageTop, lessThan(140));
    expect(after.top, greaterThanOrEqualTo(stageTop - 1));

    cubit.dispose();
  });
}
