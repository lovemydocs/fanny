import 'package:flutter/widgets.dart';

import '../data/job.dart';

/// Whole-app state for the example, kept in plain [ValueNotifier]s so the
/// demo stays dependency free. A real app would use bloc, riverpod, …
abstract final class AppState {
  /// When false, the root shows the login screen.
  static final signedIn = ValueNotifier<bool>(false);

  /// The demo opens in dark mode; `darkModeSwitch` and `app.setTheme` flip it.
  static final darkMode = ValueNotifier<bool>(true);

  /// Shell tab index. `app.goTo` and the nav destinations both write it.
  static final tab = ValueNotifier<int>(0);

  /// Open-lane jobs. `app.loadCatalog` replaces this after a fetch.
  static final catalog = ValueNotifier<List<Job>>(List<Job>.of(defaultJobs));

  /// Jobs dragged into the Done lane. The dashboard counts them.
  static final done = ValueNotifier<List<Job>>(const <Job>[]);

  /// Job ids starred from the dashboard (double tap) or the detail screen.
  static final starred = ValueNotifier<Set<String>>(const <String>{});

  static final inbox = ValueNotifier<List<InboxMessage>>(
    List<InboxMessage>.of(defaultInbox),
  );

  /// Bumped by `app.resetBoard` so open screens clear their local state.
  static final resetTick = ValueNotifier<int>(0);

  /// Last visit booked on the Schedule screen (shown in `visitLabel`).
  static final bookedVisit = ValueNotifier<String?>(null);

  // --- Automation lab -----------------------------------------------------

  /// Forces a RenderFlex overflow so `ui.auditScreen` has something to find.
  static final labBrokenLayout = ValueNotifier<bool>(false);

  /// `app.flakySync` fails twice before it succeeds.
  static final labFlakySync = ValueNotifier<bool>(false);

  /// Job detail and sync throw while this is on.
  static final labOffline = ValueNotifier<bool>(false);

  /// Feeds `FannyAssets.extraCatalog` so host flows show the Host badge.
  static final labHostCatalog = ValueNotifier<bool>(true);

  static int get openCount => catalog.value.length;

  static int get doneCount => done.value.length;

  static int get overdueCount =>
      catalog.value.where((job) => job.isOverdue).length;

  static void toggleStar(String id) {
    final next = Set<String>.of(starred.value);
    if (!next.remove(id)) next.add(id);
    starred.value = next;
  }

  static void markDone(Job job) {
    catalog.value = catalog.value.where((j) => j.id != job.id).toList();
    done.value = [...done.value.where((j) => j.id != job.id), job];
  }

  static void archiveMessage(String id) {
    inbox.value = inbox.value.where((m) => m.id != id).toList();
  }

  static void reset() {
    signedIn.value = false;
    tab.value = 0;
    catalog.value = List<Job>.of(defaultJobs);
    done.value = const <Job>[];
    starred.value = const <String>{};
    inbox.value = List<InboxMessage>.of(defaultInbox);
    bookedVisit.value = null;
    resetTick.value++;
  }
}
