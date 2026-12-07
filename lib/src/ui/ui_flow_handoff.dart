import 'package:flutter/foundation.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';

/// Carries a finished UI run into Fanny flow, only for "View steps".
class UiFlowHandoff {
  UiFlowHandoff._();

  static final ValueNotifier<int> generation = ValueNotifier<int>(0);

  static FlowRunnerState? pending;

  /// States from a UI Run All batch, keyed by flow id.
  static Map<String, FlowRunnerState>? pendingBatch;

  /// When true, Fanny should show the Run All summary after adopting the batch.
  static bool showBatchSummary = false;

  /// Wall-clock time of the last UI batch, shown in the summary dialog.
  static Duration? batchElapsed;

  /// Dev page and any fresh open. Drops a previous run.
  static void openFresh() {
    pending = null;
    pendingBatch = null;
    showBatchSummary = false;
    batchElapsed = null;
    generation.value++;
  }

  /// "View steps" after a UI flow.
  static void openWithRun(FlowRunnerState state) {
    pending = state;
    pendingBatch = null;
    showBatchSummary = false;
    batchElapsed = null;
    generation.value++;
  }

  /// After a UI Run All batch: restore per-flow results and show the summary.
  static void openWithBatch(
    Map<String, FlowRunnerState> states, {
    Duration? elapsed,
  }) {
    pending = null;
    pendingBatch = Map<String, FlowRunnerState>.from(states);
    showBatchSummary = true;
    batchElapsed = elapsed;
    generation.value++;
  }
}

FlowDefinition? flowFromRunnerState(FlowRunnerState state) {
  return switch (state) {
    FlowRunnerStateIdle() => null,
    FlowRunnerStateRunning(:final flow) => flow,
    FlowRunnerStateStepCompleted(:final flow) => flow,
    FlowRunnerStateFlowCompleted(:final flow) => flow,
    FlowRunnerStateError(:final flow) => flow,
  };
}
