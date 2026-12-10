import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_cubit.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/flow_failure_report.dart';
import 'package:fanny/src/ui/flow_junit_report.dart';
import 'package:fanny/src/ui/flow_run_report.dart';
import 'package:fanny/src/ui/step_presentation.dart';
import 'package:fanny/src/ui/ui_batch_issue.dart';

class UiFlowHud extends StatefulWidget {
  const UiFlowHud({
    super.key,
    required this.cubit,
    required this.flow,
    required this.onStop,
    required this.onClose,
    required this.onOpenFannyFlow,
    this.onRerun,
    this.initialOrigin,
    this.onOriginChanged,
    this.batchIndex,
    this.batchTotal,
    this.batchPassed,
    this.batchIssues = const [],
  });

  final FlowRunnerCubit cubit;
  final FlowDefinition flow;
  final VoidCallback onStop;
  final VoidCallback onClose;
  final VoidCallback onOpenFannyFlow;
  final Future<void> Function()? onRerun;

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

  final _chipKey = GlobalKey();
  late Offset? _topLeft = widget.initialOrigin;
  Size _chipSize = const Size(280, 72);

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

  /// Steps list height that still leaves the bar (and filmstrip) on screen.
  double _panelMaxHeight(Size screen, EdgeInsets padding, Offset origin) {
    // Title row plus the control bar (actions can wrap to a second line).
    const barReserve = 210.0;
    const filmstripReserve = 80.0;
    const issuesReserve = 148.0;
    var reserved = barReserve + filmstripReserve + 8;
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

  Offset _clamp(Offset origin, Size screen, EdgeInsets padding) {
    final minX = padding.left + _edgeInset;
    final minY = padding.top + _edgeInset;
    final maxX = screen.width - padding.right - _chipSize.width - _edgeInset;
    final maxY = screen.height - padding.bottom - _chipSize.height - _edgeInset;
    return Offset(
      origin.dx.clamp(minX, maxX < minX ? minX : maxX),
      origin.dy.clamp(minY, maxY < minY ? minY : maxY),
    );
  }

  void _setOrigin(Offset origin) {
    _topLeft = origin;
    widget.onOriginChanged?.call(origin);
  }

  void _syncChipLayout(Size screen, EdgeInsets padding) {
    final box = _chipKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final size = box.size;
    final needsPlace = _topLeft == null;
    final sizeChanged = size != _chipSize;
    if (!needsPlace && !sizeChanged) return;
    setState(() {
      final previousHeight = _chipSize.height;
      final keepBottom = _hasMeasuredSize && _topLeft != null;
      _chipSize = size;
      _hasMeasuredSize = true;
      var current = _topLeft ?? _defaultOrigin(screen, padding, size.width);
      if (keepBottom) {
        current = Offset(
          current.dx,
          current.dy - (size.height - previousHeight),
        );
      }
      _setOrigin(_clamp(current, screen, padding));
    });
  }

  void _onDragDelta(Offset delta) {
    final media = MediaQuery.of(context);
    final current =
        _topLeft ??
        _defaultOrigin(media.size, media.padding, _cardWidth(media.size));
    setState(() {
      _setOrigin(_clamp(current + delta, media.size, media.padding));
    });
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final screen = media.size;
    final padding = media.padding;
    final compact = _isCompact(screen);
    final width = _cardWidth(screen);
    final origin = _topLeft ?? _defaultOrigin(screen, padding, width);
    final bottom = screen.height - origin.dy - _chipSize.height;
    final maxHud = _maxHudHeight(screen, padding, origin);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _syncChipLayout(screen, padding);
    });

    // Own Stack so Positioned does not need the overlay theater. The
    // isolate shell sits above this entry and would block stack parent
    // data if Positioned were the OverlayEntry root. `bottom` keeps the
    // control bar put when the steps panel opens: the column grows
    // upward.
    return Stack(
      fit: StackFit.expand,
      children: [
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
                    _syncChipLayout(screen, padding);
                  });
                  return true;
                },
                child: SizeChangedLayoutNotifier(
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
                              batchIndex: widget.batchIndex,
                              batchTotal: widget.batchTotal,
                              batchPassed: widget.batchPassed,
                              batchIssues: widget.batchIssues,
                              cardWidth: width,
                              panelMaxHeight: _panelMaxHeight(
                                screen,
                                padding,
                                origin,
                              ),
                              surfaceAlpha: UiFlowConfig.hudOpacity,
                              startExpanded: !compact,
                              onDragDelta: _onDragDelta,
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
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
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
    this.onRerun,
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
  final int? batchIndex;
  final int? batchTotal;
  final int? batchPassed;
  final List<UiBatchIssue> batchIssues;
  final double cardWidth;
  final double panelMaxHeight;
  final double surfaceAlpha;
  final bool startExpanded;
  final ValueChanged<Offset> onDragDelta;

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

    return FannyThemeBuilder(
      builder: (context, preset) {
        final isTerminal = preset == FannyThemePreset.terminal;
        final surface = FannyPalette.overlaySurface.withValues(
          alpha: widget.surfaceAlpha,
        );
        final fg = FannyPalette.overlayForeground;
        final radius = isTerminal ? FannyTheme.radius : 16.0;
        final border = Border.all(
          color: isTerminal ? FannyPalette.line : fg.withValues(alpha: 0.22),
        );

        return SizedBox(
          width: width,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_expanded) ...[
                if (hasBatchIssues) ...[
                  _BatchIssuesPanel(
                    issues: widget.batchIssues,
                    maxHeight: _issuesMaxHeight,
                    width: width,
                  ),
                  const SizedBox(height: 8),
                ],
                _StepsPanel(
                  flow: displayFlow,
                  state: state,
                  maxHeight: widget.panelMaxHeight,
                  width: width,
                  surfaceAlpha: widget.surfaceAlpha,
                ),
                _Filmstrip(
                  flow: displayFlow,
                  state: state,
                  width: width,
                  surfaceAlpha: widget.surfaceAlpha,
                ),
                const SizedBox(height: 8),
              ],
              DecoratedBox(
                decoration: BoxDecoration(
                  color: surface,
                  borderRadius: BorderRadius.circular(radius),
                  border: border,
                  boxShadow: isTerminal
                      ? null
                      : [
                          BoxShadow(
                            color: FannyPalette.ink.withValues(alpha: 0.18),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: _HudBar(
                    flowName: displayFlow.name,
                    foreground: fg,
                    isTerminal: isTerminal,
                    expanded: _expanded,
                    onToggle: _toggleExpanded,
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
                    onRetryStep: () => widget.cubit.retryFailedStep(),
                    onContinue: () => widget.cubit.continueAfterFailure(),
                    canCopyFailure:
                        FlowFailureReport.forRun(displayFlow, state) != null,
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
                    onCopyRunReport: () {
                      final report = FlowRunReport.forRun(displayFlow, state);
                      if (report == null) return;
                      copyStepClipboard(context, report, 'Run report copied');
                    },
                    onCopyJunit: () {
                      final report = FlowJunitReport.forRun(displayFlow, state);
                      if (report == null) return;
                      copyStepClipboard(context, report, 'JUnit report copied');
                    },
                  ),
                ),
              ),
            ],
          ),
        );
      },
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
      FlowRunnerStateError() => Icons.error_outline,
      FlowRunnerStateFlowCompleted() => Icons.check_circle_outline,
      FlowRunnerStateIdle() => Icons.pause_circle_outline,
      _ => Icons.play_circle_outline,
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

/// Title on its own row, controls underneath, drag rail at full height.
class _HudBar extends StatelessWidget {
  const _HudBar({
    required this.flowName,
    required this.foreground,
    required this.isTerminal,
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
    required this.onCopyRunReport,
    required this.onCopyJunit,
  });

  static const _railWidth = 36.0;

  final String flowName;
  final Color foreground;
  final bool isTerminal;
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
  final VoidCallback onCopyRunReport;
  final VoidCallback onCopyJunit;

  static double _hitFor(double maxWidth) {
    const preferred = 40.0;
    if (!maxWidth.isFinite || maxWidth >= preferred) return preferred;
    if (maxWidth < 1) return 1;
    return maxWidth;
  }

  @override
  Widget build(BuildContext context) {
    final fg = foreground;
    return Stack(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(_railWidth + 8, 10, 8, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onToggle,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      flowName,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: FannyStyles.bodyMedium.copyWith(
                        color: fg,
                        fontWeight: FontWeight.w600,
                        height: 1.25,
                      ),
                    ),
                    const SizedBox(height: 8),
                    ColoredBox(
                      color: fg.withValues(alpha: 0.16),
                      child: const SizedBox(height: 1),
                    ),
                    const SizedBox(height: 8),
                    _HudLiveStatus(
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
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 2),
              LayoutBuilder(
                builder: (context, constraints) {
                  return _HudActions(
                    isRunning: isRunning,
                    isFinished: isFinished,
                    isError: isError,
                    stopSignal: stopSignal,
                    hitSize: _hitFor(constraints.maxWidth),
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
                    onCopyRunReport: onCopyRunReport,
                    onCopyJunit: onCopyJunit,
                  );
                },
              ),
              if (stepProgress != null) ...[
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(2),
                  child: LinearProgressIndicator(
                    value: stepProgress,
                    minHeight: isTerminal ? 2 : 3,
                    backgroundColor: fg.withValues(alpha: 0.24),
                    color: isTerminal ? FannyPalette.blue : fg,
                  ),
                ),
              ],
            ],
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: _railWidth,
          child: _HudDragRail(
            color: fg.withValues(alpha: 0.8),
            onDragDelta: onDragDelta,
          ),
        ),
      ],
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
                        return _body(constraints.maxWidth, detail);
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

  Widget _body(double maxWidth, String detail) {
    final fg = foreground;
    // Drop the badge and chevron before the row can overflow.
    final showBadge = batchBadge != null && maxWidth >= 168;
    final showChevron = maxWidth >= 96;
    final detailStyle = FannyStyles.bodySmall.copyWith(
      color: fg.withValues(alpha: 0.92),
      fontWeight: FontWeight.w500,
      fontSize: 11,
    );
    if (!maxWidth.isFinite || maxWidth < 48) {
      return Text(
        detail,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: detailStyle,
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(statusIcon, color: fg, size: 16),
            if (showBadge) ...[
              const SizedBox(width: 6),
              _BatchBadge(label: batchBadge!),
            ],
            const SizedBox(width: 6),
            Expanded(
              child: Text(
                detail,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: detailStyle,
              ),
            ),
            if (showChevron)
              Icon(
                expanded ? Icons.expand_more : Icons.expand_less,
                color: fg.withValues(alpha: 0.85),
                size: 18,
              ),
          ],
        ),
        if (batchTally != null) ...[
          const SizedBox(height: 4),
          Text(
            batchTally!,
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: FannyStyles.bodySmall.copyWith(
              color: hasBatchIssues
                  ? FannyPalette.warm
                  : fg.withValues(alpha: 0.72),
              fontWeight: hasBatchIssues ? FontWeight.w600 : FontWeight.w400,
              fontSize: 10,
            ),
          ),
        ],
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
            color: FannyPalette.warmSoft,
            borderRadius: BorderRadius.circular(
              FannyTheme.isTerminal ? FannyTheme.radius : 16,
            ),
            border: Border.all(color: FannyPalette.warm.withValues(alpha: 0.5)),
            boxShadow: FannyTheme.useElevation
                ? [
                    BoxShadow(
                      color: FannyPalette.ink.withValues(alpha: 0.12),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              FannyTheme.isTerminal ? FannyTheme.radius : 16,
            ),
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
                          color: FannyPalette.warm,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FannyStyles.bodySmall.copyWith(
                              color: FannyPalette.warm,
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
                                color: FannyPalette.ink,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                            Text(
                              issue.shortMessage,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: FannyStyles.bodySmall.copyWith(
                                color: FannyPalette.ink.withValues(alpha: 0.75),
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
                          color: FannyPalette.warm.withValues(alpha: 0.9),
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
    final fg = FannyPalette.overlayForeground;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: fg.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(FannyTheme.radius),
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
    required this.onCopyRunReport,
    required this.onCopyJunit,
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
  final VoidCallback onCopyRunReport;
  final VoidCallback onCopyJunit;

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

  @override
  Widget build(BuildContext context) {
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
                  return _wrap([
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
                      icon: isFast ? Icons.speed : Icons.directions_walk,
                      muted: stopping,
                    ),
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
    }
    if (isError) {
      return _wrap([
        _HudIconButton(
          size: hitSize,
          tooltip: 'Retry step',
          onPressed: onRetryStep,
          icon: Icons.refresh,
        ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'Continue from here',
          onPressed: onContinue,
          icon: Icons.skip_next,
        ),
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
          tooltip: 'Copy run report',
          onPressed: onCopyRunReport,
          icon: Icons.data_object,
        ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'Copy JUnit',
          onPressed: onCopyJunit,
          icon: Icons.assignment,
        ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'Open Fanny Flow',
          onPressed: onOpenFannyFlow,
          icon: Icons.open_in_new,
        ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'Close',
          onPressed: onClose,
          icon: Icons.close,
        ),
      ]);
    }
    if (isFinished) {
      return _wrap([
        if (onRerun != null)
          _HudIconButton(
            size: hitSize,
            tooltip: 'Rerun flow from Home',
            onPressed: onRerun,
            icon: Icons.replay,
          ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'Copy run report',
          onPressed: onCopyRunReport,
          icon: Icons.data_object,
        ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'Copy JUnit',
          onPressed: onCopyJunit,
          icon: Icons.assignment,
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
          tooltip: 'Open Fanny Flow',
          onPressed: onOpenFannyFlow,
          icon: Icons.open_in_new,
        ),
        _HudIconButton(
          size: hitSize,
          tooltip: 'Close',
          onPressed: onClose,
          icon: Icons.close,
        ),
      ]);
    }
    return const SizedBox.shrink();
  }
}

class _HudIconButton extends StatelessWidget {
  const _HudIconButton({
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
    final fg = FannyPalette.overlayForeground;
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
      icon: Icon(
        icon,
        color: muted ? fg.withValues(alpha: 0.5) : fg,
        size: side < 32 ? 16 : 20,
      ),
    );
  }
}

class _Filmstrip extends StatelessWidget {
  const _Filmstrip({
    required this.flow,
    required this.state,
    required this.width,
    required this.surfaceAlpha,
  });

  final FlowDefinition flow;
  final FlowRunnerState state;
  final double width;
  final double surfaceAlpha;

  @override
  Widget build(BuildContext context) {
    final frames = <({int index, String name, StepResult result})>[];
    for (var i = 0; i < flow.steps.length; i++) {
      final result = StepPresentation.resolveResult(stepIndex: i, state: state);
      if (result?.screenshot == null || result!.screenshot!.isEmpty) continue;
      frames.add((index: i, name: flow.steps[i].name, result: result));
    }
    if (frames.isEmpty) return const SizedBox.shrink();

    return Padding(
      padding: const EdgeInsets.only(top: 8),
      child: SizedBox(
        width: width,
        height: 72,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: FannyTheme.isTerminal
                ? FannyPalette.surface.withValues(alpha: surfaceAlpha)
                : FannyPalette.paper.withValues(alpha: surfaceAlpha),
            borderRadius: BorderRadius.circular(
              FannyTheme.isTerminal ? FannyTheme.radius : 12,
            ),
            border: Border.all(
              color: FannyTheme.isTerminal
                  ? FannyPalette.line
                  : FannyPalette.ink.withValues(alpha: 0.12),
            ),
          ),
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
            itemCount: frames.length,
            separatorBuilder: (_, __) => const SizedBox(width: 8),
            itemBuilder: (context, i) {
              final frame = frames[i];
              return Tooltip(
                message: '${frame.index + 1}. ${frame.name}',
                child: StepFailScreenshotThumb(
                  screenshot: frame.result.screenshot!,
                  targetRect: frame.result.targetRect,
                  maxWidth: 96,
                  title: '${frame.index + 1}. ${frame.name}',
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _StepsPanel extends StatefulWidget {
  const _StepsPanel({
    required this.flow,
    required this.state,
    required this.maxHeight,
    required this.width,
    required this.surfaceAlpha,
  });

  final FlowDefinition flow;
  final FlowRunnerState state;
  final double maxHeight;
  final double width;
  final double surfaceAlpha;

  @override
  State<_StepsPanel> createState() => _StepsPanelState();
}

class _StepsPanelState extends State<_StepsPanel> {
  static const _itemExtent = 32.0;
  static const _listPadding = 8.0;

  final ScrollController _controller = ScrollController();
  int? _scrolledIndex;
  int _scrollAttempts = 0;

  @override
  void initState() {
    super.initState();
    _scheduleScroll();
  }

  @override
  void didUpdateWidget(_StepsPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flow.id != widget.flow.id) {
      _scrolledIndex = null;
    }
    if (_focusIndex() != _scrolledIndex) _scheduleScroll();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  int? _focusIndex() {
    final steps = widget.flow.steps;
    if (steps.isEmpty) return null;
    final index = switch (widget.state) {
      FlowRunnerStateRunning(:final currentStepIndex) => currentStepIndex,
      FlowRunnerStateStepCompleted(:final completedStepIndex) =>
        completedStepIndex,
      FlowRunnerStateError(:final failedStepIndex) => failedStepIndex,
      FlowRunnerStateFlowCompleted() => steps.length - 1,
      FlowRunnerStateIdle() => 0,
    };
    return index.clamp(0, steps.length - 1);
  }

  void _scheduleScroll() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _scrollToFocus();
    });
  }

  void _scrollToFocus() {
    final index = _focusIndex();
    if (index == null || index == _scrolledIndex) return;
    final ready =
        _controller.hasClients && _controller.position.hasContentDimensions;
    if (!ready) {
      if (_scrollAttempts > 8) return;
      _scrollAttempts++;
      _scheduleScroll();
      return;
    }
    _scrollAttempts = 0;
    final position = _controller.position;
    final itemStart = _listPadding + index * _itemExtent;
    final raw = itemStart - (position.viewportDimension - _itemExtent) / 2;
    final target = raw
        .clamp(position.minScrollExtent, position.maxScrollExtent)
        .toDouble();
    _scrolledIndex = index;
    if ((position.pixels - target).abs() < 1) return;
    _controller.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final flow = widget.flow;
    final state = widget.state;
    return SizedBox(
      width: widget.width,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: widget.maxHeight),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: FannyTheme.isTerminal
                ? FannyPalette.surface.withValues(alpha: widget.surfaceAlpha)
                : FannyPalette.paper.withValues(alpha: widget.surfaceAlpha),
            borderRadius: BorderRadius.circular(
              FannyTheme.isTerminal ? FannyTheme.radius : 16,
            ),
            border: Border.all(
              color: FannyTheme.isTerminal
                  ? FannyPalette.line
                  : FannyPalette.ink.withValues(alpha: 0.12),
            ),
            boxShadow: FannyTheme.useElevation
                ? [
                    BoxShadow(
                      color: FannyPalette.ink.withValues(alpha: 0.12),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ]
                : null,
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              FannyTheme.isTerminal ? FannyTheme.radius : 16,
            ),
            child: ListView.builder(
              controller: _controller,
              primary: false,
              padding: const EdgeInsets.symmetric(vertical: _listPadding),
              shrinkWrap: true,
              itemExtent: _itemExtent,
              itemCount: flow.steps.length,
              itemBuilder: (context, index) {
                final step = flow.steps[index];
                final result = StepPresentation.resolveResult(
                  stepIndex: index,
                  state: state,
                );
                final status = StepPresentation.resolveStatus(
                  stepIndex: index,
                  state: state,
                  result: result,
                );
                final isCurrent = status == StepPresentationStatus.running;
                final prevGroup = index > 0
                    ? flow.steps[index - 1].group
                    : null;
                final showGroup =
                    step.group != null &&
                    step.group!.isNotEmpty &&
                    step.group != prevGroup;
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Row(
                    children: [
                      StepStatusIcon(status: status),
                      const SizedBox(width: 8),
                      Expanded(
                        child: showGroup
                            ? Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${step.group} · ',
                                      style: FannyStyles.bodySmall.copyWith(
                                        color: FannyPalette.muted,
                                        fontWeight: FontWeight.w400,
                                      ),
                                    ),
                                    TextSpan(
                                      text: step.name,
                                      style: FannyStyles.bodySmall.copyWith(
                                        color: FannyPalette.ink,
                                        fontWeight: isCurrent
                                            ? FontWeight.w600
                                            : FontWeight.w400,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : Text(
                                step.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: FannyStyles.bodySmall.copyWith(
                                  color: FannyPalette.ink,
                                  fontWeight: isCurrent
                                      ? FontWeight.w600
                                      : FontWeight.w400,
                                ),
                              ),
                      ),
                      Text(
                        '${index + 1}',
                        style: FannyStyles.bodySmall.copyWith(
                          color: FannyPalette.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                );
              },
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
                        border: Border.all(color: FannyPalette.blue, width: 2),
                        borderRadius: BorderRadius.circular(10),
                        color: FannyPalette.blue.withValues(alpha: 0.08),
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
