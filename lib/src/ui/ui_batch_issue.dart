import 'dart:typed_data';

import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';

/// A failed or blocked step from a previous flow in a UI batch run.
class UiBatchIssue {
  const UiBatchIssue({
    required this.flowName,
    required this.stepName,
    required this.outcome,
    this.message,
    this.screenshot,
    this.beforeScreenshot,
    this.targetRect,
  });

  final String flowName;
  final String stepName;
  final StepOutcome outcome;
  final String? message;
  final Uint8List? screenshot;
  final Uint8List? beforeScreenshot;
  final Map<String, double>? targetRect;

  bool get isBlocked => outcome == StepOutcome.blocked;

  bool get hasScreenshot =>
      (screenshot != null && screenshot!.isNotEmpty) ||
      (beforeScreenshot != null && beforeScreenshot!.isNotEmpty);

  /// Prefer the after-failure frame; fall back to before.
  Uint8List? get viewerScreenshot =>
      (screenshot != null && screenshot!.isNotEmpty)
      ? screenshot
      : beforeScreenshot;

  String get shortMessage {
    final raw = message?.trim();
    if (raw == null || raw.isEmpty) {
      return outcome == StepOutcome.blocked ? 'Blocked' : 'Failed';
    }
    final line = raw.split('\n').first.trim();
    return line.isEmpty
        ? (outcome == StepOutcome.blocked ? 'Blocked' : 'Failed')
        : line;
  }

  /// Collects failed/blocked steps from [state] for [flow].
  ///
  /// Keeps failure PNGs only (not success frames) to limit memory in long
  /// batches.
  static List<UiBatchIssue> fromRun(
    FlowDefinition flow,
    FlowRunnerState state,
  ) {
    final completed = _completed(state);
    final issues = <UiBatchIssue>[];
    for (var i = 0; i < completed.length && i < flow.steps.length; i++) {
      final result = completed[i];
      if (result.outcome != StepOutcome.failed &&
          result.outcome != StepOutcome.blocked) {
        continue;
      }
      final shot = result.screenshot;
      final before = result.beforeScreenshot;
      issues.add(
        UiBatchIssue(
          flowName: flow.name,
          stepName: flow.steps[i].name,
          outcome: result.outcome,
          message: result.errorMessage,
          screenshot: shot != null && shot.isNotEmpty ? shot : null,
          beforeScreenshot: before != null && before.isNotEmpty ? before : null,
          targetRect: result.targetRect,
        ),
      );
    }
    return issues;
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
}
