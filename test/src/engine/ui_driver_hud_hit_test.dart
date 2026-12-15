import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

void main() {
  testWidgets('HUD overlay does not cover the control underneath', (
    tester,
  ) async {
    await tester.pumpWidget(_coverHarness(hud: true));
    await tester.pump();

    final visible = UiDriver.debugIsHitVisible(<String, dynamic>{
      'key': 'buttonReleaseBooking',
    });

    expect(visible, isTrue);
  });

  testWidgets('a non-HUD overlay still covers the control', (tester) async {
    await tester.pumpWidget(_coverHarness(hud: false));
    await tester.pump();

    final visible = UiDriver.debugIsHitVisible(<String, dynamic>{
      'key': 'buttonReleaseBooking',
    });

    expect(visible, isFalse);
  });

  testWidgets('a hit on an ancestor is not a cover', (tester) async {
    await tester.pumpWidget(_transparentAreaHarness());
    await tester.pump();

    // Centre point sits under the HUD; the inset point lands on the card
    // behind the keyed box, which is an ancestor, not something on top.
    final visible = UiDriver.debugIsHitVisible(<String, dynamic>{
      'key': 'emptyState',
    });

    expect(visible, isTrue);
  });
}

/// A large keyed box whose content is centered, with Fanny's HUD over the
/// lower half: the exact shape that used to report `covered`.
Widget _transparentAreaHarness() {
  return MaterialApp(
    home: Scaffold(
      body: Stack(
        children: [
          const Positioned.fill(
            child: Material(
              color: Colors.white,
              child: KeyedSubtree(
                key: Key('emptyState'),
                child: Center(child: Text('Inbox zero')),
              ),
            ),
          ),
          Positioned(
            left: 0,
            right: 0,
            top: 280,
            bottom: 0,
            child: MetaData(
              metaData: UiFlowConfig.hudHitTestToken,
              behavior: HitTestBehavior.opaque,
              child: const SizedBox.expand(),
            ),
          ),
        ],
      ),
    ),
  );
}

Widget _coverHarness({required bool hud}) {
  return MaterialApp(
    home: Scaffold(
      body: Overlay(
        initialEntries: [
          OverlayEntry(
            builder: (context) => const Positioned(
              right: 24,
              bottom: 24,
              child: SizedBox(
                key: Key('buttonReleaseBooking'),
                width: 180,
                height: 48,
                child: ColoredBox(color: Colors.red, child: Text('Liberar')),
              ),
            ),
          ),
          OverlayEntry(
            builder: (context) => Positioned(
              right: 0,
              bottom: 0,
              child: hud
                  ? MetaData(
                      metaData: UiFlowConfig.hudHitTestToken,
                      behavior: HitTestBehavior.deferToChild,
                      child: const SafeArea(child: _OpaqueCover()),
                    )
                  : const _OpaqueCover(),
            ),
          ),
        ],
      ),
    ),
  );
}

class _OpaqueCover extends StatelessWidget {
  const _OpaqueCover();

  @override
  Widget build(BuildContext context) {
    return const Listener(
      behavior: HitTestBehavior.opaque,
      child: SizedBox(
        width: 420,
        height: 360,
        child: Center(child: Icon(Icons.check_circle)),
      ),
    );
  }
}
