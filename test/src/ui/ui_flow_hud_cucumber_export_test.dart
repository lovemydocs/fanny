import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

const _flow = FlowDefinition(
  id: 'checkout_ui',
  name: 'Checkout',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(id: 'pay', name: 'Tap Checkout', action: 'test.noop', params: {}),
  ],
);

void main() {
  setUp(() {
    FlowHandlerRegistry.instance.clear();
    FlowHandlerRegistry.instance.register(
      'test.noop',
      (_) async => {'value': 'done'},
    );
    UiFlowConfig.exportRunFile = null;
  });

  tearDown(() {
    FlowHandlerRegistry.instance.clear();
    UiFlowConfig.exportRunFile = null;
  });

  Future<FlowRunnerCubit> mountFinishedHud(
    WidgetTester tester, {
    VoidCallback? onOpenFannyFlow,
  }) async {
    final cubit = FlowRunnerCubit();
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
                  onOpenFannyFlow: onOpenFannyFlow ?? () {},
                ),
              ),
            ],
          ),
        ),
      ),
    );
    await cubit.runFlow(_flow);
    await tester.pumpAndSettle();
    return cubit;
  }

  testWidgets('finished HUD keeps results navigation, not report exports', (
    tester,
  ) async {
    final cubit = await mountFinishedHud(tester);
    addTearDown(cubit.close);

    expect(find.byTooltip('View results'), findsOneWidget);
    expect(find.byTooltip('Copy run report'), findsNothing);
    expect(find.byTooltip('Copy JUnit'), findsNothing);
    expect(find.byTooltip('Export Cucumber'), findsNothing);
  });

  testWidgets('results navigation opens the run in Fanny Flow', (
    tester,
  ) async {
    var opened = false;
    UiFlowConfig.exportRunFile = (fileName, bytes) async {
      fail('The HUD should not export reports directly.');
    };

    final cubit = await mountFinishedHud(
      tester,
      onOpenFannyFlow: () => opened = true,
    );
    addTearDown(cubit.close);

    await tester.tap(find.byTooltip('View results'));
    expect(opened, isTrue);
    expect(find.byTooltip('Export Cucumber'), findsNothing);
  });
}
