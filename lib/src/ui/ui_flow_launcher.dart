import 'dart:async';

import 'package:flutter/cupertino.dart';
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
  static OverlayState? _overlay;
  static bool _isActive = false;
  static bool _returnedToFanny = false;
  static bool _batchStopRequested = false;

  /// Drives HUD content without remove+reinsert of the OverlayEntry.
  static final ValueNotifier<_HudSession?> _hudSession =
      ValueNotifier<_HudSession?>(null);

  /// Snapshotted host inherited data for overlay isolation.
  static MediaQueryData? _hudMedia;
  static ThemeData? _hudTheme;
  static TextDirection? _hudTextDirection;

  /// Survives HUD rebuilds across batch flows and highlight re-inserts.
  static Offset? hudOrigin;

  static bool get isActive => _isActive;

  /// Removes HUD / highlight from the overlay without ending the flow.
  ///
  /// Call before a host [MaterialApp] locale rebuild so overlay elements
  /// are not left as stale InheritedWidget dependents. HUD removal follows
  /// the same idle / post-frame rule as [_removeHighlight] so it never
  /// runs inside [InheritedElement.notifyClients].
  static void suspendOverlays() {
    if (!_isActive) return;
    _removeHighlight();
    final entry = _hudEntry;
    _hudEntry = null;
    // Re-snapshot host style on restore (locale / media may have changed).
    _hudMedia = null;
    _hudTheme = null;
    _hudTextDirection = null;
    if (entry == null) return;

    void remove() {
      if (entry.mounted) entry.remove();
    }

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle) {
      remove();
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) => remove());
  }

  /// Re-inserts the HUD after [suspendOverlays], keeping cubit and drag origin.
  static void restoreOverlays() {
    if (!_isActive || _returnedToFanny) return;
    final overlay = _overlay;
    final session = _hudSession.value;
    if (overlay == null || !overlay.mounted || session == null) return;
    if (_hudEntry != null) return;
    _insertHud(
      overlay,
      session.cubit,
      session.flow,
      batchIndex: session.batchIndex,
      batchTotal: session.batchTotal,
      batchPassed: session.batchPassed,
      batchIssues: session.batchIssues,
      onRerun: session.onRerun,
    );
  }

  static Future<void> launch({
    required BuildContext context,
    required FlowDefinition flow,
    int startIndex = 0,
    List<StepResult> priorSteps = const [],
  }) async {
    if (_isActive) {
      throw StateError('A UI flow is already running');
    }

    // Nearest app Overlay (not the DevicePreview / outer root): stays under
    // the same Localizations that change locale, so leftover lookups cannot
    // orphan the HUD as a non-descendant.
    final overlay = Overlay.of(context);
    _overlay = overlay;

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

    final overlay = Overlay.of(context);
    _overlay = overlay;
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
    if (hostContext.mounted) {
      _returnToFannyWithBatch(hostContext, batchStates, elapsed: watch.elapsed);
    } else if (overlay.mounted) {
      _returnToFannyWithBatch(
        overlay.context,
        batchStates,
        elapsed: watch.elapsed,
      );
    }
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
    // Snapshot host inherited data once per HUD mount. Overlay builders that
    // call MediaQuery/Theme/TickerMode.of(overlay) register as dependents of
    // MaterialApp; when a route rebuilds (e.g. LanguagesCubit) those
    // dependents can go stale and assert under InheritedElement.notifyClients.
    if (_hudEntry == null) {
      final hostStyle = _snapshotHost(overlay.context);
      _hudMedia = hostStyle.media;
      _hudTheme = hostStyle.theme;
      _hudTextDirection = hostStyle.textDirection;
    }

    _hudSession.value = _HudSession(
      cubit: cubit,
      flow: flow,
      batchIndex: batchIndex,
      batchTotal: batchTotal,
      batchPassed: batchPassed,
      batchIssues: batchIssues,
      onRerun: onRerun,
    );

    if (_hudEntry != null) {
      // Content updates via _hudSession — keep the same OverlayEntry.
      return;
    }

    _hudEntry = OverlayEntry(
      builder: (overlayContext) {
        return ListenableBuilder(
          listenable: _hudSession,
          builder: (context, _) {
            final session = _hudSession.value;
            final media = _hudMedia;
            final theme = _hudTheme;
            final textDirection = _hudTextDirection;
            if (session == null ||
                media == null ||
                theme == null ||
                textDirection == null) {
              return const SizedBox.shrink();
            }
            return _isolateFromHost(
              media: media,
              theme: theme,
              textDirection: textDirection,
              child: UiFlowHud(
                cubit: session.cubit,
                flow: session.flow,
                initialOrigin: hudOrigin,
                onOriginChanged: (origin) => hudOrigin = origin,
                batchIndex: session.batchIndex,
                batchTotal: session.batchTotal,
                batchPassed: session.batchPassed,
                batchIssues: session.batchIssues,
                onStop: () {
                  _batchStopRequested = true;
                  session.cubit.stop();
                },
                onClose: dispose,
                onOpenFannyFlow: () => _returnToFanny(overlayContext),
                onRerun: session.onRerun,
              ),
            );
          },
        );
      },
    );
    overlay.insert(_hudEntry!);
  }

  /// Reads host style without registering the overlay as a dependent.
  ///
  /// `Theme.of` / `MediaQuery.of` / `Directionality.of` would subscribe the
  /// overlay element to MaterialApp. A later notify (locale, focus) then
  /// asserts when that element is no longer a descendant.
  static ({MediaQueryData media, ThemeData theme, TextDirection textDirection})
  _snapshotHost(BuildContext host) {
    final media =
        host.getInheritedWidgetOfExactType<MediaQuery>()?.data ??
        MediaQueryData.fromView(
          WidgetsBinding.instance.platformDispatcher.views.first,
        );
    // Theme.of would subscribe the overlay to MaterialApp's private
    // inherited theme. The HUD paints with its own palette.
    final theme = ThemeData.light();
    final textDirection =
        host.getInheritedWidgetOfExactType<Directionality>()?.textDirection ??
        TextDirection.ltr;
    return (media: media, theme: theme, textDirection: textDirection);
  }

  /// Closed inherited shell so HUD widgets never register on the host app.
  ///
  /// [Theme.build] looks *up* for [InheritedCupertinoTheme] and
  /// [DefaultSelectionStyle], then [CupertinoThemeData.resolveFrom] may
  /// touch [MediaQuery]. Those providers sit **above** [Theme].
  ///
  /// No [Localizations] here. Its [Semantics] is a render object, and a
  /// [Positioned] under it cannot reach the overlay [Stack] (ParentData
  /// error, HUD stuck at the top). Strings are localized inside the
  /// [Positioned], in [UiFlowHud].
  ///
  /// No [TickerMode]: its State calls [TickerMode.of] and would subscribe to
  /// the host. No [ExcludeFocus]: Focus walks the navigator FocusScope.
  static Widget _isolateFromHost({
    required MediaQueryData media,
    required ThemeData theme,
    required TextDirection textDirection,
    required Widget child,
  }) {
    final primary = theme.colorScheme.primary;
    return MediaQuery(
      data: media,
      child: DefaultSelectionStyle(
        selectionColor: primary.withValues(alpha: 0.40),
        cursorColor: primary,
        child: CupertinoTheme(
          // Explicit brightness + plain Color: resolveFrom must not climb
          // past this shell into the host Cupertino / Material scopes.
          data: CupertinoThemeData(
            brightness: Brightness.light,
            primaryColor: primary,
          ),
          child: Directionality(
            textDirection: textDirection,
            child: Theme(data: theme, child: child),
          ),
        ),
      ),
    );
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
    final hostStyle = _snapshotHost(overlay.context);
    final media = hostStyle.media;
    final theme = hostStyle.theme;
    final textDirection = hostStyle.textDirection;
    await _runOnFrame(() {
      _removeHighlight();
      _highlightDismissing = dismissing;
      _highlightEntry = OverlayEntry(
        // IgnorePointer: ring is visual-only so the HUD keeps receiving taps.
        // Isolate from host MediaQuery/Theme/TickerMode — see _insertHud.
        builder: (_) => _isolateFromHost(
          media: media,
          theme: theme,
          textDirection: textDirection,
          child: IgnorePointer(
            child: UiFlowHighlightOverlay(
              rectGetter: rectGetter,
              leadIn: leadIn,
              fadeOut: UiFlowConfig.highlightFadeOut,
              dismissing: dismissing,
            ),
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
    final entry = _highlightEntry;
    final dismissing = _highlightDismissing;
    _highlightEntry = null;
    _highlightDismissing = null;
    if (entry == null && dismissing == null) return;

    // Never remove an OverlayEntry inside notifyClients / build. A Focus or
    // Localizations notify in the same turn asserts on a half-detached child.
    void remove() {
      if (entry != null && entry.mounted) entry.remove();
      dismissing?.dispose();
    }

    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle) {
      remove();
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) => remove());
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
    _hudSession.value = null;
    _hudEntry?.remove();
    _hudEntry = null;
    _hudMedia = null;
    _hudTheme = null;
    _hudTextDirection = null;
    _overlay = null;
    _cubit?.close();
    _cubit = null;
    _isActive = false;
    _batchStopRequested = false;
  }
}

class _HudSession {
  const _HudSession({
    required this.cubit,
    required this.flow,
    required this.batchIssues,
    this.batchIndex,
    this.batchTotal,
    this.batchPassed,
    this.onRerun,
  });

  final FlowRunnerCubit cubit;
  final FlowDefinition flow;
  final int? batchIndex;
  final int? batchTotal;
  final int? batchPassed;
  final List<UiBatchIssue> batchIssues;
  final Future<void> Function()? onRerun;
}
