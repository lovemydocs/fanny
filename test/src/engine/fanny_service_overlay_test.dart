import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

/// The two halves of starting a flow from outside the app, which only meet in
/// a live tree: Fanny walks for an Overlay with no host context to start from,
/// and the launcher has to accept what that walk found.
///
/// 1.3.0 shipped them mismatched. `ext.fanny.run` answered `started: true` and
/// the launch threw "No Overlay widget found" one microtask later, because
/// `Overlay.of` looks at ancestors and the context it was handed *was* the
/// Overlay.
void main() {
  testWidgets('the context Fanny finds resolves to an Overlay', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );

    final context = FannyService.overlayContext();
    expect(context, isNotNull, reason: 'a MaterialApp has a Navigator');

    expect(
      Overlay.maybeOf(context!),
      isNull,
      reason: 'the ancestor lookup cannot see the Overlay it is standing on',
    );
    expect(UiFlowLauncher.overlayFor(context), isNotNull);
    expect(UiFlowLauncher.overlayFor(context).mounted, isTrue);
  });

  testWidgets('a context below an Overlay still resolves to the nearest one', (
    tester,
  ) async {
    late BuildContext inner;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) {
              inner = context;
              return const Text('Home');
            },
          ),
        ),
      ),
    );

    expect(UiFlowLauncher.overlayFor(inner), same(Overlay.of(inner)));
  });

  testWidgets('with no Overlay at all, run says so instead of starting', (
    tester,
  ) async {
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Text('No navigator here'),
      ),
    );

    FlowCatalog.replace(const [
      FlowDefinition(
        id: 'smoke',
        name: 'Smoke',
        layer: FlowLayer.ui,
        steps: [],
      ),
    ]);
    addTearDown(() => FlowCatalog.replace(const []));

    final body = await FannyService.handle('run', const {'flowId': 'smoke'});

    expect(body['ok'], isFalse);
    expect(body['started'], isNull);
    expect('${body['error']}', contains('No Overlay'));
  });
}
