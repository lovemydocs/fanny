import 'package:flutter/material.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/ui/step_presentation.dart';

/// Legacy expandable step row. The execution panel uses [FlowStepList].
class StepTile extends StatelessWidget {
  final FlowStep step;
  final int stepIndex;
  final FlowRunnerState state;
  final ValueChanged<int>? onRerunFrom;

  const StepTile({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.state,
    this.onRerunFrom,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final result = StepPresentation.resolveResult(
      stepIndex: stepIndex,
      state: state,
    );
    final status = StepPresentation.resolveStatus(
      stepIndex: stepIndex,
      state: state,
      result: result,
    );
    final titleColor = StepPresentation.titleColor(status, colors: colors);
    final reason = result?.errorMessage?.trim();
    final hasReason = reason != null && reason.isNotEmpty;
    final canRerun =
        onRerunFrom != null &&
        (status == StepPresentationStatus.error ||
            status == StepPresentationStatus.blocked);

    return ExpansionTile(
      leading: StepStatusIcon(status: status),
      initiallyExpanded:
          status == StepPresentationStatus.blocked ||
          status == StepPresentationStatus.skipped ||
          status == StepPresentationStatus.error,
      title: Row(
        children: [
          Expanded(
            child: Text(
              step.name,
              style: FannyStyles.title.copyWith(
                color: titleColor,
                fontWeight: status == StepPresentationStatus.running
                    ? FontWeight.bold
                    : FontWeight.w600,
              ),
            ),
          ),
          if (result?.duration != null)
            Text(
              StepPresentation.formatDuration(result!.duration!),
              style: FannyStyles.bodySmall.copyWith(color: colors.muted),
            ),
        ],
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            StepPresentation.subtitle(status: status, action: step.action),
            style: FannyStyles.bodySmall.copyWith(color: titleColor),
          ),
          if (hasReason &&
              (status == StepPresentationStatus.skipped ||
                  status == StepPresentationStatus.blocked))
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                reason,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: FannyStyles.bodySmall.copyWith(color: titleColor),
              ),
            ),
        ],
      ),
      children: [
        StepParamsSection(
          templateParams: step.params,
          resolvedParams: result?.resolvedParams,
        ),
        if (hasReason)
          StepMessageSection(message: reason, outcome: result!.outcome),
        if (canRerun)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => onRerunFrom!(stepIndex),
                icon: const Icon(Icons.replay, size: 16),
                label: const Text('Rerun from here'),
              ),
            ),
          ),
        if (result != null && result.curlCommands.isNotEmpty)
          StepCurlSection(curlCommands: result.curlCommands),
        if (result != null && result.rawResult.isNotEmpty)
          StepResultSection(result: result),
      ],
    );
  }
}
