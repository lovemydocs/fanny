import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny_example/app/app_shell.dart';
import 'package:fanny_example/app/app_state.dart';
import 'package:fanny_example/data/job.dart';

/// Guards the two things a flow needs from the shell: every tab lays out
/// without a framework error, and the keys a flow waits for are really
/// hit-visible on the active tab.
void main() {
  Future<void> pumpShell(WidgetTester tester, Size size) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const MaterialApp(home: AppShell()));
    await tester.pumpAndSettle();
  }

  setUp(() {
    AppState.inbox.value = List<InboxMessage>.of(defaultInbox);
    AppState.catalog.value = List<Job>.of(defaultJobs);
    AppState.done.value = const <Job>[];
    AppState.tab.value = 0;
  });

  for (final size in const [
    Size(1440, 900),
    Size(1200, 900),
    Size(600, 1000),
    Size(390, 844),
  ]) {
    testWidgets('every tab lays out at ${size.width}x${size.height}', (
      tester,
    ) async {
      await pumpShell(tester, size);
      for (var tab = 0; tab < 5; tab++) {
        AppState.tab.value = tab;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: 'tab $tab');
      }
    });
  }

  testWidgets('archiving every row leaves a visible inboxEmpty', (
    tester,
  ) async {
    await pumpShell(tester, const Size(600, 1000));
    await tester.tap(find.byKey(const ValueKey('navInbox')));
    await tester.pumpAndSettle();

    expect(
      UiDriver.debugIsHitVisible(<String, dynamic>{'label': 'inboxMessage'}),
      isTrue,
    );

    for (var i = 0; i < defaultInbox.length; i++) {
      final rows = find.byWidgetPredicate(
        (w) =>
            w.key is ValueKey<String> &&
            (w.key! as ValueKey<String>).value.startsWith('archiveRow_'),
      );
      await tester.tap(rows.first, warnIfMissed: false);
      await tester.pumpAndSettle();
    }

    expect(AppState.inbox.value, isEmpty);
    expect(AppState.tab.value, 3);
    expect(
      UiDriver.debugIsHitVisible(<String, dynamic>{'key': 'inboxEmpty'}),
      isTrue,
    );
  });
}
