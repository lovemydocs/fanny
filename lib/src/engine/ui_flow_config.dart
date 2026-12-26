import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:fanny/src/models/flow_definition.dart';

/// How fast the live UI driver paces highlights / settle / screenshots.
enum UiFlowPace {
  /// Watchable: highlight lead-in, full settle, filmstrip PNGs.
  follow,

  /// Skip artificial delays; still wait for real UI / network.
  fast,
}

/// Runtime knobs for in-app UI flows (Fanny flow).
class UiFlowConfig {
  UiFlowConfig._();

  /// MetaData token on the live HUD so hit-tests can ignore it.
  static final Object hudHitTestToken = Object();

  /// Live pace (HUD toggles this). Defaults to [UiFlowPace.fast].
  static final ValueNotifier<UiFlowPace> pace = ValueNotifier(UiFlowPace.fast);

  /// Pace restored by [resetPace] after a HUD session.
  ///
  /// Set via [configure]; hosts that want Follow by default (e.g. the demo)
  /// pass `pace: UiFlowPace.follow` once at startup.
  static UiFlowPace _defaultPace = UiFlowPace.fast;

  static bool get isFast => pace.value == UiFlowPace.fast;

  /// Ring appears and the action runs while it is still visible.
  static Duration get highlightLeadIn =>
      isFast ? Duration.zero : const Duration(milliseconds: 160);

  /// Fade after the action. Does not block the next step.
  static Duration get highlightFadeOut => isFast
      ? const Duration(milliseconds: 80)
      : const Duration(milliseconds: 140);

  /// Default wait for a key/text/type to appear.
  static Duration waitTimeout = const Duration(seconds: 15);

  /// Cap for the post-action settle (loaders / route change).
  static Duration get settleTimeout =>
      isFast ? const Duration(milliseconds: 600) : const Duration(seconds: 2);

  /// Stable frames required before settle returns.
  static int get settleStableFrames => isFast ? 1 : 2;

  /// Delay between settle polls.
  static Duration get settlePollInterval => isFast
      ? const Duration(milliseconds: 16)
      : const Duration(milliseconds: 40);

  /// Scroll animation when bringing a match on screen.
  static Duration get ensureVisibleDuration =>
      isFast ? Duration.zero : const Duration(milliseconds: 200);

  /// When false (Fast), skip success / before PNGs.
  static bool get captureSuccessScreenshots => !isFast;

  /// Capture the screenshot that goes with a failed step.
  ///
  /// True everywhere a person is looking: the failure PNG is what the HUD
  /// shows and what a Cucumber report attaches, and it is the evidence the
  /// whole report is for.
  ///
  /// Set it false where there is no one to look and no frame to capture — a
  /// `flutter test` gate, above all. A widget test drives a fake clock, and
  /// the capture is real async that never completes under one, so a failing
  /// step would hang instead of reporting itself: the run would die of the
  /// harness timeout and say nothing about the step that broke. Everything
  /// else in the failure context (the finder that missed, the candidates it
  /// saw, the screen outline) is collected synchronously and still arrives.
  static bool captureFailureScreenshots = true;

  /// How long any one step's handler may take before the step is failed.
  ///
  /// Null by default: no step has a ceiling unless somebody asks for one.
  /// A flow sets `timeoutSeconds` on the step that talks to something slow,
  /// and a host sets this once for every step in the app. A CI gate is the
  /// obvious place for it — a wedged step there costs a whole run — but
  /// `fanny_gate --install` does not set it for you.
  ///
  /// Measured on the real clock and polled, never with `Future.timeout`: a
  /// widget test drives a fake clock, where a timer-based budget would fire
  /// after a few hundred pumps and fail every long step for no reason.
  ///
  /// Dart cannot cancel a future. The step stops waiting and is reported
  /// failed, naming the budget it passed; the handler's work may still land
  /// afterwards. That is strictly better than a run nobody can read.
  static Duration? stepTimeout;

  /// When true, tap once more if the UI signature did not change.
  static bool retryTapIfNoChange = true;

  /// Opacity of the live HUD surface (0–1). Hosts set this via [configure].
  static double hudOpacity = 0.62;

  /// Ghost finger + live step captions during [UiFlowPace.follow].
  ///
  /// Defaults to true. Fast pace always skips the overlay regardless of
  /// this flag, so CI / gate runs stay overhead-free. The live HUD can
  /// flip this mid-run; [configure] sets the value restored by
  /// [resetGhostFinger].
  static final ValueNotifier<bool> showGhostFinger = ValueNotifier(true);

  static bool _defaultShowGhostFinger = true;

  /// True when Follow pace should paint the ghost finger and captions.
  static bool get ghostFingerActive => !isFast && showGhostFinger.value;

  /// Leaves Fanny flow (and Developer when needed) before the HUD appears.
  /// Portal should use Routemaster; the app can use [Navigator.pop].
  static Future<void> Function(BuildContext context)? leaveRunnerShell;

  /// Navigate to Home and clear transient UI (panels) between batch UI flows.
  /// Must not depend on Fanny still being on the stack.
  static Future<void> Function()? resetToHome;

  /// Opens Fanny flow again after the HUD is dismissed.
  static void Function(BuildContext context)? reopenFannyFlow;

  /// Hands a finished run to the host as a file (Cucumber Messages NDJSON).
  ///
  /// Fanny builds the bytes and never touches the filesystem: the host
  /// writes, shares or uploads them. When null, the HUD's export button
  /// and the Run All export are hidden.
  static Future<void> Function(String fileName, Uint8List bytes)? exportRunFile;

  static void configure({
    UiFlowPace? pace,
    Duration? waitTimeout,
    bool? retryTapIfNoChange,
    double? hudOpacity,
    bool? showGhostFinger,
    Future<void> Function(BuildContext context)? leaveRunnerShell,
    Future<void> Function()? resetToHome,
    void Function(BuildContext context)? reopenFannyFlow,
    Future<void> Function(String fileName, Uint8List bytes)? exportRunFile,
  }) {
    if (pace != null) {
      _defaultPace = pace;
      UiFlowConfig.pace.value = pace;
    }
    if (waitTimeout != null) {
      UiFlowConfig.waitTimeout = waitTimeout;
    }
    if (retryTapIfNoChange != null) {
      UiFlowConfig.retryTapIfNoChange = retryTapIfNoChange;
    }
    if (hudOpacity != null) {
      UiFlowConfig.hudOpacity = hudOpacity.clamp(0.0, 1.0);
    }
    if (showGhostFinger != null) {
      _defaultShowGhostFinger = showGhostFinger;
      UiFlowConfig.showGhostFinger.value = showGhostFinger;
    }
    if (leaveRunnerShell != null) {
      UiFlowConfig.leaveRunnerShell = leaveRunnerShell;
    }
    if (resetToHome != null) {
      UiFlowConfig.resetToHome = resetToHome;
    }
    if (reopenFannyFlow != null) {
      UiFlowConfig.reopenFannyFlow = reopenFannyFlow;
    }
    if (exportRunFile != null) {
      UiFlowConfig.exportRunFile = exportRunFile;
    }
  }

  /// Restores the pace last passed to [configure] (or Fast by default).
  static void resetPace() {
    pace.value = _defaultPace;
  }

  /// Restores [showGhostFinger] last passed to [configure] (or true).
  static void resetGhostFinger() {
    showGhostFinger.value = _defaultShowGhostFinger;
  }
}

extension FlowDefinitionUiX on FlowDefinition {
  /// True for live UI flows (`layer: ui`), with a steps fallback for safety.
  bool get isUiFlow =>
      layer == FlowLayer.ui ||
      steps.any((step) => step.action.startsWith('ui.'));
}
