import 'dart:async';

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:fanny/src/cubit/flow_runner_cubit.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/engine/flow_recorder.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/ui/flow_runner_page.dart';
import 'package:fanny/src/ui/human_prompt.dart';
import 'package:fanny/src/ui/ui_batch_issue.dart';
import 'package:fanny/src/ui/flow_record_archive.dart';
import 'package:fanny/src/ui/flow_run_archive.dart';
import 'package:fanny/src/ui/ui_flow_ghost_overlay.dart';
import 'package:fanny/src/ui/ui_flow_handoff.dart';
import 'package:fanny/src/ui/ui_flow_hud.dart';

/// Leaves Fanny flow, shows a HUD over the live app, and runs a UI flow.
class UiFlowLauncher {
  UiFlowLauncher._();

  static OverlayEntry? _hudEntry;
  static OverlayEntry? _highlightEntry;
  static OverlayEntry? _ghostEntry;
  static OverlayEntry? _recordEntry;
  static ValueNotifier<bool>? _highlightDismissing;
  static ValueNotifier<bool>? _ghostDismissing;
  static ValueNotifier<UiGhostCue?>? _ghostCue;
  static int _highlightGeneration = 0;
  static int _ghostGeneration = 0;
  static VoidCallback? _ghostConfigListener;
  static FlowRunnerCubit? _cubit;
  static OverlayState? _overlay;
  static FlowRecorder? _recorder;
  static Offset? _recordChipOrigin;
  static bool _isActive = false;
  static bool _isRecording = false;
  static bool _returnedToFanny = false;
  static bool _batchStopRequested = false;
  static bool _isBatchActive = false;
  static List<FlowDefinition> _batchFlows = const [];
  static final Map<String, FlowRunnerState> _batchStates = {};
  static Stopwatch? _batchWatch;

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

  /// The run the HUD is showing right now — under way, finished or failed.
  ///
  /// [FlowRunArchive] is written when the HUD is dismissed, and a *failed*
  /// run keeps the HUD up so the tester can read it and rerun. Without a live
  /// view, the run a caller outside the app most wants to collect is the one
  /// nothing can collect: `ext.fanny.report` would answer "nothing has run
  /// yet" for a flow that has just failed in front of it.
  static FlowRunnerState? get currentState => _cubit?.state;

  /// True while the in-app gesture recorder chip is up.
  static bool get isRecording => _isRecording;

  /// True while a Run All batch is under way.
  ///
  /// [isActive] is "the HUD is up", which a finished batch keeps true until
  /// someone dismisses it. This is the one that answers "is there more to
  /// come".
  static bool get isBatchActive => _isBatchActive;

  /// The flows the batch under way — or the last one — was started with, in
  /// the order it runs them.
  ///
  /// A caller outside the app has no other way to tell a batch that has
  /// finished three of eighteen flows from one that is done: between two
  /// flows nothing is running, and [FlowRunArchive] is not written until the
  /// batch returns. With this and [batchStates], `ext.fanny.report` can say
  /// `done: 3 of 18` while it happens.
  static List<FlowDefinition> get batchFlows => List.unmodifiable(_batchFlows);

  /// The flows of this batch that have finished, by id.
  static Map<String, FlowRunnerState> get batchStates =>
      Map.unmodifiable(_batchStates);

  /// How long the batch has been running, or ran for.
  static Duration? get batchElapsed => _batchWatch?.elapsed;

  /// Notice shown once after [copyScreenOutline] reopens Fanny.
  static String? pendingScreenNotice;

  /// Removes HUD / highlight from the overlay without ending the flow.
  ///
  /// Call before a host [MaterialApp] locale rebuild so overlay elements
  /// are not left as stale InheritedWidget dependents. HUD removal follows
  /// the same idle / post-frame rule as [_removeHighlight] so it never
  /// runs inside [InheritedElement.notifyClients].
  static void suspendOverlays() {
    if (!_isActive) return;
    _removeHighlight();
    _removeGhost();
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

  /// The Overlay the HUD goes into.
  ///
  /// [Overlay.of] only looks at ancestors, so a caller holding an Overlay's
  /// own context misses the very Overlay it is pointing at. That is exactly
  /// what walking the live tree for a Navigator hands you, which is how
  /// `ext.fanny.run` finds a context with no host in the loop, so accept that
  /// case before falling back.
  ///
  /// Checked in this order on purpose: the nearest Overlay is wanted, not an
  /// outer one a DevicePreview-style wrapper may have put above it.
  @visibleForTesting
  static OverlayState overlayFor(BuildContext context) {
    if (context is StatefulElement && context.state is OverlayState) {
      return context.state as OverlayState;
    }
    return Overlay.of(context);
  }

  static Future<void> launch({
    required BuildContext context,
    required FlowDefinition flow,
    int startIndex = 0,
    List<StepResult> priorSteps = const [],
  }) async {
    if (_isActive || _isRecording) {
      throw StateError('A UI flow is already running');
    }

    // Nearest app Overlay (not the DevicePreview / outer root): stays under
    // the same Localizations that change locale, so leftover lookups cannot
    // orphan the HUD as a non-descendant.
    final overlay = overlayFor(context);
    _overlay = overlay;

    _isActive = true;
    _returnedToFanny = false;
    _clearBatch();
    FlowRunArchive.clear();
    final cubit = FlowRunnerCubit();
    _cubit = cubit;
    final watch = Stopwatch();

    _wireDriverOverlays(overlay, cubit);
    HumanPrompt.contextResolver = () {
      final ctx = overlay.context;
      return ctx.mounted ? ctx : null;
    };

    var activeFlow = flow;

    Future<void> runOnce({
      int fromIndex = 0,
      List<StepResult> prior = const [],
    }) async {
      watch
        ..reset()
        ..start();
      if (fromIndex <= 0 && prior.isEmpty) {
        await cubit.runFlow(activeFlow);
      } else {
        await cubit.runFlowFrom(
          activeFlow,
          startIndex: fromIndex,
          priorSteps: prior,
        );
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
        activeFlow,
        onSessionFlowChanged: (patched) {
          activeFlow = patched;
        },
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
      // Mount the HUD before leave/reset waits so the first tap is not dead
      // air while Follow pace settles the navigator.
      showHud();
      await _leaveShell(context);
      await _waitForNavigatorIdle();
      await _resetToHome();
      await runOnce(fromIndex: startIndex, prior: priorSteps);
    } catch (error) {
      dispose();
      rethrow;
    } finally {
      _removeHighlight();
      _dismissGhost();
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
    if (_isActive || _isRecording) {
      throw StateError('A UI flow is already running');
    }
    if (flows.isEmpty) return;

    final overlay = overlayFor(context);
    _overlay = overlay;
    final hostContext = context;

    _isActive = true;
    _returnedToFanny = false;
    _batchStopRequested = false;
    _clearBatch();
    _isBatchActive = true;
    _batchFlows = List.unmodifiable(flows);
    FlowRunArchive.clear();
    final cubit = FlowRunnerCubit();
    _cubit = cubit;

    _wireDriverOverlays(
      overlay,
      cubit,
      stopRequested: () => cubit.isStopRequested || _batchStopRequested,
    );
    HumanPrompt.contextResolver = () {
      final ctx = overlay.context;
      return ctx.mounted ? ctx : null;
    };

    final batchStates = _batchStates;
    final batchIssues = <UiBatchIssue>[];
    var passed = 0;
    final watch = Stopwatch()..start();
    _batchWatch = watch;

    try {
      // Show the batch HUD before leave/reset waits so Run all / Watch Fanny
      // work never leave a blank gap after the starter card dismisses.
      _insertHud(
        overlay,
        cubit,
        flows.first,
        batchIndex: 0,
        batchTotal: flows.length,
        batchPassed: 0,
        batchIssues: const [],
      );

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
      _isBatchActive = false;
      UiDriver.onHighlight = null;
      UiDriver.onHighlightDone = null;
      UiDriver.onGhostCue = null;
      UiDriver.onGhostCueDone = null;
      UiDriver.isStopRequested = null;
      UiDriver.waitProgress.value = null;
      HumanPrompt.contextResolver = null;
      _detachGhostConfigWatch();
      _removeHighlight();
      _removeGhost();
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
    ValueChanged<FlowDefinition>? onSessionFlowChanged,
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

    final previous = _hudSession.value;
    _hudSession.value = _HudSession(
      cubit: cubit,
      flow: flow,
      batchIndex: batchIndex,
      batchTotal: batchTotal,
      batchPassed: batchPassed,
      batchIssues: batchIssues,
      onRerun: onRerun,
      onSessionFlowChanged:
          onSessionFlowChanged ?? previous?.onSessionFlowChanged,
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
                onSessionFlowChanged: (patched) {
                  session.onSessionFlowChanged?.call(patched);
                  final current = _hudSession.value;
                  if (current == null) return;
                  _hudSession.value = _HudSession(
                    cubit: current.cubit,
                    flow: patched,
                    batchIndex: current.batchIndex,
                    batchTotal: current.batchTotal,
                    batchPassed: current.batchPassed,
                    batchIssues: current.batchIssues,
                    onRerun: current.onRerun,
                    onSessionFlowChanged: current.onSessionFlowChanged,
                  );
                },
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
    // Never Theme.of: that would subscribe the overlay to MaterialApp. The
    // HUD and recorder use Fanny's own chrome so host typography / states
    // cannot bleed through.
    final theme = FannyPalette.chromeOf(host);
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

  static void _wireDriverOverlays(
    OverlayState overlay,
    FlowRunnerCubit cubit, {
    bool Function()? stopRequested,
  }) {
    UiDriver.isStopRequested =
        stopRequested ?? () => cubit.isStopRequested;
    UiDriver.onHighlight = (rectGetter) async {
      await _showHighlight(overlay, rectGetter);
    };
    UiDriver.onHighlightDone = _dismissHighlight;
    UiDriver.onGhostCue = (cue) async {
      await _showGhostCue(overlay, cue);
    };
    UiDriver.onGhostCueDone = _dismissGhost;
    _attachGhostConfigWatch();
  }

  /// Clears a lingering finger when Follow / ghost finger turn off.
  static void _attachGhostConfigWatch() {
    _detachGhostConfigWatch();
    void sync() {
      if (!UiFlowConfig.ghostFingerActive) {
        _ghostCue?.value = null;
      }
    }

    _ghostConfigListener = sync;
    UiFlowConfig.pace.addListener(sync);
    UiFlowConfig.showGhostFinger.addListener(sync);
  }

  static void _detachGhostConfigWatch() {
    final listener = _ghostConfigListener;
    if (listener != null) {
      UiFlowConfig.pace.removeListener(listener);
      UiFlowConfig.showGhostFinger.removeListener(listener);
    }
    _ghostConfigListener = null;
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
      // Keep the ghost above the ring when both are present.
      if (_ghostEntry != null && _ghostEntry!.mounted) {
        overlay.insert(_highlightEntry!, below: _ghostEntry);
      } else {
        overlay.insert(_highlightEntry!);
      }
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

  static Future<void> _showGhostCue(
    OverlayState overlay,
    UiGhostCue cue,
  ) async {
    if (!UiFlowConfig.ghostFingerActive) return;

    final hostStyle = _snapshotHost(overlay.context);
    final media = hostStyle.media;
    final theme = hostStyle.theme;
    final textDirection = hostStyle.textDirection;

    await _runOnFrame(() {
      final cueNotifier = _ghostCue ??= ValueNotifier<UiGhostCue?>(null);
      final dismissing = _ghostDismissing ??= ValueNotifier<bool>(false);
      dismissing.value = false;
      cueNotifier.value = cue;

      if (_ghostEntry != null) return;

      _ghostEntry = OverlayEntry(
        builder: (_) => _isolateFromHost(
          media: media,
          theme: theme,
          textDirection: textDirection,
          child: UiFlowGhostOverlay(
            cue: cueNotifier,
            dismissing: dismissing,
          ),
        ),
      );
      // Above the highlight ring; IgnorePointer so the HUD still receives taps.
      if (_highlightEntry != null && _highlightEntry!.mounted) {
        overlay.insert(_ghostEntry!, above: _highlightEntry);
      } else if (_hudEntry != null && _hudEntry!.mounted) {
        overlay.insert(_ghostEntry!, below: _hudEntry);
      } else {
        overlay.insert(_ghostEntry!);
      }
    });
  }

  static void _dismissGhost() {
    final dismissing = _ghostDismissing;
    final cue = _ghostCue;
    if (dismissing == null) return;
    cue?.value = null;
    dismissing.value = true;
    final generation = ++_ghostGeneration;
    Future<void>.delayed(UiFlowConfig.highlightFadeOut, () {
      if (generation != _ghostGeneration) return;
      if (!identical(_ghostDismissing, dismissing)) return;
      _removeGhost();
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

  static void _removeGhost() {
    _ghostGeneration++;
    final entry = _ghostEntry;
    final dismissing = _ghostDismissing;
    final cue = _ghostCue;
    _ghostEntry = null;
    _ghostDismissing = null;
    _ghostCue = null;
    if (entry == null && dismissing == null && cue == null) {
      return;
    }

    void remove() {
      if (entry != null && entry.mounted) entry.remove();
      dismissing?.dispose();
      cue?.dispose();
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
      FlowRunArchive.recordBatch(states, elapsed: elapsed);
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

  /// Leaves Fanny, copies [UiDriver.screenOutline] from the live app, and
  /// reopens Fanny when the host closed the runner page.
  ///
  /// Does not call [UiFlowConfig.resetToHome], so the screen under Fanny
  /// stays. Returns the notice text; the caller shows it when still mounted.
  static Future<String> copyScreenOutline({
    required BuildContext context,
  }) async {
    if (_isActive || _isRecording || FlowRecorder.isActive) {
      return 'A flow is already running';
    }

    final overlay = overlayFor(context);
    final hostContext = context;

    await _leaveShell(context);
    await _waitForNavigatorIdle();
    await WidgetsBinding.instance.endOfFrame;

    final outline = UiDriver.screenOutline();
    final empty = outline == 'No key, text, or label on screen';
    var notice = empty ? outline : 'Screen copied';
    try {
      await Clipboard.setData(ClipboardData(text: outline));
    } catch (_) {
      notice = 'Copy failed';
    }

    if (hostContext.mounted) {
      return notice;
    }

    pendingScreenNotice = notice;
    final reopen = UiFlowConfig.reopenFannyFlow;
    final overlayContext = overlay.context;
    if (reopen != null && overlayContext.mounted) {
      reopen(overlayContext);
    }
    return notice;
  }

  /// Leaves Fanny and records taps / text into a flow catalog on Stop.
  static Future<void> startRecording({required BuildContext context}) async {
    if (_isActive || _isRecording || FlowRecorder.isActive) return;

    final overlay = overlayFor(context);
    _overlay = overlay;
    _isRecording = true;
    _returnedToFanny = false;

    final recorder = FlowRecorder();
    _recorder = recorder;

    try {
      await _leaveShell(context);
      await _waitForNavigatorIdle();
      recorder.start();
      _insertRecordChip(overlay, recorder);
    } catch (error) {
      _disposeRecording();
      rethrow;
    }
  }

  static void _insertRecordChip(OverlayState overlay, FlowRecorder recorder) {
    _recordEntry?.remove();
    final hostStyle = _snapshotHost(overlay.context);
    _hudMedia = hostStyle.media;
    _hudTheme = hostStyle.theme;
    _hudTextDirection = hostStyle.textDirection;

    _recordEntry = OverlayEntry(
      builder: (overlayContext) {
        final media = _hudMedia;
        final theme = _hudTheme;
        final textDirection = _hudTextDirection;
        if (media == null || theme == null || textDirection == null) {
          return const SizedBox.shrink();
        }
        return _isolateFromHost(
          media: media,
          theme: theme,
          textDirection: textDirection,
          child: _RecordingChip(
            recorder: recorder,
            initialOrigin: _recordChipOrigin,
            onOriginChanged: (origin) => _recordChipOrigin = origin,
            onStop: (chipContext) {
              unawaited(_presentStopSheet(chipContext));
            },
          ),
        );
      },
    );
    overlay.insert(_recordEntry!);
  }

  /// Stops the recording the way the chip's **Stop** does.
  ///
  /// Public so a caller that is not the chip — `ext.fanny.recording`, say —
  /// ends a session through the same path, chip removal and handoff included.
  /// [copyToClipboard] false ends the session without touching the
  /// clipboard. A caller that gets the catalog in its own answer —
  /// `ext.fanny.recording` with `action=stop` — has no use for it there, and
  /// a clipboard a browser refuses used to leave the recording running with
  /// nothing able to end it: the chip keeps its retry, a tool gets a stop
  /// that stops.
  static Future<void> stopRecording({bool copyToClipboard = true}) =>
      _stopRecording(copyToClipboard: copyToClipboard);

  static Future<void> _presentStopSheet(BuildContext context) async {
    final colors = FannyPalette.of(context);
    final choice = await showModalBottomSheet<_RecordStopChoice>(
      context: context,
      backgroundColor: colors.paper,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FannyPalette.radius),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Finish recording',
                  style: FannyStyles.title.copyWith(color: colors.ink),
                ),
                const SizedBox(height: 12),
                FannyAction(
                  text: 'Copy & finish',
                  icon: Icons.copy_outlined,
                  onPressed: () => Navigator.of(sheetContext).pop(
                    _RecordStopChoice.copyAndFinish,
                  ),
                ),
                const SizedBox(height: 8),
                FannyAction(
                  text: 'Finish without copying',
                  filled: false,
                  onPressed: () => Navigator.of(sheetContext).pop(
                    _RecordStopChoice.finishWithoutCopy,
                  ),
                ),
                const SizedBox(height: 8),
                TextButton(
                  onPressed: () => Navigator.of(sheetContext).pop(
                    _RecordStopChoice.discard,
                  ),
                  style: TextButton.styleFrom(
                    foregroundColor: colors.warm,
                  ),
                  child: const Text('Discard'),
                ),
              ],
            ),
          ),
        );
      },
    );
    if (choice == null) return;
    switch (choice) {
      case _RecordStopChoice.copyAndFinish:
        await _stopRecording(copyToClipboard: true);
      case _RecordStopChoice.finishWithoutCopy:
        await _stopRecording(copyToClipboard: false);
      case _RecordStopChoice.discard:
        await _discardRecording();
    }
  }

  static Future<void> _stopRecording({bool copyToClipboard = true}) async {
    final recorder = _recorder;
    if (recorder == null) return;
    final overlay = _overlay;

    final json = recorder.encodeCatalog();
    if (json == null) return;

    // Keep it before the clipboard, not after: a copy that throws used to
    // leave the recording reachable only from the live chip.
    FlowRecordArchive.record(json, steps: recorder.steps.length);

    if (copyToClipboard) {
      try {
        await Clipboard.setData(ClipboardData(text: json));
      } catch (_) {
        // The chip stays up on purpose: pressing Stop again is the retry, and
        // on the web that second press is itself the user gesture a clipboard
        // write wanted. A caller that passed copyToClipboard: false never
        // gets here, so no retry is ever the only way out.
        recorder.chipLabel.value = 'Copy failed';
        return;
      }
    }

    recorder.end();
    _removeRecordChip();
    _recorder = null;
    _isRecording = false;

    if (_returnedToFanny) return;
    _returnedToFanny = true;
    UiFlowHandoff.openFresh();
    if (overlay != null && overlay.mounted) {
      _reopenFanny(overlay.context);
    }
    _overlay = null;
    _hudMedia = null;
    _hudTheme = null;
    _hudTextDirection = null;
  }

  /// Ends a recording without archiving or copying — the chip's Discard path.
  static Future<void> _discardRecording() async {
    final recorder = _recorder;
    if (recorder == null) return;
    recorder.end();
    _removeRecordChip();
    _recorder = null;
    _isRecording = false;
    _overlay = null;
    _hudMedia = null;
    _hudTheme = null;
    _hudTextDirection = null;
  }

  static void _removeRecordChip() {
    final entry = _recordEntry;
    _recordEntry = null;
    if (entry == null) return;
    if (entry.mounted) entry.remove();
  }

  static void _disposeRecording() {
    _recorder?.dispose();
    _recorder = null;
    _removeRecordChip();
    _isRecording = false;
  }

  static void dispose() {
    // Close tears the HUD down without a handoff, so archive here: it is the
    // one path every dismissal goes through. A batch archived on the way
    // back must not be clobbered by its last flow.
    final finished = _cubit?.state;
    if (finished != null && !FlowRunArchive.isBatch) {
      FlowRunArchive.record(finished);
    }
    UiDriver.onHighlight = null;
    UiDriver.onHighlightDone = null;
    UiDriver.onGhostCue = null;
    UiDriver.onGhostCueDone = null;
    UiDriver.isStopRequested = null;
    UiDriver.waitProgress.value = null;
    HumanPrompt.contextResolver = null;
    UiDriver.resume();
    UiFlowConfig.resetPace();
    UiFlowConfig.resetGhostFinger();
    _detachGhostConfigWatch();
    _removeHighlight();
    _removeGhost();
    _disposeRecording();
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
    _isBatchActive = false;
    _batchStopRequested = false;
  }

  /// Forgets the last batch, so progress never describes the run before this
  /// one. [dispose] deliberately leaves it: the HUD comes down before a
  /// caller outside the app has read the result.
  static void _clearBatch() {
    _isBatchActive = false;
    _batchFlows = const [];
    _batchStates.clear();
    _batchWatch = null;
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
    this.onSessionFlowChanged,
  });

  final FlowRunnerCubit cubit;
  final FlowDefinition flow;
  final int? batchIndex;
  final int? batchTotal;
  final int? batchPassed;
  final List<UiBatchIssue> batchIssues;
  final Future<void> Function()? onRerun;
  final ValueChanged<FlowDefinition>? onSessionFlowChanged;
}

enum _RecordStopChoice { copyAndFinish, finishWithoutCopy, discard }

class _RecordingChip extends StatefulWidget {
  const _RecordingChip({
    required this.recorder,
    required this.onStop,
    required this.onOriginChanged,
    this.initialOrigin,
  });

  final FlowRecorder recorder;
  final ValueChanged<BuildContext> onStop;
  final ValueChanged<Offset> onOriginChanged;
  final Offset? initialOrigin;

  @override
  State<_RecordingChip> createState() => _RecordingChipState();
}

class _RecordingChipState extends State<_RecordingChip>
    with SingleTickerProviderStateMixin {
  late Offset _origin;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _origin = widget.initialOrigin ?? const Offset(16, 96);
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1100),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final media = MediaQuery.of(context);
    final size = media.size;
    final padding = media.padding;
    final maxLeft = (size.width - 220).clamp(0.0, size.width);
    final maxTop = (size.height - 56).clamp(0.0, size.height);
    final left = _origin.dx.clamp(padding.left, maxLeft);
    final top = _origin.dy.clamp(padding.top + 8, maxTop);

    return Stack(
      fit: StackFit.expand,
      children: [
        Positioned(
          left: left,
          top: top,
          child: MetaData(
            metaData: UiFlowConfig.hudHitTestToken,
            behavior: HitTestBehavior.opaque,
            child: Material(
              color: colors.overlaySurface.withValues(
                alpha: UiFlowConfig.hudOpacity.clamp(0.75, 0.95),
              ),
              elevation: 6,
              borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onPanUpdate: (details) {
                        setState(() {
                          _origin = Offset(
                            (_origin.dx + details.delta.dx).clamp(
                              padding.left,
                              maxLeft,
                            ),
                            (_origin.dy + details.delta.dy).clamp(
                              padding.top + 8,
                              maxTop,
                            ),
                          );
                        });
                        widget.onOriginChanged(_origin);
                      },
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 6),
                        child: Icon(
                          Icons.drag_indicator,
                          size: 18,
                          color: colors.overlayForeground.withValues(alpha: 0.85),
                        ),
                      ),
                    ),
                    FadeTransition(
                      opacity: Tween<double>(begin: 0.45, end: 1.0).animate(
                        CurvedAnimation(
                          parent: _pulse,
                          curve: Curves.easeInOut,
                        ),
                      ),
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: colors.warm,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ValueListenableBuilder<String>(
                      valueListenable: widget.recorder.chipLabel,
                      builder: (context, label, _) {
                        return ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 140),
                          child: Text(
                            label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FannyStyles.bodySmall.copyWith(
                              color: colors.overlayForeground,
                              fontWeight: FontWeight.w600,
                              fontSize: 12,
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(width: 8),
                    TextButton(
                      onPressed: () => widget.onStop(context),
                      style: TextButton.styleFrom(
                        foregroundColor: colors.overlayForeground,
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size(48, 32),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      child: const Text('Stop'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
