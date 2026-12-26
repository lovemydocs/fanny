import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_cubit.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/engine/finder_inspector.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/flow_failure_report.dart';
import 'package:fanny/src/ui/flow_step_detail_panel.dart';
import 'package:fanny/src/ui/flow_step_list.dart';
import 'package:fanny/src/ui/selector_repair_session.dart';
import 'package:fanny/src/ui/step_presentation.dart';
import 'package:fanny/src/ui/ui_batch_issue.dart';
import 'package:fanny/src/ui/ui_flow_finder_inspector.dart';

class UiFlowHud extends StatefulWidget {
  const UiFlowHud({
    super.key,
    required this.cubit,
    required this.flow,
    required this.onStop,
    required this.onClose,
    required this.onOpenFannyFlow,
    this.onRerun,
    this.onSessionFlowChanged,
    this.initialOrigin,
    this.onOriginChanged,
    this.batchIndex,
    this.batchTotal,
    this.batchPassed,
    this.batchIssues = const [],
  });

  /// Finder key for the collapsed Follow-pace live step caption.
  static const liveCaptionKey = ValueKey<String>('uiFlowHudLiveCaption');

  /// Finder key for the Inspect mode toggle in the HUD header.
  static const inspectToggleKey = ValueKey<String>('uiFlowHudInspectToggle');

  final FlowRunnerCubit cubit;
  final FlowDefinition flow;
  final VoidCallback onStop;
  final VoidCallback onClose;
  final VoidCallback onOpenFannyFlow;
  final Future<void> Function()? onRerun;

  /// Called when a selector repair replaces the session flow under the HUD.
  final ValueChanged<FlowDefinition>? onSessionFlowChanged;

  /// Last drag position from a previous HUD instance (batch / highlight).
  final Offset? initialOrigin;
  final ValueChanged<Offset>? onOriginChanged;
  final int? batchIndex;
  final int? batchTotal;
  final int? batchPassed;
  final List<UiBatchIssue> batchIssues;

  @override
  State<UiFlowHud> createState() => _UiFlowHudState();
}

class _UiFlowHudState extends State<UiFlowHud> {
  static const _edgeInset = 8.0;

  /// Collapsed control-bar height used when clamping drag.
  ///
  /// Vertical clamp must not use the expanded panel height: that pinned the
  /// top of the steps list to the safe top and blocked the bar from moving
  /// higher. [ConstrainedBox] + [_maxHudHeight] shrink the panel instead.
  /// Includes the 2px step progress strip and the optional live caption row.
  static const _barClampHeight = 118.0;

  final _chipKey = GlobalKey();
  late Offset? _topLeft = widget.initialOrigin;
  Size _chipSize = const Size(280, 72);
  bool _inspecting = false;
  FinderInspection? _inspection;

  /// Layout size of the Overlay this HUD is positioned in.
  ///
  /// [MediaQuery.size] is the window. Under a scaled frame (portal or
  /// device preview) the Positioned space is smaller, so clamp and drag
  /// use this box instead.
  Size? _stage;

  /// False until the chip has been measured once. The first measure must not
  /// shift a restored drag origin; later height changes (expand) keep the
  /// bottom edge fixed so the panel grows upward.
  bool _hasMeasuredSize = false;

  bool _isCompact(Size screen) => screen.shortestSide < 600;

  double _cardWidth(Size screen) {
    final maxWidth = _isCompact(screen) ? 280.0 : 380.0;
    final available = screen.width - (_edgeInset * 2);
    return available < maxWidth ? available : maxWidth;
  }

  /// Distance from the top safe inset to the HUD's bottom edge.
  double _maxHudHeight(Size screen, EdgeInsets padding, Offset origin) {
    final bottom = screen.height - origin.dy - _chipSize.height;
    final available = screen.height - (padding.top + _edgeInset) - bottom;
    return available < 0 ? 0 : available;
  }

  /// Steps list height that still leaves the control bar on screen.
  double _panelMaxHeight(Size screen, EdgeInsets padding, Offset origin) {
    // Title row plus the control bar (actions can wrap to a second line).
    const barReserve = 210.0;
    const issuesReserve = 148.0;
    var reserved = barReserve + 8;
    if (widget.batchIssues.isNotEmpty) reserved += issuesReserve;
    final room = _maxHudHeight(screen, padding, origin) - reserved;
    final cap = _isCompact(screen) ? 280.0 : 320.0;
    if (room <= 0) return 0;
    return room > cap ? cap : room;
  }

  Offset _defaultOrigin(Size screen, EdgeInsets padding, double width) {
    return Offset(
      screen.width - width - _edgeInset - padding.right,
      screen.height - _chipSize.height - _edgeInset - padding.bottom,
    );
  }

  /// Overlay box when the incoming constraints are bounded; otherwise the
  /// window size from [MediaQuery].
  Size _stageSize(BoxConstraints constraints, Size mediaSize) {
    final width = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : mediaSize.width;
    final height = constraints.hasBoundedHeight
        ? constraints.maxHeight
        : mediaSize.height;
    return Size(width, height);
  }

  Offset _clamp(Offset origin, Size stage, EdgeInsets padding) {
    final minX = padding.left + _edgeInset;
    final maxX = stage.width - padding.right - _chipSize.width - _edgeInset;
    final dx = origin.dx.clamp(minX, maxX < minX ? minX : maxX);

    // Anchor on the control-bar bottom (Positioned.bottom). An expanded
    // panel may make origin.dy negative; maxHudHeight shrinks it to fit.
    final bottom = stage.height - origin.dy - _chipSize.height;
    final minBottom = padding.bottom + _edgeInset;
    final barHeight = _chipSize.height < _barClampHeight
        ? _chipSize.height
        : _barClampHeight;
    final maxBottom = stage.height - padding.top - _edgeInset - barHeight;
    final clampedBottom = bottom.clamp(
      minBottom,
      maxBottom < minBottom ? minBottom : maxBottom,
    );
    final dy = stage.height - clampedBottom - _chipSize.height;
    return Offset(dx, dy);
  }

  void _setOrigin(Offset origin) {
    _topLeft = origin;
    widget.onOriginChanged?.call(origin);
  }

  void _syncChipLayout(Size stage, EdgeInsets padding) {
    final box = _chipKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final size = box.size;
    final needsPlace = _topLeft == null;
    final sizeChanged = size != _chipSize;
    final origin = _topLeft;
    final drifted = origin != null && _clamp(origin, stage, padding) != origin;
    if (!needsPlace && !sizeChanged && !drifted) return;
    setState(() {
      final previousHeight = _chipSize.height;
      final keepBottom = _hasMeasuredSize && _topLeft != null;
      _chipSize = size;
      _hasMeasuredSize = true;
      var current = _topLeft ?? _defaultOrigin(stage, padding, size.width);
      if (keepBottom) {
        current = Offset(
          current.dx,
          current.dy - (size.height - previousHeight),
        );
      }
      _setOrigin(_clamp(current, stage, padding));
    });
  }

  void _onDragDelta(Offset delta) {
    final media = MediaQuery.of(context);
    final stage = _stage ?? media.size;
    final current =
        _topLeft ?? _defaultOrigin(stage, media.padding, _cardWidth(stage));
    setState(() {
      _setOrigin(_clamp(current + delta, stage, media.padding));
    });
  }

  void _setInspecting(bool value) {
    setState(() {
      _inspecting = value;
      if (!value) _inspection = null;
    });
  }

  void _onInspectAt(Offset global) {
    final next = FinderInspector.inspectAt(global);
    setState(() => _inspection = next);
  }

  void _onSelectCandidate(int index) {
    final current = _inspection;
    if (current == null) return;
    setState(() => _inspection = current.select(index));
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final media = MediaQuery.of(context);
        final stage = _stageSize(constraints, media.size);
        _stage = stage;
        return _buildOnStage(media.padding, stage);
      },
    );
  }

  Widget _buildOnStage(EdgeInsets padding, Size stage) {
    final compact = _isCompact(stage);
    final width = _cardWidth(stage);
    final origin = _topLeft ?? _defaultOrigin(stage, padding, width);
    final bottom = stage.height - origin.dy - _chipSize.height;
    final maxHud = _maxHudHeight(stage, padding, origin);
    final narrow = stage.width < 480;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncChipLayout(stage, padding);
    });

    // Own Stack so Positioned does not need the overlay theater. The
    // isolate shell sits above this entry and would block stack parent
    // data if Positioned were the OverlayEntry root. `bottom` keeps the
    // control bar put when the steps panel opens: the column grows
    // upward. The Stack fills the Overlay box: clamp against that, not
    // the window, so a scaled portal and the host app share one limit.
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_inspecting)
          UiFlowFinderInspectorOverlay(
            inspection: _inspection,
            onInspectAt: _onInspectAt,
            onSelectCandidate: _onSelectCandidate,
            onExit: () => _setInspecting(false),
            stage: stage,
            padding: padding,
            panelBottomInset: _chipSize.height + 12,
          ),
        Positioned(
          left: origin.dx,
          bottom: bottom,
          // Localizations inserts Semantics. Keep it under Positioned.
          child: _HudLocalizations(
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: maxHud > 0 ? maxHud : double.infinity,
              ),
              child: NotificationListener<SizeChangedLayoutNotification>(
                onNotification: (_) {
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (!mounted) return;
                    _syncChipLayout(stage, padding);
                  });
                  return true;
                },
                child: SizeChangedLayoutNotifier(
                  child: ValueListenableBuilder<bool>(
                    valueListenable: UiDriver.passPointersThroughHud,
                    builder: (context, passThrough, child) {
                      return IgnorePointer(ignoring: passThrough, child: child);
                    },
                    child: MetaData(
                      metaData: UiFlowConfig.hudHitTestToken,
                      behavior: HitTestBehavior.deferToChild,
                      child: Material(
                        type: MaterialType.transparency,
                        child: ListenableBuilder(
                          listenable: widget.cubit,
                          builder: (context, _) {
                            return KeyedSubtree(
                              key: _chipKey,
                              child: _HudChip(
                                cubit: widget.cubit,
                                flow: widget.flow,
                                state: widget.cubit.state,
                                stopSignal: widget.cubit.stopSignal,
                                onStop: widget.onStop,
                                onClose: widget.onClose,
                                onOpenFannyFlow: widget.onOpenFannyFlow,
                                onRerun: widget.onRerun,
                                onSessionFlowChanged:
                                    widget.onSessionFlowChanged,
                                batchIndex: widget.batchIndex,
                                batchTotal: widget.batchTotal,
                                batchPassed: widget.batchPassed,
                                batchIssues: widget.batchIssues,
                                cardWidth: width,
                                panelMaxHeight: _panelMaxHeight(
                                  stage,
                                  padding,
                                  origin,
                                ),
                                surfaceAlpha: UiFlowConfig.hudOpacity,
                                startExpanded: !compact,
                                onDragDelta: _onDragDelta,
                                inspecting: _inspecting,
                                narrowHeader: narrow,
                                onToggleInspect: () =>
                                    _setInspecting(!_inspecting),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Fixed `en` so the card does not subscribe to the host locale.
///
/// Kept under [Positioned]: [Localizations] builds a [Semantics] render
/// object that must not sit between [Positioned] and its [Stack].
class _HudLocalizations extends StatelessWidget {
  const _HudLocalizations({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Localizations(
      locale: const Locale('en'),
      delegates: const [
        DefaultMaterialLocalizations.delegate,
        DefaultWidgetsLocalizations.delegate,
        DefaultCupertinoLocalizations.delegate,
      ],
      child: child,
    );
  }
}

class _HudChip extends StatefulWidget {
  const _HudChip({
    required this.cubit,
    required this.flow,
    required this.state,
    required this.stopSignal,
    required this.onStop,
    required this.onClose,
    required this.onOpenFannyFlow,
    required this.cardWidth,
    required this.panelMaxHeight,
    required this.surfaceAlpha,
    required this.startExpanded,
    required this.onDragDelta,
    required this.inspecting,
    required this.narrowHeader,
    required this.onToggleInspect,
    this.onRerun,
    this.onSessionFlowChanged,
    this.batchIndex,
    this.batchTotal,
    this.batchPassed,
    this.batchIssues = const [],
  });

  final FlowRunnerCubit cubit;
  final FlowDefinition flow;
  final FlowRunnerState state;
  final ValueNotifier<bool> stopSignal;
  final VoidCallback onStop;
  final VoidCallback onClose;
  final VoidCallback onOpenFannyFlow;
  final Future<void> Function()? onRerun;
  final ValueChanged<FlowDefinition>? onSessionFlowChanged;
  final int? batchIndex;
  final int? batchTotal;
  final int? batchPassed;
  final List<UiBatchIssue> batchIssues;
  final double cardWidth;
  final double panelMaxHeight;
  final double surfaceAlpha;
  final bool startExpanded;
  final ValueChanged<Offset> onDragDelta;
  final bool inspecting;
  final bool narrowHeader;
  final VoidCallback onToggleInspect;

  @override
  State<_HudChip> createState() => _HudChipState();
}

class _HudChipState extends State<_HudChip> {
  static const _issuesMaxHeight = 140.0;

  late bool _expanded = widget.startExpanded;
  bool _expandedBeforePause = true;
  bool _collapsedByPause = false;
  bool _rerunning = false;

  void _onPauseChanged() {
    if (!mounted) return;
    final paused = UiDriver.isPaused.value;
    if (paused && !_collapsedByPause) {
      _expandedBeforePause = _expanded;
      setState(() {
        _expanded = false;
        _collapsedByPause = true;
      });
      return;
    }
    if (!paused && _collapsedByPause) {
      setState(() {
        _expanded = _expandedBeforePause;
        _collapsedByPause = false;
      });
    }
  }

  void _toggleExpanded() {
    setState(() {
      _expanded = !_expanded;
      // Manual expand while paused owns the panel.
      if (_expanded) _collapsedByPause = false;
    });
  }

  Future<void> _handleRerun() async {
    final rerun = widget.onRerun;
    if (rerun == null || _rerunning) return;
    setState(() => _rerunning = true);
    try {
      await rerun();
    } finally {
      if (mounted) setState(() => _rerunning = false);
    }
  }

  @override
  void initState() {
    super.initState();
    _expandedBeforePause = widget.startExpanded;
    UiDriver.isPaused.addListener(_onPauseChanged);
  }

  @override
  void dispose() {
    UiDriver.isPaused.removeListener(_onPauseChanged);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final isRunning =
        state is FlowRunnerStateRunning ||
        state is FlowRunnerStateStepCompleted;
    final isFinished =
        state is FlowRunnerStateFlowCompleted || state is FlowRunnerStateError;
    final displayFlow = _flowFromState(state) ?? widget.flow;
    final width = widget.cardWidth;
    final batchBadge = _batchBadge();
    final batchTally = _batchTally();
    final hasBatchIssues = widget.batchIssues.isNotEmpty;
    final stepProgress = _stepProgress(state, displayFlow);
    final statusIcon = _statusIcon(state);

    final colors = FannyPalette.of(context);
    final surface = colors.overlaySurface.withValues(
      alpha: widget.surfaceAlpha,
    );
    final fg = colors.overlayForeground;
    const radius = FannyPalette.radius;
    final border = Border.all(color: fg.withValues(alpha: 0.18));

    return ValueListenableBuilder<UiFlowPace>(
      valueListenable: UiFlowConfig.pace,
      builder: (context, _, __) {
        return ValueListenableBuilder<bool>(
          valueListenable: UiFlowConfig.showGhostFinger,
          builder: (context, _, __) {
            final liveCaption = _liveStepCaption(state, displayFlow);
            return SizedBox(
              width: width,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_expanded && !widget.inspecting) ...[
                    if (hasBatchIssues) ...[
                      _BatchIssuesPanel(
                        issues: widget.batchIssues,
                        maxHeight: _issuesMaxHeight,
                        width: width,
                      ),
                      const SizedBox(height: 6),
                    ],
                    _StepsPanel(
                      flow: displayFlow,
                      state: state,
                      maxHeight: widget.panelMaxHeight,
                      width: width,
                      surfaceAlpha: widget.surfaceAlpha,
                      cubit: widget.cubit,
                      onSessionFlowChanged: widget.onSessionFlowChanged,
                      onRerunFrom: isRunning
                          ? null
                          : (index) => widget.cubit.rerunFrom(index),
                    ),
                    const SizedBox(height: 6),
                  ],
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(radius),
                      border: border,
                      boxShadow: [
                        BoxShadow(
                          color: colors.ink.withValues(alpha: 0.16),
                          blurRadius: 8,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _HudBar(
                            flowName: displayFlow.name,
                            foreground: fg,
                            expanded: _expanded && !widget.inspecting,
                            onToggle: widget.inspecting
                                ? () {}
                                : _toggleExpanded,
                            onDragDelta: widget.onDragDelta,
                            state: state,
                            isRunning: isRunning,
                            isFinished: isFinished,
                            isError: state is FlowRunnerStateError,
                            stopSignal: widget.stopSignal,
                            statusIcon: statusIcon,
                            batchBadge: batchBadge,
                            batchTally: batchTally,
                            hasBatchIssues: hasBatchIssues,
                            detailLine: _detailLine,
                            stepProgress: stepProgress,
                            onStop: widget.onStop,
                            onClose: widget.onClose,
                            onOpenFannyFlow: widget.onOpenFannyFlow,
                            onRerun: widget.onRerun == null || _rerunning
                                ? null
                                : _handleRerun,
                            onPause: () => widget.cubit.pauseUi(),
                            onResume: () => widget.cubit.resumeUi(),
                            onRetryStep: () =>
                                widget.cubit.retryFailedStep(),
                            onContinue: () =>
                                widget.cubit.continueAfterFailure(),
                            canCopyFailure: FlowFailureReport.forRun(
                                  displayFlow,
                                  state,
                                ) !=
                                null,
                            onCopyFailure: () {
                              final report = FlowFailureReport.forRun(
                                displayFlow,
                                state,
                              );
                              if (report == null) return;
                              copyStepClipboard(
                                context,
                                report,
                                'Failure report copied',
                              );
                            },
                            inspecting: widget.inspecting,
                            narrowHeader: widget.narrowHeader,
                            onToggleInspect: widget.onToggleInspect,
                          ),
                          if (liveCaption != null && !widget.inspecting)
                            _HudLiveCaption(
                              text: liveCaption,
                              foreground: fg,
                            ),
                          if (stepProgress != null && !widget.inspecting)
                            _HudProgressBar(value: stepProgress),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// Follow-pace caption for the collapsed chip; null when expanded / Fast.
  String? _liveStepCaption(
    FlowRunnerState state,
    FlowDefinition flow,
  ) {
    if (_expanded) return null;
    if (!UiFlowConfig.ghostFingerActive) return null;
    if (state is! FlowRunnerStateRunning) return null;
    final index = state.currentStepIndex;
    if (index < 0 || index >= flow.steps.length) return null;
    return StepPresentation.liveCaption(
      step: flow.steps[index],
      stepIndex: index,
      stepTotal: flow.steps.length,
    );
  }

  FlowDefinition? _flowFromState(FlowRunnerState state) {
    return switch (state) {
      FlowRunnerStateIdle() => null,
      FlowRunnerStateRunning(:final flow) => flow,
      FlowRunnerStateStepCompleted(:final flow) => flow,
      FlowRunnerStateFlowCompleted(:final flow) => flow,
      FlowRunnerStateError(:final flow) => flow,
    };
  }

  bool get _hasBatch =>
      widget.batchIndex != null &&
      widget.batchTotal != null &&
      widget.batchTotal! > 0;

  String? _batchBadge() {
    if (!_hasBatch) return null;
    return '${widget.batchIndex! + 1}/${widget.batchTotal}';
  }

  String? _batchTally() {
    if (!_hasBatch) return null;
    final issues = widget.batchIssues;
    final errors = issues.where((i) => !i.isBlocked).length;
    final blocked = issues.where((i) => i.isBlocked).length;
    final parts = <String>[];
    if (widget.batchPassed != null && widget.batchPassed! > 0) {
      parts.add('${widget.batchPassed} passed');
    }
    if (errors > 0) parts.add('$errors errors');
    if (blocked > 0) parts.add('$blocked blocked');
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  IconData _statusIcon(FlowRunnerState state) {
    return switch (state) {
      FlowRunnerStateError() => Icons.close,
      FlowRunnerStateFlowCompleted() => Icons.check,
      FlowRunnerStateIdle() => Icons.remove,
      _ => Icons.circle,
    };
  }

  String _detailLine({
    required FlowRunnerState state,
    required bool isRunning,
    required bool stopping,
    required bool paused,
    required UiWaitProgress? wait,
    bool fast = false,
  }) {
    if (stopping && isRunning) return 'Stopping…';
    if (paused && isRunning) return 'Paused';
    if (wait != null && isRunning) {
      final waitLine = 'Waiting · ${wait.target} · ${wait.secondsLeft}s';
      return fast ? 'Fast · $waitLine' : waitLine;
    }
    final core = switch (state) {
      FlowRunnerStateIdle() => 'Ready',
      FlowRunnerStateRunning(:final currentStepIndex, :final flow) =>
        '${currentStepIndex + 1}/${flow.steps.length} · '
            '${flow.steps[currentStepIndex].name}',
      FlowRunnerStateStepCompleted(:final completedStepIndex, :final flow) =>
        '${completedStepIndex + 1}/${flow.steps.length} · '
            '${flow.steps[completedStepIndex].name}',
      FlowRunnerStateFlowCompleted(:final completedSteps) => _finishedLabel(
        completedSteps,
      ),
      FlowRunnerStateError(:final failedStepIndex) =>
        'Failed at ${failedStepIndex + 1}',
    };
    return fast && isRunning ? 'Fast · $core' : core;
  }

  double? _stepProgress(FlowRunnerState state, FlowDefinition flow) {
    final total = flow.steps.length;
    if (total == 0) return null;
    return switch (state) {
      FlowRunnerStateRunning(:final currentStepIndex) =>
        ((currentStepIndex + 1).clamp(1, total) / total).toDouble(),
      FlowRunnerStateStepCompleted(:final completedStepIndex) =>
        ((completedStepIndex + 1).clamp(1, total) / total).toDouble(),
      FlowRunnerStateFlowCompleted() => 1.0,
      FlowRunnerStateError(:final failedStepIndex) =>
        ((failedStepIndex + 1).clamp(1, total) / total).toDouble(),
      FlowRunnerStateIdle() => null,
    };
  }

  static String _finishedLabel(List<StepResult> completedSteps) {
    final failed = completedSteps
        .where((s) => s.outcome == StepOutcome.failed)
        .length;
    final blocked = completedSteps
        .where((s) => s.outcome == StepOutcome.blocked)
        .length;
    final flaky = completedSteps
        .where((s) => s.outcome == StepOutcome.flaky)
        .length;
    if (failed == 0 && blocked == 0 && flaky == 0) {
      return 'Passed (${completedSteps.length} steps)';
    }
    if (failed == 0 && blocked == 0) {
      return 'Passed · $flaky flaky';
    }
    return 'Finished · $failed failed · $blocked blocked'
        '${flaky > 0 ? ' · $flaky flaky' : ''}';
  }
}

typedef _HudDetailLine =
    String Function({
      required FlowRunnerState state,
      required bool isRunning,
      required bool stopping,
      required bool paused,
      required UiWaitProgress? wait,
      bool fast,
    });

/// One-line status bar: drag · status · name · progress · actions.
class _HudBar extends StatelessWidget {
  const _HudBar({
    required this.flowName,
    required this.foreground,
    required this.expanded,
    required this.onToggle,
    required this.onDragDelta,
    required this.state,
    required this.isRunning,
    required this.isFinished,
    required this.isError,
    required this.stopSignal,
    required this.statusIcon,
    required this.batchBadge,
    required this.batchTally,
    required this.hasBatchIssues,
    required this.detailLine,
    required this.stepProgress,
    required this.onStop,
    required this.onClose,
    required this.onOpenFannyFlow,
    required this.onRerun,
    required this.onPause,
    required this.onResume,
    required this.onRetryStep,
    required this.onContinue,
    required this.canCopyFailure,
    required this.onCopyFailure,
    required this.inspecting,
    required this.narrowHeader,
    required this.onToggleInspect,
  });

  static const _railWidth = 28.0;
  static const _hitSize = 32.0;

  final String flowName;
  final Color foreground;
  final bool expanded;
  final VoidCallback onToggle;
  final ValueChanged<Offset> onDragDelta;
  final FlowRunnerState state;
  final bool isRunning;
  final bool isFinished;
  final bool isError;
  final ValueNotifier<bool> stopSignal;
  final IconData statusIcon;
  final String? batchBadge;
  final String? batchTally;
  final bool hasBatchIssues;
  final _HudDetailLine detailLine;
  final double? stepProgress;
  final VoidCallback onStop;
  final VoidCallback onClose;
  final VoidCallback onOpenFannyFlow;
  final VoidCallback? onRerun;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onRetryStep;
  final VoidCallback onContinue;
  final bool canCopyFailure;
  final VoidCallback onCopyFailure;
  final bool inspecting;
  final bool narrowHeader;
  final VoidCallback onToggleInspect;

  String get _progressText {
    if (stepProgress == null) return '';
    final total = switch (state) {
      FlowRunnerStateRunning(:final flow) => flow.steps.length,
      FlowRunnerStateStepCompleted(:final flow) => flow.steps.length,
      FlowRunnerStateFlowCompleted(:final flow) => flow.steps.length,
      FlowRunnerStateError(:final flow) => flow.steps.length,
      FlowRunnerStateIdle() => 0,
    };
    if (total == 0) return '';
    final current = (stepProgress! * total).round().clamp(1, total);
    return '$current/$total';
  }

  @override
  Widget build(BuildContext context) {
    final fg = foreground;
    return SizedBox(
      height: 44,
      child: Row(
        children: [
          SizedBox(
            width: _railWidth,
            child: _HudDragRail(
              color: fg.withValues(alpha: 0.75),
              onDragDelta: onDragDelta,
            ),
          ),
          Expanded(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.only(left: 6, right: 4),
                child: _HudLiveStatus(
                  state: state,
                  isRunning: isRunning,
                  stopSignal: stopSignal,
                  statusIcon: statusIcon,
                  batchBadge: batchBadge,
                  batchTally: batchTally,
                  hasBatchIssues: hasBatchIssues,
                  expanded: expanded,
                  foreground: fg,
                  detailLine: detailLine,
                  flowName: flowName,
                  progressText: _progressText,
                ),
              ),
            ),
          ),
          _HudActions(
            isRunning: isRunning,
            isFinished: isFinished,
            isError: isError,
            stopSignal: stopSignal,
            hitSize: _hitSize,
            onStop: onStop,
            onClose: onClose,
            onOpenFannyFlow: onOpenFannyFlow,
            onRerun: onRerun,
            onPause: onPause,
            onResume: onResume,
            onRetryStep: onRetryStep,
            onContinue: onContinue,
            canCopyFailure: canCopyFailure,
            onCopyFailure: onCopyFailure,
            inspecting: inspecting,
            narrowHeader: narrowHeader,
            onToggleInspect: onToggleInspect,
          ),
          const SizedBox(width: 4),
        ],
      ),
    );
  }
}

class _HudLiveStatus extends StatelessWidget {
  const _HudLiveStatus({
    required this.state,
    required this.isRunning,
    required this.stopSignal,
    required this.statusIcon,
    required this.batchBadge,
    required this.batchTally,
    required this.hasBatchIssues,
    required this.expanded,
    required this.foreground,
    required this.detailLine,
    required this.flowName,
    required this.progressText,
  });

  final FlowRunnerState state;
  final bool isRunning;
  final ValueNotifier<bool> stopSignal;
  final IconData statusIcon;
  final String? batchBadge;
  final String? batchTally;
  final bool hasBatchIssues;
  final bool expanded;
  final Color foreground;
  final _HudDetailLine detailLine;
  final String flowName;
  final String progressText;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: stopSignal,
      builder: (context, stopping, _) {
        return ValueListenableBuilder<bool>(
          valueListenable: UiDriver.isPaused,
          builder: (context, paused, _) {
            return ValueListenableBuilder<UiWaitProgress?>(
              valueListenable: UiDriver.waitProgress,
              builder: (context, wait, _) {
                return ValueListenableBuilder<UiFlowPace>(
                  valueListenable: UiFlowConfig.pace,
                  builder: (context, pace, _) {
                    final detail = detailLine(
                      state: state,
                      isRunning: isRunning,
                      stopping: stopping,
                      paused: paused,
                      wait: wait,
                      fast: pace == UiFlowPace.fast,
                    );
                    return LayoutBuilder(
                      builder: (context, constraints) {
                        final palette = FannyPalette.of(context);
                        return _body(
                          constraints.maxWidth,
                          detail,
                          warmAccent: palette.warm,
                        );
                      },
                    );
                  },
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _body(double maxWidth, String detail, {required Color warmAccent}) {
    final fg = foreground;
    final showBadge = batchBadge != null && maxWidth >= 160;
    final showChevron = maxWidth >= 72;
    final nameStyle = FannyStyles.captionStrong.copyWith(color: fg);
    final metaStyle = FannyStyles.caption.copyWith(
      color: fg.withValues(alpha: 0.78),
    );
    final line = [
      flowName,
      if (progressText.isNotEmpty) progressText,
      if (detail.isNotEmpty) detail,
      if (batchTally != null) batchTally!,
    ].join(' · ');

    return Row(
      children: [
        Icon(statusIcon, color: fg, size: 14),
        if (showBadge) ...[
          const SizedBox(width: 6),
          _BatchBadge(label: batchBadge!),
        ],
        const SizedBox(width: 6),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(text: flowName, style: nameStyle),
                if (progressText.isNotEmpty)
                  TextSpan(text: ' · $progressText', style: metaStyle),
                if (maxWidth >= 200)
                  TextSpan(text: ' · $detail', style: metaStyle),
                if (batchTally != null && maxWidth >= 240)
                  TextSpan(
                    text: ' · $batchTally',
                    style: metaStyle.copyWith(
                      color: hasBatchIssues
                          ? warmAccent
                          : fg.withValues(alpha: 0.72),
                    ),
                  ),
              ],
            ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            // Keep a plain fallback for tiny widths.
            semanticsLabel: line,
          ),
        ),
        if (showChevron)
          Icon(
            expanded ? Icons.expand_more : Icons.expand_less,
            color: fg.withValues(alpha: 0.85),
            size: 16,
          ),
      ],
    );
  }
}

class _HudDragRail extends StatelessWidget {
  const _HudDragRail({required this.color, required this.onDragDelta});

  final Color color;
  final ValueChanged<Offset> onDragDelta;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Drag',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onPanUpdate: (details) => onDragDelta(details.delta),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              right: BorderSide(color: color.withValues(alpha: 0.28)),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              return _Grip(color: color, height: constraints.maxHeight);
            },
          ),
        ),
      ),
    );
  }
}

class _Grip extends StatelessWidget {
  const _Grip({required this.color, required this.height});

  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    const rowExtent = 7.0;
    if (!height.isFinite || height < rowExtent) {
      return const SizedBox.shrink();
    }
    var rows = 5;
    if (height.isFinite && height > 0) {
      rows = ((height - 8) / rowExtent).floor();
      if (rows < 1) rows = 1;
      if (rows > 14) rows = 14;
      while (rows > 1 && rows * rowExtent > height) {
        rows--;
      }
    }
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        for (var i = 0; i < rows; i++)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                _GripDot(color: color),
                const SizedBox(width: 3),
                _GripDot(color: color),
              ],
            ),
          ),
      ],
    );
  }
}

class _GripDot extends StatelessWidget {
  const _GripDot({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      child: const SizedBox.square(dimension: 3),
    );
  }
}

class _BatchIssuesPanel extends StatelessWidget {
  const _BatchIssuesPanel({
    required this.issues,
    required this.maxHeight,
    required this.width,
  });

  final List<UiBatchIssue> issues;
  final double maxHeight;
  final double width;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final errors = issues.where((i) => !i.isBlocked).length;
    final blocked = issues.where((i) => i.isBlocked).length;
    final titleParts = <String>[];
    if (errors > 0) titleParts.add('$errors errors');
    if (blocked > 0) titleParts.add('$blocked blocked');
    final title = titleParts.join(' · ');

    return SizedBox(
      width: width,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.paper.withValues(alpha: 0.96),
            borderRadius: BorderRadius.circular(FannyPalette.radius),
            border: Border.all(color: colors.line),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(FannyPalette.radius),
            child: ListView.builder(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              shrinkWrap: true,
              itemCount: issues.length + 1,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Row(
                      children: [
                        Icon(
                          Icons.error_outline,
                          size: 16,
                          color: colors.warm,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FannyStyles.bodySmall.copyWith(
                              color: colors.warm,
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }
                final issue = issues[index - 1];
                final row = Padding(
                  padding: EdgeInsets.only(
                    bottom: index < issues.length ? 6 : 0,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${issue.flowName} · ${issue.stepName}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FannyStyles.bodySmall.copyWith(
                                color: colors.ink,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              issue.shortMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FannyStyles.bodySmall.copyWith(
                                color: colors.ink.withValues(alpha: 0.75),
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (issue.hasScreenshot) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.photo_outlined,
                          size: 14,
                          color: colors.warm.withValues(alpha: 0.9),
                        ),
                      ],
                    ],
                  ),
                );
                if (!issue.hasScreenshot) return row;
                return GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    final shot = issue.viewerScreenshot;
                    if (shot == null) return;
                    showStepScreenshotViewer(
                      context,
                      screenshot: shot,
                      targetRect: issue.targetRect,
                      title: '${issue.flowName} · ${issue.stepName}',
                    );
                  },
                  child: row,
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _BatchBadge extends StatelessWidget {
  const _BatchBadge({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    final fg = FannyPalette.of(context).overlayForeground;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(FannyPalette.radius),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: FannyStyles.bodySmall.copyWith(
            color: fg,
            fontWeight: FontWeight.w600,
            fontSize: 10,
          ),
        ),
      ),
    );
  }
}

class _HudActions extends StatelessWidget {
  const _HudActions({
    required this.isRunning,
    required this.isFinished,
    required this.isError,
    required this.stopSignal,
    required this.hitSize,
    required this.onStop,
    required this.onClose,
    required this.onOpenFannyFlow,
    required this.onPause,
    required this.onResume,
    required this.onRetryStep,
    required this.onContinue,
    required this.canCopyFailure,
    required this.onCopyFailure,
    required this.inspecting,
    required this.narrowHeader,
    required this.onToggleInspect,
    this.onRerun,
  });

  final bool isRunning;
  final bool isFinished;
  final bool isError;
  final ValueNotifier<bool> stopSignal;
  final double hitSize;
  final VoidCallback onStop;
  final VoidCallback onClose;
  final VoidCallback onOpenFannyFlow;
  final VoidCallback? onRerun;
  final VoidCallback onPause;
  final VoidCallback onResume;
  final VoidCallback onRetryStep;
  final VoidCallback onContinue;
  final bool canCopyFailure;
  final VoidCallback onCopyFailure;
  final bool inspecting;
  final bool narrowHeader;
  final VoidCallback onToggleInspect;

  Widget _wrap(List<Widget> buttons) {
    if (buttons.isEmpty) return const SizedBox.shrink();
    return SizedBox(
      height: hitSize,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        reverse: true,
        physics: const ClampingScrollPhysics(),
        child: Row(mainAxisSize: MainAxisSize.min, children: buttons),
      ),
    );
  }

  Widget _inspectButton({bool muted = false}) {
    return _HudIconButton(
      key: UiFlowHud.inspectToggleKey,
      size: hitSize,
      tooltip: inspecting ? 'Exit Inspect' : 'Inspect finders',
      onPressed: onToggleInspect,
      icon: inspecting
          ? Icons.filter_center_focus
          : Icons.filter_center_focus_outlined,
      muted: muted,
    );
  }

  @override
  Widget build(BuildContext context) {
    if (inspecting) {
      return _wrap([_inspectButton()]);
    }
    if (isRunning) {
      return ValueListenableBuilder<bool>(
        valueListenable: stopSignal,
        builder: (context, stopping, _) {
          return ValueListenableBuilder<bool>(
            valueListenable: UiDriver.isPaused,
            builder: (context, paused, _) {
              return ValueListenableBuilder<UiFlowPace>(
                valueListenable: UiFlowConfig.pace,
                builder: (context, pace, _) {
                  final isFast = pace == UiFlowPace.fast;
                  return ValueListenableBuilder<bool>(
                    valueListenable: UiFlowConfig.showGhostFinger,
                    builder: (context, ghostOn, _) {
                      // Narrow phones: Inspect stays first in the scroll
                      // row so the loupe is reachable without clutter.
                      return _wrap([
                        _inspectButton(muted: stopping),
                        if (!narrowHeader || paused) ...[
                          _HudIconButton(
                            size: hitSize,
                            tooltip: isFast
                                ? 'Pace: Fast (tap for Follow)'
                                : 'Pace: Follow (tap for Fast)',
                            onPressed: stopping
                                ? null
                                : () {
                                    UiFlowConfig.pace.value = isFast
                                        ? UiFlowPace.follow
                                        : UiFlowPace.fast;
                                  },
                            icon: isFast
                                ? Icons.speed
                                : Icons.directions_walk,
                            muted: stopping,
                          ),
                          if (!isFast)
                            _HudIconButton(
                              size: hitSize,
                              tooltip: ghostOn
                                  ? 'Ghost finger on (tap to hide)'
                                  : 'Ghost finger off (tap to show)',
                              onPressed: stopping
                                  ? null
                                  : () {
                                      UiFlowConfig.showGhostFinger.value =
                                          !ghostOn;
                                    },
                              icon: ghostOn
                                  ? Icons.back_hand_outlined
                                  : Icons.do_not_touch_outlined,
                              muted: stopping,
                            ),
                        ],
                        _HudIconButton(
                          size: hitSize,
                          tooltip: paused ? 'Resume' : 'Pause',
                          onPressed: stopping
                              ? null
                              : (paused ? onResume : onPause),
                          icon: paused
                              ? Icons.play_arrow_rounded
                              : Icons.pause_rounded,
                          muted: stopping,
                        ),
                        _HudIconButton(
                          size: hitSize,
                          tooltip: 'Stop',
                          onPressed: stopping ? null : onStop,
                          icon: Icons.stop_circle_outlined,
                          muted: stopping,
                        ),
                      ]);
                    },
                  );
                },
              );
            },
          );
        },
      );
    }
    if (isError) {
      return _wrap([
        _inspectButton(),
        _HudIconButton(
          size: hitSize,
          tooltip: 'Retry step',
          onPressed: onRetryStep,
          icon: Icons.refresh,
        ),
        if (canCopyFailure)
          _HudIconButton(
            size: hitSize,
            tooltip: 'Copy failure report',
            onPressed: onCopyFailure,
            icon: Icons.copy,
          ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'View results',
          onPressed: onOpenFannyFlow,
          icon: Icons.assessment_outlined,
        ),
        _HudMoreMenu(
          size: hitSize,
          onContinue: onContinue,
          onRerun: onRerun,
          onClose: onClose,
        ),
      ]);
    }
    if (isFinished) {
      return _wrap([
        _inspectButton(),
        if (onRerun != null)
          _HudIconButton(
            size: hitSize,
            tooltip: 'Rerun flow from Home',
            onPressed: onRerun,
            icon: Icons.replay,
          ),
        if (canCopyFailure)
          _HudIconButton(
            size: hitSize,
            tooltip: 'Copy failure report',
            onPressed: onCopyFailure,
            icon: Icons.copy,
          ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'View results',
          onPressed: onOpenFannyFlow,
          icon: Icons.assessment_outlined,
        ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'Close',
          onPressed: onClose,
          icon: Icons.close,
        ),
      ]);
    }
    return _wrap([_inspectButton()]);
  }
}

class _HudIconButton extends StatelessWidget {
  const _HudIconButton({
    super.key,
    required this.size,
    required this.tooltip,
    required this.onPressed,
    required this.icon,
    this.muted = false,
  });

  final double size;
  final String tooltip;
  final VoidCallback? onPressed;
  final IconData icon;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final side = size < 1 ? 1.0 : size;
    final fg = FannyPalette.of(context).overlayForeground;
    return IconButton(
      tooltip: tooltip,
      padding: EdgeInsets.zero,
      visualDensity: VisualDensity.compact,
      constraints: BoxConstraints.tightFor(width: side, height: side),
      style: IconButton.styleFrom(
        padding: EdgeInsets.zero,
        minimumSize: Size(side, side),
        fixedSize: Size(side, side),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      onPressed: onPressed,
      icon: Icon(icon, color: muted ? fg.withValues(alpha: 0.5) : fg, size: 16),
    );
  }
}

enum _HudMoreAction { continueFrom, rerun, close }

class _HudMoreMenu extends StatelessWidget {
  const _HudMoreMenu({
    required this.size,
    required this.onContinue,
    required this.onClose,
    this.onRerun,
  });

  final double size;
  final VoidCallback onContinue;
  final VoidCallback? onRerun;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final side = size < 1 ? 1.0 : size;
    return SizedBox(
      width: side,
      height: side,
      child: PopupMenuButton<_HudMoreAction>(
        tooltip: 'More actions',
        padding: EdgeInsets.zero,
        offset: const Offset(0, 36),
        onSelected: (action) {
          switch (action) {
            case _HudMoreAction.continueFrom:
              onContinue();
            case _HudMoreAction.rerun:
              onRerun?.call();
            case _HudMoreAction.close:
              onClose();
          }
        },
        itemBuilder: (context) => [
          const PopupMenuItem(
            value: _HudMoreAction.continueFrom,
            child: Text('Continue'),
          ),
          if (onRerun != null)
            const PopupMenuItem(
              value: _HudMoreAction.rerun,
              child: Text('Rerun'),
            ),
          const PopupMenuItem(
            value: _HudMoreAction.close,
            child: Text('Close'),
          ),
        ],
        child: Icon(
          Icons.more_horiz,
          color: FannyPalette.of(context).overlayForeground,
          size: 16,
        ),
      ),
    );
  }
}

class _HudProgressBar extends StatelessWidget {
  const _HudProgressBar({required this.value});

  final double value;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final clamped = value.clamp(0.0, 1.0);
    return SizedBox(
      height: 2,
      child: Stack(
        fit: StackFit.expand,
        children: [
          const ColoredBox(color: Color(0x33FFFFFF)),
          FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: clamped,
            child: ColoredBox(color: colors.highlight),
          ),
        ],
      ),
    );
  }
}

/// Compact Follow-pace step line inside the collapsed HUD card.
class _HudLiveCaption extends StatelessWidget {
  const _HudLiveCaption({
    required this.text,
    required this.foreground,
  });

  final String text;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      key: UiFlowHud.liveCaptionKey,
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(
            color: foreground.withValues(alpha: 0.12),
          ),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 12, 7),
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text(
            text,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: FannyStyles.captionStrong.copyWith(
              color: foreground.withValues(alpha: 0.88),
              height: 1.25,
              decoration: TextDecoration.none,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepsPanel extends StatelessWidget {
  const _StepsPanel({
    required this.flow,
    required this.state,
    required this.maxHeight,
    required this.width,
    required this.surfaceAlpha,
    required this.cubit,
    required this.onRerunFrom,
    this.onSessionFlowChanged,
  });

  final FlowDefinition flow;
  final FlowRunnerState state;
  final double maxHeight;
  final double width;
  final double surfaceAlpha;
  final FlowRunnerCubit cubit;
  final ValueChanged<int>? onRerunFrom;
  final ValueChanged<FlowDefinition>? onSessionFlowChanged;

  Future<void> _applyRepair(
    BuildContext context,
    int stepIndex, {
    required bool rerun,
  }) async {
    final result = StepPresentation.resolveResult(
      stepIndex: stepIndex,
      state: state,
    );
    if (result == null || result.selectorRepair == null) {
      showFannyNotice(context, title: 'No selector repair on this step');
      return;
    }
    final applied = SelectorRepairSession.apply(
      displayFlow: flow,
      stepIndex: stepIndex,
      result: result,
    );
    if (!applied.ok || applied.displayFlow == null) {
      showFannyNotice(
        context,
        title: applied.message ?? 'Could not apply repair',
      );
      return;
    }
    final patched = applied.displayFlow!;
    cubit.adoptSessionFlow(patched);
    onSessionFlowChanged?.call(patched);
    if (context.mounted) {
      showFannyNotice(
        context,
        title: applied.message ?? 'Repair applied for this session',
      );
    }
    if (!rerun) return;
    final startIndex = applied.rerunIndex ?? stepIndex;
    await cubit.rerunFrom(startIndex);
  }

  Future<void> _openStepDetail(BuildContext context, int index) async {
    if (index < 0 || index >= flow.steps.length) return;
    final height = MediaQuery.sizeOf(context).height * 0.7;
    final canRepair = onRerunFrom != null;
    await showFannySheet<void>(
      context: context,
      body: SizedBox(
        height: height,
        child: FlowStepDetailPanel(
          step: flow.steps[index],
          stepIndex: index,
          state: state,
          onRerunFrom: onRerunFrom == null
              ? null
              : (stepIndex) {
                  Navigator.of(context).maybePop();
                  onRerunFrom!(stepIndex);
                },
          onApplySelectorRepair: !canRepair
              ? null
              : (stepIndex) => _applyRepair(
                  context,
                  stepIndex,
                  rerun: false,
                ),
          onApplySelectorRepairAndRerun: !canRepair
              ? null
              : (stepIndex) async {
                  Navigator.of(context).maybePop();
                  await _applyRepair(context, stepIndex, rerun: true);
                },
          onClose: () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return SizedBox(
      width: width,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.paper.withValues(alpha: surfaceAlpha),
            borderRadius: BorderRadius.circular(FannyPalette.radius),
            border: Border.all(color: colors.line),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(FannyPalette.radius),
            child: FlowStepList(
              flow: flow,
              state: state,
              dense: true,
              padding: const EdgeInsets.symmetric(vertical: 4),
              onStepSelected: (index) => _openStepDetail(context, index),
            ),
          ),
        ),
      ),
    );
  }
}

/// Full-screen ignore layer with a live highlight ring (pointer pass-through).
class UiFlowHighlightOverlay extends StatefulWidget {
  const UiFlowHighlightOverlay({
    super.key,
    required this.rectGetter,
    required this.leadIn,
    required this.fadeOut,
    required this.dismissing,
  });

  /// Global rect of the target; re-read every frame. Null hides the ring.
  final Rect? Function() rectGetter;
  final Duration leadIn;
  final Duration fadeOut;

  /// When true, the ring fades out then the entry can be removed.
  final ValueNotifier<bool> dismissing;

  @override
  State<UiFlowHighlightOverlay> createState() => _UiFlowHighlightOverlayState();
}

class _UiFlowHighlightOverlayState extends State<UiFlowHighlightOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _opacity;
  late final Animation<double> _scale;
  var _followScheduled = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.leadIn);
    _opacity = CurvedAnimation(parent: _controller, curve: Curves.easeOut);
    _scale = Tween<double>(
      begin: 1.04,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOut));
    _controller.forward();
    widget.dismissing.addListener(_onDismissingChanged);
    _scheduleFollow();
  }

  @override
  void didUpdateWidget(covariant UiFlowHighlightOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dismissing != widget.dismissing) {
      oldWidget.dismissing.removeListener(_onDismissingChanged);
      widget.dismissing.addListener(_onDismissingChanged);
    }
  }

  @override
  void dispose() {
    widget.dismissing.removeListener(_onDismissingChanged);
    _followScheduled = false;
    _controller.dispose();
    super.dispose();
  }

  void _onDismissingChanged() {
    if (!widget.dismissing.value || !mounted) return;
    _controller.duration = widget.fadeOut;
    _controller.reverse();
  }

  void _scheduleFollow() {
    if (_followScheduled) return;
    _followScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback(_onFollowFrame);
  }

  void _onFollowFrame(Duration _) {
    if (!mounted) {
      _followScheduled = false;
      return;
    }
    setState(() {});
    if (widget.dismissing.value && _controller.isDismissed) {
      _followScheduled = false;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback(_onFollowFrame);
  }

  Rect? _localRect() {
    final global = widget.rectGetter();
    if (global == null) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return global;
    final topLeft = box.globalToLocal(global.topLeft);
    final bottomRight = box.globalToLocal(global.bottomRight);
    return Rect.fromPoints(topLeft, bottomRight);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final rect = _localRect();
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (rect == null) return const SizedBox.shrink();
          return Stack(
            children: [
              Positioned(
                left: rect.left - 4,
                top: rect.top - 4,
                width: rect.width + 8,
                height: rect.height + 8,
                child: Opacity(
                  opacity: _opacity.value.clamp(0.0, 1.0),
                  child: Transform.scale(
                    scale: _scale.value,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(
                          FannyPalette.radiusCompact + 1,
                        ),
                        border: Border.all(
                          color: colors.paper.withValues(alpha: 0.92),
                          width: 2.5,
                        ),
                      ),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(
                            FannyPalette.radiusCompact,
                          ),
                          border: Border.all(
                            color: colors.highlight,
                            width: 2,
                          ),
                          color: colors.highlight.withValues(alpha: 0.08),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
