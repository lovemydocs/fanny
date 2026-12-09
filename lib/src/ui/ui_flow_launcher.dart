import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:fanny/src/cubit/flow_runner_cubit.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/flow_runner_page.dart';
import 'package:fanny/src/ui/ui_batch_issue.dart';
import 'package:fanny/src/ui/ui_flow_handoff.dart';
import 'package:fanny/src/ui/ui_flow_hud.dart';

/// Leaves Fanny flow, shows a HUD over the live app, and runs a UI flow.
class UiFlowLauncher {
  UiFlowLauncher._();

  static OverlayEntry? _hudEntry;
  static OverlayEntry? _highlightEntry;
  static ValueNotifier<bool>? _highlightDismissing;
  static int _highlightGeneration = 0;
  static FlowRunnerCubit? _cubit;
  static bool _isActive = false;
  static bool _returnedToFanny = false;
  static bool _batchStopRequested = false;

  /// Survives HUD rebuilds across batch flows and highlight re-inserts.
  static Offset? hudOrigin;

  static bool get isActive => _isActive;

  static Future<void> launch({
    required BuildContext context,
    required FlowDefinition flow,
    int startIndex = 0,
    List<StepResult> priorSteps = const [],
  }) async {
    if (_isActive) {
      throw StateError('A UI flow is already running');
    }

    final overlay = Overlay.of(context, rootOverlay: true);

    _isActive = true;
    _returnedToFanny = false;
    final cubit = FlowRunnerCubit();
    _cubit = cubit;
    final watch = Stopwatch();

    UiDriver.isStopRequested = () => cubit.isStopRequested;
    UiDriver.onHighlight = (rectGetter) async {
      await _showHighlight(overlay, rectGetter);
    };
    UiDriver.onHighlightDone = _dismissHighlight;

    Future<void> runOnce({
      int fromIndex = 0,
      List<StepResult> prior = const [],
    }) async {
      watch
        ..reset()
        ..start();
      if (fromIndex <= 0 && prior.isEmpty) {
        await cubit.runFlow(flow);
      } else {
        await cubit.runFlowFrom(flow, startIndex: fromIndex, priorSteps: prior);
      }
      final overlayContext = overlay.context;
      if (cubit.state is FlowRunnerStateFlowCompleted &&
          overlayContext.mounted) {
        watch.stop();
        _returnToFanny(overlayContext, elapsed: watch.elapsed);
      }
    }

    void showHud() {
      _insertHud(
        overlay,
        cubit,
        flow,
        onRerun: () async {
          if (_returnedToFanny || !_isActive) return;
          await _resetToHome();
          await _waitForNavigatorIdle();
          if (_returnedToFanny || !_isActive) return;
          showHud();
          await runOnce();
        },
      );
    }

    try {
      await _leaveShell(context);
      await _waitForNavigatorIdle();
      await _resetToHome();
      showHud();
      await runOnce(fromIndex: startIndex, prior: priorSteps);
    } catch (error) {
      dispose();
      rethrow;
    } finally {
      _removeHighlight();
      // Keep driver hooks while the HUD stays up (failure / stop / rerun).
      // dispose() clears them when the user closes or returns to Fanny.
    }
  }

  /// Runs several UI flows from Home, resetting the app between each one.
  ///
  /// Leaves Fanny once, goes Home before every flow, and reopens Fanny with
  /// the batch results when finished (or when Stop all is pressed).
  static Future<void> launchBatch({
    required BuildContext context,
    required List<FlowDefinition> flows,
  }) async {
    if (_isActive) {
      throw StateError('A UI flow is already running');
    }
    if (flows.isEmpty) return;

    final overlay = Overlay.of(context, rootOverlay: true);
    final hostContext = context;

    _isActive = true;
    _returnedToFanny = false;
    _batchStopRequested = false;
    final cubit = FlowRunnerCubit();
    _cubit = cubit;

    UiDriver.isStopRequested = () =>
        cubit.isStopRequested || _batchStopRequested;
    UiDriver.onHighlight = (rectGetter) async {
      await _showHighlight(overlay, rectGetter);
    };
    UiDriver.onHighlightDone = _dismissHighlight;

    final batchStates = <String, FlowRunnerState>{};
    final batchIssues = <UiBatchIssue>[];
    var passed = 0;
    final watch = Stopwatch()..start();

    try {
      await _leaveShell(hostContext);
      await _waitForNavigatorIdle();

      for (var i = 0; i < flows.length; i++) {
        if (_batchStopRequested || cubit.isStopRequested) break;

        await _resetToHome();
        await _waitForNavigatorIdle();

        final flow = flows[i];
        _insertHud(
          overlay,
          cubit,
          flow,
          batchIndex: i,
          batchTotal: flows.length,
          batchPassed: passed,
          batchIssues: List.unmodifiable(batchIssues),
        );

        await cubit.runFlow(flow);
        batchStates[flow.id] = cubit.state;
        final issues = UiBatchIssue.fromRun(flow, cubit.state);
        batchIssues.addAll(issues);
        if (issues.isEmpty && cubit.state is FlowRunnerStateFlowCompleted) {
          passed++;
        }
        // Refresh so the chip keeps this flow's failures before the next run.
        if (issues.isNotEmpty) {
          _insertHud(
            overlay,
            cubit,
            flow,
            batchIndex: i,
            batchTotal: flows.length,
            batchPassed: passed,
            batchIssues: List.unmodifiable(batchIssues),
          );
        }

        if (_batchStopRequested) break;
      }
    } catch (error) {
      dispose();
      rethrow;
    } finally {
      watch.stop();
      UiDriver.onHighlight = null;
      UiDriver.onHighlightDone = null;
      UiDriver.isStopRequested = null;
      UiDriver.waitProgress.value = null;
      _removeHighlight();
    }

    // leaveRunnerShell pops Fanny, so the page context is gone. The root
    // overlay is still mounted and can reopen the catalog plus the summary.
    final returnContext = hostContext.mounted ? hostContext : overlay.context;
    _returnToFannyWithBatch(returnContext, batchStates, elapsed: watch.elapsed);
  }

  static void _insertHud(
    OverlayState overlay,
    FlowRunnerCubit cubit,
    FlowDefinition flow, {
    int? batchIndex,
    int? batchTotal,
    int? batchPassed,
    List<UiBatchIssue> batchIssues = const [],
    Future<void> Function()? onRerun,
  }) {
    _hudEntry?.remove();
    _hudEntry = OverlayEntry(
      builder: (overlayContext) => UiFlowHud(
        cubit: cubit,
        flow: flow,
        initialOrigin: hudOrigin,
        onOriginChanged: (origin) => hudOrigin = origin,
        batchIndex: batchIndex,
        batchTotal: batchTotal,
        batchPassed: batchPassed,
        batchIssues: batchIssues,
        onStop: () {
          _batchStopRequested = true;
          cubit.stop();
        },
        onClose: dispose,
        onOpenFannyFlow: () => _returnToFanny(overlayContext),
        onRerun: onRerun,
      ),
    );
    overlay.insert(_hudEntry!);
  }

  static Future<void> _leaveShell(BuildContext context) async {
    final leave = UiFlowConfig.leaveRunnerShell;
    if (leave != null) {
      await leave(context);
      return;
    }

    final navigator = Navigator.of(context);
    navigator.pop();
    await _waitForNavigatorIdle();
  }

  static Future<void> _resetToHome() async {
    final reset = UiFlowConfig.resetToHome;
    if (reset != null) {
      await reset();
      return;
    }
    // Apps that only set leaveRunnerShell already land on Home once.
  }

  /// Lets route/Hero updates finish before the next navigation or overlay work.
  static Future<void> _waitForNavigatorIdle() async {
    await SchedulerBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 50));
    if (UiFlowConfig.isFast) return;
    await SchedulerBinding.instance.endOfFrame;
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await SchedulerBinding.instance.endOfFrame;
  }

  static Future<void> _showHighlight(
    OverlayState overlay,
    Rect? Function() rectGetter,
  ) async {
    final leadIn = UiFlowConfig.highlightLeadIn;
    // Fast pace: skip the blocking ring entirely.
    if (leadIn <= Duration.zero) return;

    final dismissing = ValueNotifier<bool>(false);
    await _runOnFrame(() {
      _removeHighlight();
      _highlightDismissing = dismissing;
      _highlightEntry = OverlayEntry(
        // IgnorePointer keeps the ring visual without stealing taps from the
        // HUD. Avoid remove+reinsert of the HUD entry — that orphans
        // InheritedWidget dependents and asserts under MaterialApp rebuilds
        // (locale / LanguagesCubit) while a flow is running.
        builder: (_) => IgnorePointer(
          child: UiFlowHighlightOverlay(
            rectGetter: rectGetter,
            leadIn: leadIn,
            fadeOut: UiFlowConfig.highlightFadeOut,
            dismissing: dismissing,
          ),
        ),
      );
      overlay.insert(_highlightEntry!);
    });
    await Future<void>.delayed(leadIn);
  }

  /// Starts fade-out after the action; does not block the next step.
  static void _dismissHighlight() {
    final dismissing = _highlightDismissing;
    if (dismissing == null || dismissing.value) return;
    dismissing.value = true;
    final generation = ++_highlightGeneration;
    Future<void>.delayed(UiFlowConfig.highlightFadeOut, () {
      if (generation != _highlightGeneration) return;
      if (!identical(_highlightDismissing, dismissing)) return;
      _removeHighlight();
    });
  }

  /// Overlay insert/remove from a timer dirties LayoutBuilder while idle.
  static Future<void> _runOnFrame(VoidCallback action) async {
    final binding = SchedulerBinding.instance;
    final done = Completer<void>();
    binding.scheduleFrameCallback((_) {
      action();
      if (!done.isCompleted) done.complete();
    });
    binding.scheduleFrame();
    await done.future;
    await binding.endOfFrame;
  }

  static void _removeHighlight() {
    _highlightGeneration++;
    _highlightEntry?.remove();
    _highlightEntry = null;
    _highlightDismissing?.dispose();
    _highlightDismissing = null;
  }

  static void _returnToFanny(BuildContext context, {Duration? elapsed}) {
    if (_returnedToFanny) return;
    _returnedToFanny = true;

    final state = _cubit?.state;
    final flow = state == null ? null : flowFromRunnerState(state);
    if (elapsed != null && flow != null && state != null) {
      UiFlowHandoff.openWithBatch({flow.id: state}, elapsed: elapsed);
    } else if (state != null && state is! FlowRunnerStateIdle) {
      UiFlowHandoff.openWithRun(state);
    } else {
      UiFlowHandoff.openFresh();
    }

    _reopenFanny(context);
    dispose();
  }

  static void _returnToFannyWithBatch(
    BuildContext context,
    Map<String, FlowRunnerState> states, {
    Duration? elapsed,
  }) {
    if (_returnedToFanny) return;
    _returnedToFanny = true;

    if (states.isEmpty) {
      UiFlowHandoff.openFresh();
    } else {
      UiFlowHandoff.openWithBatch(states, elapsed: elapsed);
    }

    _reopenFanny(context);
    dispose();
  }

  static void _reopenFanny(BuildContext context) {
    final live = context.mounted ? context : null;
    if (live == null) return;
    final reopen = UiFlowConfig.reopenFannyFlow;
    if (reopen != null) {
      reopen(live);
      return;
    }
    Navigator.of(
      live,
    ).push(MaterialPageRoute<void>(builder: (_) => const FlowRunnerPage()));
  }

  static void dispose() {
    UiDriver.onHighlight = null;
    UiDriver.onHighlightDone = null;
    UiDriver.isStopRequested = null;
    UiDriver.waitProgress.value = null;
    UiDriver.resume();
    UiFlowConfig.resetPace();
    _removeHighlight();
    _hudEntry?.remove();
    _hudEntry = null;
    _cubit?.close();
    _cubit = null;
    _isActive = false;
    _batchStopRequested = false;
  }
}
