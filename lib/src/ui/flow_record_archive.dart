import 'package:flutter/foundation.dart';

/// Keeps the last finished recording, so it outlives the chip that made it.
///
/// A recording used to exist only on the clipboard: tap **Stop**, and whatever
/// the copy did or did not do was the whole story. That is fine for a person
/// who pastes it straight into a file, and no use at all to a tool that wants
/// to read the steps and tighten them — which is the point of recording in the
/// first place, since a recorded flow has neither keys nor assertions.
///
/// Only the latest is kept, like [FlowRunArchive]. Call [clear] to drop it.
abstract final class FlowRecordArchive {
  /// Bumped on every change, for widgets that show whether one is waiting.
  static final ValueNotifier<int> generation = ValueNotifier<int>(0);

  static String? _catalog;
  static int _steps = 0;
  static DateTime? _recordedAt;

  /// The catalog JSON of the last recording, or null when none was kept.
  static String? get latest => _catalog;

  /// Steps in that recording.
  static int get steps => _steps;

  /// When it was archived.
  static DateTime? get recordedAt => _recordedAt;

  static bool get isEmpty => _catalog == null;

  /// Keeps [catalog]. Called when a recording stops, before anything that can
  /// fail — a clipboard write, for one — so a failure there does not take the
  /// recording with it.
  static void record(String catalog, {required int steps}) {
    _catalog = catalog;
    _steps = steps;
    _recordedAt = DateTime.now();
    generation.value++;
  }

  static void clear() {
    if (isEmpty) return;
    _catalog = null;
    _steps = 0;
    _recordedAt = null;
    generation.value++;
  }
}
