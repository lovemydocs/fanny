import 'dart:convert';

import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';

/// One JSON object for a whole Run All, readable while it is still running.
///
/// The other reports describe a run that is over: [FlowRunReport] takes one
/// flow, and `FlowCucumberReport.forBatch` builds the artifact a CI job keeps.
/// Neither answers the question a script asks every half second — *how far in
/// is this, and has anything failed yet* — and a caller outside the app
/// cannot work it out: between two flows of a batch nothing is running, and
/// `FlowRunArchive` is not written until the batch returns, so a per-flow
/// report flips from `running` to `completed` and back once per flow.
///
/// So [forBatch] reports the batch, not a flow. `status` is `running` until
/// every flow the batch was started with has finished, and then `completed`,
/// `error` when a step failed anywhere, or `stopped` when a stop left flows
/// unrun. The per-flow rows carry a summary and the steps that failed,
/// without the PNGs.
abstract final class FlowBatchReport {
  /// [runs] are the flows that have a state, in run order; [pending] the ids
  /// still to come; [total] how many the batch was started with.
  ///
  /// [running] is the launcher's own answer, and it is what keeps a batch
  /// between two flows from reading as finished.
  static String forBatch(
    Map<FlowDefinition, FlowRunnerState> runs, {
    required bool running,
    List<String> pending = const [],
    int? total,
    Duration? elapsed,
  }) {
    final flows = <Map<String, Object?>>[];
    var passed = 0;
    var failed = 0;
    var anyRunning = false;

    for (final entry in runs.entries) {
      final flow = entry.key;
      final state = entry.value;
      final steps = _completed(state);
      final summary = _summary(steps);
      final status = _statusName(state);
      final problems = _problems(flow, steps);

      if (status == 'running') anyRunning = true;
      if (status == 'completed' && problems.isEmpty) {
        passed++;
      } else if (status == 'error' || problems.isNotEmpty) {
        failed++;
      }

      flows.add({
        'flowId': flow.id,
        'name': flow.name,
        'status': status,
        'steps': flow.steps.length,
        'ran': steps.length,
        'summary': summary,
        if (problems.isNotEmpty) 'failures': problems,
      });
    }

    final ran = {for (final flow in runs.keys) flow.id};
    final left = [
      for (final id in pending)
        if (!ran.contains(id)) id,
    ];

    // Precedence matters to a gate reading one field: a failure outranks the
    // flows a stop left unrun, and `stopped` exists so a batch somebody
    // halted does not poll as `running` for ever.
    final status = running || anyRunning
        ? 'running'
        : flows.isEmpty
        ? 'idle'
        : failed > 0
        ? 'error'
        : left.isEmpty
        ? 'completed'
        : 'stopped';

    final payload = <String, Object?>{
      'status': status,
      'total': total ?? runs.length,
      'done': flows.length - (anyRunning ? 1 : 0),
      'passed': passed,
      'failed': failed,
      if (elapsed != null) 'elapsedMs': elapsed.inMilliseconds,
      'flows': flows,
      if (left.isNotEmpty) 'pending': left,
    };

    return const JsonEncoder.withIndent('  ').convert(payload);
  }

  /// The steps a person would have to look at, in the words the HUD uses.
  static List<Map<String, Object?>> _problems(
    FlowDefinition flow,
    List<StepResult> steps,
  ) {
    final problems = <Map<String, Object?>>[];
    for (var i = 0; i < steps.length; i++) {
      final result = steps[i];
      if (result.outcome != StepOutcome.failed &&
          result.outcome != StepOutcome.blocked) {
        continue;
      }
      final step = i < flow.steps.length ? flow.steps[i] : null;
      problems.add({
        'index': i + 1,
        if (step != null) 'id': step.id,
        if (step != null) 'name': step.name,
        if (step != null) 'action': step.action,
        'outcome': result.outcome.name,
        if (result.errorMessage != null && result.errorMessage!.isNotEmpty)
          'error': result.errorMessage,
      });
    }
    return problems;
  }

  static Map<String, int> _summary(List<StepResult> steps) {
    final counts = <String, int>{
      for (final outcome in StepOutcome.values) outcome.name: 0,
    };
    for (final step in steps) {
      counts[step.outcome.name] = (counts[step.outcome.name] ?? 0) + 1;
    }
    return counts;
  }

  static String _statusName(FlowRunnerState state) => switch (state) {
    FlowRunnerStateIdle() => 'idle',
    FlowRunnerStateRunning() => 'running',
    FlowRunnerStateStepCompleted() => 'running',
    FlowRunnerStateFlowCompleted() => 'completed',
    FlowRunnerStateError() => 'error',
  };

  static List<StepResult> _completed(FlowRunnerState state) => switch (state) {
    FlowRunnerStateRunning(:final completedSteps) => completedSteps,
    FlowRunnerStateStepCompleted(:final completedSteps) => completedSteps,
    FlowRunnerStateFlowCompleted(:final completedSteps) => completedSteps,
    FlowRunnerStateError(:final completedSteps) => completedSteps,
    FlowRunnerStateIdle() => const [],
  };
}
