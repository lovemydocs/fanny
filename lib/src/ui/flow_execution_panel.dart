import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/flow_failure_report.dart';
import 'package:fanny/src/ui/flow_step_canvas.dart';
import 'package:fanny/src/ui/flow_step_detail_panel.dart';
import 'package:fanny/src/ui/step_presentation.dart';

class FlowExecutionPanel extends StatefulWidget {
  final FlowDefinition flow;
  final FlowRunnerState state;
  final VoidCallback? onRun;
  final VoidCallback? onStop;
  final ValueChanged<int>? onRerunFrom;
  final bool isRunning;
  final int? runAllCurrentIndex;
  final int? runAllTotal;
  final bool compact;
  final VoidCallback? onBack;

  const FlowExecutionPanel({
    super.key,
    required this.flow,
    required this.state,
    this.onRun,
    this.onStop,
    this.onRerunFrom,
    this.isRunning = false,
    this.runAllCurrentIndex,
    this.runAllTotal,
    this.compact = false,
    this.onBack,
  });

  @override
  State<FlowExecutionPanel> createState() => _FlowExecutionPanelState();
}

class _FlowExecutionPanelState extends State<FlowExecutionPanel> {
  int? _selectedStepIndex;
  bool _detailSheetOpen = false;

  @override
  void initState() {
    super.initState();
    final attention = _attentionStepIndex(widget.state);
    _selectedStepIndex = attention;
    if (widget.compact && attention != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _presentCompactDetailSheet(attention);
      });
    }
  }

  @override
  void didUpdateWidget(covariant FlowExecutionPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flow.id != widget.flow.id) {
      _selectedStepIndex = null;
      return;
    }
    if (_selectedStepIndex != null &&
        _selectedStepIndex! >= widget.flow.steps.length) {
      _selectedStepIndex = null;
    }

    final attention = _attentionStepIndex(widget.state);
    final previousAttention = _attentionStepIndex(oldWidget.state);
    if (attention != null &&
        attention != previousAttention &&
        (widget.state is FlowRunnerStateFlowCompleted ||
            widget.state is FlowRunnerStateError)) {
      _selectedStepIndex = attention;
      if (widget.compact) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _presentCompactDetailSheet(attention);
        });
      }
    }
  }

  void _onStepSelected(int index) {
    if (!widget.compact) {
      setState(() {
        _selectedStepIndex = _selectedStepIndex == index ? null : index;
      });
      return;
    }

    if (_detailSheetOpen && _selectedStepIndex == index) {
      Navigator.of(context).maybePop();
      return;
    }

    setState(() => _selectedStepIndex = index);
    _presentCompactDetailSheet(index);
  }

  Future<void> _presentCompactDetailSheet(int index) async {
    if (!mounted) return;
    if (index < 0 || index >= widget.flow.steps.length) return;

    if (_detailSheetOpen) {
      Navigator.of(context).maybePop();
      await Future<void>.delayed(Duration.zero);
      if (!mounted) return;
    }

    _detailSheetOpen = true;
    final height = MediaQuery.sizeOf(context).height * 0.75;

    await showFannySheet<void>(
      context: context,
      body: SizedBox(
        height: height,
        child: FlowStepDetailPanel(
          step: widget.flow.steps[index],
          stepIndex: index,
          state: widget.state,
          onRerunFrom: widget.isRunning || widget.onRerunFrom == null
              ? null
              : (stepIndex) {
                  Navigator.of(context).maybePop();
                  widget.onRerunFrom!(stepIndex);
                },
          onClose: () => Navigator.of(context).maybePop(),
        ),
      ),
      onClose: () {
        _detailSheetOpen = false;
        if (!mounted) return;
        setState(() => _selectedStepIndex = null);
      },
    );
  }

  int? _attentionStepIndex(FlowRunnerState state) {
    return switch (state) {
      FlowRunnerStateError(:final failedStepIndex) => failedStepIndex,
      FlowRunnerStateFlowCompleted(:final completedSteps) =>
        _lastFailedOrBlocked(completedSteps),
      _ => null,
    };
  }

  int? _lastFailedOrBlocked(List<StepResult> steps) {
    for (var i = steps.length - 1; i >= 0; i--) {
      final outcome = steps[i].outcome;
      if (outcome == StepOutcome.failed || outcome == StepOutcome.blocked) {
        return i;
      }
    }
    return null;
  }

  List<String> get _allCurlCommands {
    final steps = switch (widget.state) {
      FlowRunnerStateRunning(completedSteps: final s) => s,
      FlowRunnerStateStepCompleted(completedSteps: final s) => s,
      FlowRunnerStateFlowCompleted(completedSteps: final s) => s,
      FlowRunnerStateError(completedSteps: final s) => s,
      FlowRunnerStateIdle() => const <StepResult>[],
    };
    return [for (final step in steps) ...step.curlCommands];
  }

  @override
  Widget build(BuildContext context) {
    final curls = _allCurlCommands;
    final selectedIndex = _selectedStepIndex;
    final showDetail =
        !widget.compact &&
        selectedIndex != null &&
        selectedIndex >= 0 &&
        selectedIndex < widget.flow.steps.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _Header(
          flow: widget.flow,
          state: widget.state,
          onRun: widget.onRun,
          onStop: widget.onStop,
          isRunning: widget.isRunning,
          curlCommands: curls,
          runAllTotal: widget.runAllTotal,
          onBack: widget.compact ? widget.onBack : null,
        ),
        const Divider(height: 1),
        Expanded(
          child: widget.compact
              ? FlowStepCanvas(
                  flow: widget.flow,
                  state: widget.state,
                  selectedStepIndex: selectedIndex,
                  compact: true,
                  onStepSelected: _onStepSelected,
                )
              : Row(
                  children: [
                    Expanded(
                      flex: showDetail ? 58 : 100,
                      child: FlowStepCanvas(
                        flow: widget.flow,
                        state: widget.state,
                        selectedStepIndex: selectedIndex,
                        onStepSelected: _onStepSelected,
                      ),
                    ),
                    if (showDetail) ...[
                      const VerticalDivider(width: 1, thickness: 1),
                      Expanded(
                        flex: 42,
                        child: FlowStepDetailPanel(
                          step: widget.flow.steps[selectedIndex],
                          stepIndex: selectedIndex,
                          state: widget.state,
                          onRerunFrom: widget.isRunning
                              ? null
                              : widget.onRerunFrom,
                          onClose: () =>
                              setState(() => _selectedStepIndex = null),
                        ),
                      ),
                    ],
                  ],
                ),
        ),
        const Divider(height: 1),
        _Footer(
          state: widget.state,
          flowName: widget.flow.name,
          runAllCurrentIndex: widget.runAllCurrentIndex,
          runAllTotal: widget.runAllTotal,
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  final FlowDefinition flow;
  final FlowRunnerState state;
  final VoidCallback? onRun;
  final VoidCallback? onStop;
  final bool isRunning;
  final List<String> curlCommands;
  final int? runAllTotal;
  final VoidCallback? onBack;

  const _Header({
    required this.flow,
    required this.state,
    required this.onRun,
    required this.onStop,
    required this.isRunning,
    required this.curlCommands,
    required this.runAllTotal,
    this.onBack,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 12, 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (onBack != null)
            IconButton(
              tooltip: 'Back to flows',
              onPressed: onBack,
              icon: Icon(Icons.arrow_back, color: FannyPalette.ink),
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        flow.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FannyStyles.title.copyWith(
                          color: FannyPalette.ink,
                          fontSize: 16,
                          height: 1.2,
                        ),
                      ),
                    ),
                    if (flow.mutates) ...[
                      const SizedBox(width: 8),
                      const _HeaderWriteBadge(),
                    ],
                  ],
                ),
                if (flow.description.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    flow.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: FannyStyles.bodySmall.copyWith(
                      color: FannyPalette.muted,
                      fontSize: 13,
                      height: 1.35,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          if (FlowFailureReport.forRun(flow, state) != null) ...[
            FlowCopyLink(
              text: 'Copy',
              iconData: Icons.copy,
              onTap: () {
                final report = FlowFailureReport.forRun(flow, state);
                if (report == null) return;
                copyStepClipboard(context, report, 'Failure report copied');
              },
            ),
            const SizedBox(width: 8),
          ],
          if (curlCommands.isNotEmpty) ...[
            FlowCopyLink(
              text: 'Copy all cURL',
              iconData: Icons.copy_all,
              onTap: () async {
                await Clipboard.setData(
                  ClipboardData(text: curlCommands.join('\n\n')),
                );
                if (!context.mounted) return;
                showFannyNotice(
                  context,
                  title: 'All cURL commands copied',
                  duration: const Duration(seconds: 2),
                );
              },
            ),
            const SizedBox(width: 8),
          ],
          if (isRunning)
            FannyAction(
              text: runAllTotal != null ? 'Stop all' : 'Stop',
              icon: Icons.stop,
              filled: false,
              keycap: 's',
              onPressed: onStop,
            )
          else
            FannyAction(
              text: 'Run',
              icon: Icons.play_arrow,
              keycap: 'r',
              onPressed: onRun,
            ),
        ],
      ),
    );
  }
}

class _HeaderWriteBadge extends StatelessWidget {
  const _HeaderWriteBadge();

  @override
  Widget build(BuildContext context) {
    final color = FannyPalette.blue;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(FannyTheme.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Text(
        'Write',
        style: FannyStyles.bodySmall.copyWith(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
          height: 1.2,
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  final FlowRunnerState state;
  final String flowName;
  final int? runAllCurrentIndex;
  final int? runAllTotal;

  const _Footer({
    required this.state,
    required this.flowName,
    required this.runAllCurrentIndex,
    required this.runAllTotal,
  });

  @override
  Widget build(BuildContext context) {
    final runAllIndex = runAllCurrentIndex;
    final runAllTotal = this.runAllTotal;
    final (
      message,
      color,
    ) = runAllIndex != null && runAllTotal != null && runAllTotal > 0
        ? (
            'Running ${runAllIndex + 1} of $runAllTotal · $flowName',
            FannyPalette.blue,
          )
        : switch (state) {
            FlowRunnerStateIdle() => (
              'Select a flow and tap Run',
              FannyPalette.muted,
            ),
            FlowRunnerStateRunning(currentStepIndex: final i) => (
              'Running step ${i + 1}…',
              FannyPalette.blue,
            ),
            FlowRunnerStateStepCompleted(completedStepIndex: final i) => (
              'Step ${i + 1} completed',
              FannyPalette.ink,
            ),
            FlowRunnerStateFlowCompleted(completedSteps: final steps) =>
              _completedFooter(steps),
            FlowRunnerStateError(
              failedStepIndex: final i,
              errorMessage: final msg,
            ) =>
              ('Step ${i + 1} failed: $msg', FannyPalette.warm),
          };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: SelectableText(
        message,
        style: FannyStyles.bodySmall.copyWith(color: color),
      ),
    );
  }

  static (String, Color) _completedFooter(List<StepResult> steps) {
    final failed = steps.where((s) => s.outcome == StepOutcome.failed).length;
    final blocked = steps.where((s) => s.outcome == StepOutcome.blocked).length;
    final skipped = steps.where((s) => s.outcome == StepOutcome.skipped).length;
    final flaky = steps.where((s) => s.outcome == StepOutcome.flaky).length;
    if (failed == 0 && blocked == 0 && skipped == 0 && flaky == 0) {
      return ('Flow completed (${steps.length} steps)', FannyPalette.green);
    }
    final parts = <String>[
      if (failed > 0) '$failed failed',
      if (blocked > 0) '$blocked blocked',
      if (skipped > 0) '$skipped skipped',
      if (flaky > 0) '$flaky flaky',
    ];
    final color = switch ((failed, blocked, flaky)) {
      (> 0, _, _) => FannyPalette.warm,
      (_, > 0, _) => FannyPalette.ink,
      (_, _, > 0) => FannyPalette.warning,
      _ => FannyPalette.info,
    };
    return (
      'Flow finished with ${parts.join(', ')} (${steps.length} steps)',
      color,
    );
  }
}
