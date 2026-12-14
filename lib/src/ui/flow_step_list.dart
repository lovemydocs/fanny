import 'package:flutter/material.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/ui/step_presentation.dart';

/// Vertical checklist of flow steps (CI-runner style).
class FlowStepList extends StatefulWidget {
  const FlowStepList({
    super.key,
    required this.flow,
    required this.state,
    this.selectedStepIndex,
    this.onStepSelected,
    this.compact = false,
    this.dense = false,
    this.scrollController,
    this.padding = const EdgeInsets.symmetric(vertical: 4),
  });

  final FlowDefinition flow;
  final FlowRunnerState state;
  final int? selectedStepIndex;
  final ValueChanged<int>? onStepSelected;
  final bool compact;

  /// Tighter rows for the HUD expand panel.
  final bool dense;
  final ScrollController? scrollController;
  final EdgeInsetsGeometry padding;

  @override
  State<FlowStepList> createState() => _FlowStepListState();
}

class _FlowStepListState extends State<FlowStepList> {
  final Map<int, GlobalKey> _rowKeys = {};
  int? _scrolledIndex;

  @override
  void didUpdateWidget(covariant FlowStepList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.flow.id != widget.flow.id) {
      _rowKeys.clear();
      _scrolledIndex = null;
    }
    final focus = _focusIndex();
    if (focus != null && focus != _scrolledIndex) {
      _scheduleReveal(focus);
    }
  }

  @override
  void initState() {
    super.initState();
    final focus = _focusIndex();
    if (focus != null) _scheduleReveal(focus);
  }

  int? _focusIndex() {
    final steps = widget.flow.steps;
    if (steps.isEmpty) return null;
    final selected = widget.selectedStepIndex;
    if (selected != null && selected >= 0 && selected < steps.length) {
      return selected;
    }
    final index = switch (widget.state) {
      FlowRunnerStateRunning(:final currentStepIndex) => currentStepIndex,
      FlowRunnerStateStepCompleted(:final completedStepIndex) =>
        completedStepIndex,
      FlowRunnerStateError(:final failedStepIndex) => failedStepIndex,
      FlowRunnerStateFlowCompleted() => steps.length - 1,
      FlowRunnerStateIdle() => null,
    };
    if (index == null) return null;
    return index.clamp(0, steps.length - 1);
  }

  void _scheduleReveal(int index) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _rowKeys[index]?.currentContext;
      if (ctx == null) return;
      _scrolledIndex = index;
      Scrollable.ensureVisible(
        ctx,
        alignment: 0.35,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  GlobalKey _keyFor(int index) => _rowKeys.putIfAbsent(index, GlobalKey.new);

  @override
  Widget build(BuildContext context) {
    final steps = widget.flow.steps;
    final rowHeight = widget.dense ? 32.0 : 40.0;

    return ListView.builder(
      controller: widget.scrollController,
      primary: widget.scrollController == null ? null : false,
      padding: widget.padding,
      itemCount: steps.length,
      itemExtent: rowHeight,
      itemBuilder: (context, index) {
        final step = steps[index];
        final result = StepPresentation.resolveResult(
          stepIndex: index,
          state: widget.state,
        );
        final status = StepPresentation.resolveStatus(
          stepIndex: index,
          state: widget.state,
          result: result,
        );
        final selected = widget.selectedStepIndex == index;
        final running = status == StepPresentationStatus.running;
        final prevGroup = index > 0 ? steps[index - 1].group : null;
        final showGroup =
            step.group != null &&
            step.group!.isNotEmpty &&
            step.group != prevGroup;
        final duration = result?.duration;
        final canSelect = widget.onStepSelected != null;

        return KeyedSubtree(
          key: _keyFor(index),
          child: Material(
            color: selected
                ? FannyPalette.blue.withValues(alpha: 0.08)
                : Colors.transparent,
            child: InkWell(
              onTap: canSelect ? () => widget.onStepSelected!(index) : null,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  border: Border(
                    left: BorderSide(
                      color: selected ? FannyPalette.blue : Colors.transparent,
                      width: 2,
                    ),
                  ),
                ),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.dense ? 10 : 12,
                  ),
                  child: Row(
                    children: [
                      Text(
                        '${index + 1}',
                        style: FannyStyles.caption.copyWith(
                          color: FannyPalette.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                      const SizedBox(width: 10),
                      StepStatusIcon(status: status, size: 8),
                      const SizedBox(width: 10),
                      Expanded(
                        child: showGroup
                            ? Text.rich(
                                TextSpan(
                                  children: [
                                    TextSpan(
                                      text: '${step.group} · ',
                                      style: FannyStyles.caption.copyWith(
                                        color: FannyPalette.muted,
                                      ),
                                    ),
                                    TextSpan(
                                      text: step.name,
                                      style: FannyStyles.proseSmall.copyWith(
                                        color: FannyPalette.ink,
                                        fontWeight: running
                                            ? FontWeight.w600
                                            : FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              )
                            : Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    step.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: FannyStyles.proseSmall.copyWith(
                                      color: FannyPalette.ink,
                                      fontWeight: running
                                          ? FontWeight.w600
                                          : FontWeight.w500,
                                    ),
                                  ),
                                  if (!widget.dense)
                                    Text(
                                      step.action,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: FannyStyles.caption.copyWith(
                                        color: FannyPalette.muted,
                                      ),
                                    ),
                                ],
                              ),
                      ),
                      if (duration != null) ...[
                        const SizedBox(width: 8),
                        Text(
                          StepPresentation.formatDuration(duration),
                          style: FannyStyles.caption.copyWith(
                            color: FannyPalette.muted,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
