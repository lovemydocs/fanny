import 'package:flutter/material.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/ui/flow_failure_report.dart';
import 'package:fanny/src/ui/selector_repair_section.dart';
import 'package:fanny/src/ui/step_presentation.dart';

class FlowStepDetailPanel extends StatelessWidget {
  final FlowStep step;
  final int stepIndex;
  final FlowRunnerState state;
  final ValueChanged<int>? onRerunFrom;
  final VoidCallback onClose;

  /// Apply a selector repair to the session flow only.
  final Future<void> Function(int stepIndex)? onApplySelectorRepair;

  /// Apply a selector repair and rerun from the failed step.
  final Future<void> Function(int stepIndex)? onApplySelectorRepairAndRerun;

  const FlowStepDetailPanel({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.state,
    required this.onRerunFrom,
    required this.onClose,
    this.onApplySelectorRepair,
    this.onApplySelectorRepairAndRerun,
  });

  @override
  Widget build(BuildContext context) {
    final result = StepPresentation.resolveResult(
      stepIndex: stepIndex,
      state: state,
    );
    final status = StepPresentation.resolveStatus(
      stepIndex: stepIndex,
      state: state,
      result: result,
    );
    final colors = FannyPalette.of(context);
    final titleColor = StepPresentation.titleColor(status, colors: colors);
    final reason = result?.errorMessage?.trim();
    final hasReason = reason != null && reason.isNotEmpty;
    final canRerun =
        onRerunFrom != null &&
        (status == StepPresentationStatus.error ||
            status == StepPresentationStatus.blocked);
    final policy = StepPresentation.policyLabel(step);
    final hasNotRun = result == null;
    final flow = switch (state) {
      FlowRunnerStateIdle() => null,
      FlowRunnerStateRunning(:final flow) => flow,
      FlowRunnerStateStepCompleted(:final flow) => flow,
      FlowRunnerStateFlowCompleted(:final flow) => flow,
      FlowRunnerStateError(:final flow) => flow,
    };
    final failureReport = flow == null
        ? null
        : FlowFailureReport.forStep(
            flow: flow,
            state: state,
            stepIndex: stepIndex,
          );
    final isFailureInspector =
        status == StepPresentationStatus.error ||
        status == StepPresentationStatus.blocked;

    return ColoredBox(
      color: colors.paper,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 8),
            child: Row(
              children: [
                StepStatusIcon(status: status, size: 8),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        step.name,
                        style: FannyStyles.proseSmall.copyWith(
                          color: titleColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        StepPresentation.subtitle(
                          status: status,
                          action: step.action,
                        ),
                        style: FannyStyles.caption.copyWith(
                          color: colors.muted,
                        ),
                      ),
                      if (policy != null)
                        Text(
                          policy,
                          style: FannyStyles.caption.copyWith(
                            color: colors.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                if (result?.duration != null)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Text(
                      StepPresentation.formatDuration(result!.duration!),
                      style: FannyStyles.caption.copyWith(
                        color: colors.muted,
                      ),
                    ),
                  ),
                IconButton(
                  tooltip: 'Close',
                  onPressed: onClose,
                  icon: Icon(
                    Icons.close,
                    size: 18,
                    color: colors.ink,
                  ),
                ),
              ],
            ),
          ),
          Divider(height: 1, color: colors.line),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                if (hasNotRun)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                    child: Text(
                      'This step has not run yet.',
                      style: FannyStyles.bodySmall.copyWith(
                        color: colors.muted,
                      ),
                    ),
                  ),
                // Failure inspector hierarchy:
                // 1) Error → 2) screenshots → 3) Copy failure → 4) collapsibles.
                if (hasReason)
                  StepMessageSection(
                    message: reason,
                    outcome: result!.outcome,
                  ),
                if (result?.selectorRepair != null && flow != null)
                  SelectorRepairSection(
                    flow: flow,
                    step: step,
                    stepIndex: stepIndex,
                    result: result!,
                    onApply: onApplySelectorRepair == null
                        ? null
                        : () => onApplySelectorRepair!(stepIndex),
                    onApplyAndRerun: onApplySelectorRepairAndRerun == null
                        ? null
                        : () => onApplySelectorRepairAndRerun!(stepIndex),
                  ),
                if (result != null)
                  StepFailContextSection(
                    result: result,
                    collapseDetails: isFailureInspector,
                  ),
                if (failureReport != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                    child: FannyAction(
                      text: 'Copy failure report',
                      icon: Icons.copy_outlined,
                      onPressed: () => copyStepClipboard(
                        context,
                        failureReport,
                        'Failure report copied',
                      ),
                    ),
                  ),
                StepParamsSection(
                  templateParams: step.params,
                  resolvedParams: result?.resolvedParams,
                  collapsible: isFailureInspector,
                ),
                if (canRerun)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 4,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: FlowCopyLink(
                        text: 'Rerun from here',
                        iconData: Icons.replay,
                        onTap: () => onRerunFrom!(stepIndex),
                      ),
                    ),
                  ),
                if (result != null && result.curlCommands.isNotEmpty)
                  StepCurlSection(curlCommands: result.curlCommands),
                if (result != null && result.rawResult.isNotEmpty)
                  StepResultSection(result: result),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
