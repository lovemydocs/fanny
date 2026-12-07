import 'dart:convert';

import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/step_presentation.dart';

/// JSON run report (no PNGs) for pasting into a chat.
abstract final class FlowRunReport {
  static String? forRun(FlowDefinition flow, FlowRunnerState state) {
    final steps = _completed(state);
    if (steps.isEmpty && state is FlowRunnerStateIdle) return null;

    final payload = <String, dynamic>{
      'flow': {
        'id': flow.id,
        'name': flow.name,
        'layer': flow.layer,
        'domain': flow.domain,
      },
      'status': _statusName(state),
      'steps': [
        for (var i = 0; i < flow.steps.length; i++)
          _stepPayload(flow.steps[i], i < steps.length ? steps[i] : null, i),
      ],
      'summary': _summary(steps),
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  static Map<String, dynamic> _stepPayload(
    FlowStep step,
    StepResult? result,
    int index,
  ) {
    return {
      'index': index + 1,
      'id': step.id,
      'name': step.name,
      'action': step.action,
      'outcome': result?.outcome.name ?? 'not_run',
      if (result?.duration != null)
        'durationMs': result!.duration!.inMilliseconds,
      if (result?.errorMessage != null && result!.errorMessage!.isNotEmpty)
        'error': result.errorMessage,
      if (result != null && result.resolvedParams.isNotEmpty)
        'params': result.resolvedParams,
      if (result != null && result.extracted.isNotEmpty)
        'extracted': result.extracted,
      if (result != null && result.matchCandidates.isNotEmpty)
        'matchCandidates': result.matchCandidates,
      if (result?.targetRect != null) 'targetRect': result!.targetRect,
      'hasScreenshot':
          result?.screenshot != null && result!.screenshot!.isNotEmpty,
    };
  }

  static Map<String, int> _summary(List<StepResult> steps) {
    var success = 0;
    var failed = 0;
    var blocked = 0;
    var skipped = 0;
    var flaky = 0;
    for (final step in steps) {
      switch (step.outcome) {
        case StepOutcome.success:
          success++;
        case StepOutcome.failed:
          failed++;
        case StepOutcome.blocked:
          blocked++;
        case StepOutcome.skipped:
          skipped++;
        case StepOutcome.flaky:
          flaky++;
      }
    }
    return {
      'success': success,
      'failed': failed,
      'blocked': blocked,
      'skipped': skipped,
      'flaky': flaky,
    };
  }

  static String _statusName(FlowRunnerState state) {
    return switch (state) {
      FlowRunnerStateIdle() => 'idle',
      FlowRunnerStateRunning() => 'running',
      FlowRunnerStateStepCompleted() => 'running',
      FlowRunnerStateFlowCompleted() => 'completed',
      FlowRunnerStateError() => 'error',
    };
  }

  static List<StepResult> _completed(FlowRunnerState state) {
    return switch (state) {
      FlowRunnerStateRunning(:final completedSteps) => completedSteps,
      FlowRunnerStateStepCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateFlowCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateError(:final completedSteps) => completedSteps,
      FlowRunnerStateIdle() => const [],
    };
  }

  static String clipboardLabel(FlowDefinition flow, FlowRunnerState state) {
    final steps = _completed(state);
    final summary = _summary(steps);
    final duration = steps.fold<Duration>(
      Duration.zero,
      (total, step) => total + (step.duration ?? Duration.zero),
    );
    return '${flow.name} · ${_statusName(state)} · '
        '${StepPresentation.formatDuration(duration)} · '
        '${summary['success']} ok / ${summary['flaky']} flaky / '
        '${summary['failed']} failed';
  }
}
