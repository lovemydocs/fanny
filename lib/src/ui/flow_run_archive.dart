import 'package:flutter/foundation.dart';

import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/ui/ui_flow_handoff.dart';

/// The last finished run, kept after the HUD is gone.
///
/// [UiFlowHandoff] only carries a run when the tester leaves through
/// "Open Fanny Flow". **Close** tears the HUD down and used to take the run
/// with it, which put the reports out of reach exactly when someone wanted
/// them. The archive is written however the HUD was dismissed, so Fanny flow
/// can re-open the last run and export it.
///
/// It holds whole [StepResult]s, screenshots included, so only the latest
/// run (or Run All batch) is kept: starting a new run clears it, finishing
/// one replaces it. Hosts that care about the memory can [clear] it.
abstract final class FlowRunArchive {
  /// Bumped whenever the archive changes, so pages can rebuild.
  static final ValueNotifier<int> generation = ValueNotifier<int>(0);

  static final Map<String, FlowRunnerState> _runs = {};
  static Duration? _batchElapsed;
  static bool _isBatch = false;

  /// Archived runs keyed by flow id.
  static Map<String, FlowRunnerState> get runs => Map.unmodifiable(_runs);

  /// Wall-clock time of the archived batch, when there was one.
  static Duration? get batchElapsed => _batchElapsed;

  /// True when the archive came from a Run All batch.
  static bool get isBatch => _isBatch;

  static bool get isEmpty => _runs.isEmpty;

  static FlowRunnerState? forFlow(String flowId) => _runs[flowId];

  /// The one archived run, when the archive holds exactly one.
  static FlowRunnerState? get single =>
      _runs.length == 1 ? _runs.values.first : null;

  /// Flow/state pairs, ready for `FlowCucumberReport.forBatch`.
  static Map<FlowDefinition, FlowRunnerState> get runsByFlow {
    final out = <FlowDefinition, FlowRunnerState>{};
    for (final state in _runs.values) {
      final flow = flowFromRunnerState(state);
      if (flow != null) out[flow] = state;
    }
    return out;
  }

  static void record(FlowRunnerState state) {
    final flow = flowFromRunnerState(state);
    if (flow == null || state is FlowRunnerStateIdle) return;
    _runs
      ..clear()
      ..[flow.id] = state;
    _batchElapsed = null;
    _isBatch = false;
    generation.value++;
  }

  static void recordBatch(
    Map<String, FlowRunnerState> states, {
    Duration? elapsed,
  }) {
    final kept = <String, FlowRunnerState>{
      for (final entry in states.entries)
        if (entry.value is! FlowRunnerStateIdle) entry.key: entry.value,
    };
    if (kept.isEmpty) return;
    _runs
      ..clear()
      ..addAll(kept);
    _batchElapsed = elapsed;
    _isBatch = true;
    generation.value++;
  }

  static void clear() {
    if (_runs.isEmpty && !_isBatch && _batchElapsed == null) return;
    _runs.clear();
    _batchElapsed = null;
    _isBatch = false;
    generation.value++;
  }
}
