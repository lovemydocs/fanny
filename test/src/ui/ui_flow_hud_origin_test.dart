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

    final handle = find.byIcon(Icons.drag_indicator);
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
}
