import 'dart:convert';

import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/step_presentation.dart';
import 'package:fanny/src/ui/flow_run_report.dart';

/// Plain-text failure report for pasting into a chat.
abstract final class FlowFailureReport {
  static String? forRun(FlowDefinition flow, FlowRunnerState state) {
    final indexes = _problemIndexes(flow, state);
    if (indexes.isEmpty) return null;
    return _format(flow, state, indexes);
  }

  static String? forStep({
    required FlowDefinition flow,
    required FlowRunnerState state,
    required int stepIndex,
  }) {
    final result = StepPresentation.resolveResult(
      stepIndex: stepIndex,
      state: state,
    );
    if (result == null || !_isProblem(result)) return null;
    return _format(flow, state, [stepIndex]);
  }

  static bool hasProblem(FlowDefinition flow, FlowRunnerState state) =>
      _problemIndexes(flow, state).isNotEmpty;

  static List<int> _problemIndexes(FlowDefinition flow, FlowRunnerState state) {
    final steps = _completed(state);
    final indexes = <int>[];
    for (var i = 0; i < steps.length && i < flow.steps.length; i++) {
      if (_isProblem(steps[i])) indexes.add(i);
    }
    return indexes;
  }

  static bool _isProblem(StepResult result) =>
      result.outcome == StepOutcome.failed ||
      result.outcome == StepOutcome.blocked;

  static List<StepResult> _completed(FlowRunnerState state) {
    return switch (state) {
      FlowRunnerStateRunning(:final completedSteps) => completedSteps,
      FlowRunnerStateStepCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateFlowCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateError(:final completedSteps) => completedSteps,
      FlowRunnerStateIdle() => const [],
    };
  }

  static String _format(
    FlowDefinition flow,
    FlowRunnerState state,
    List<int> indexes,
  ) {
    final completed = _completed(state);
    final buffer = StringBuffer()
      ..writeln('Fanny flow failure. Fix this step.')
      ..writeln()
      ..writeln('Flow: ${flow.name}')
      ..writeln('id: ${flow.id}')
      ..writeln('layer: ${flow.layer} · domain: ${flow.domain}')
      ..writeln();

    for (final index in indexes) {
      final step = flow.steps[index];
      final result = completed[index];
      buffer
        ..writeln(
          'Step ${index + 1}/${flow.steps.length} · ${result.outcome.name}',
        )
        ..writeln('id: ${step.id}')
        ..writeln('name: ${step.name}')
        ..writeln('action: ${step.action}');
      if (result.duration != null) {
        buffer.writeln(
          'duration: ${StepPresentation.formatDuration(result.duration!)}',
        );
      }
      final error = result.errorMessage?.trim();
      if (error != null && error.isNotEmpty) {
        buffer
          ..writeln()
          ..writeln('Error:')
          ..writeln(error);
      }
      if (result.resolvedParams.isNotEmpty) {
        buffer
          ..writeln()
          ..writeln('Params:')
          ..writeln(
            const JsonEncoder.withIndent('  ').convert(result.resolvedParams),
          );
      }
      final repair = FlowRunReport.repairPayload(flow, step, result);
      if (repair != null) {
        buffer
          ..writeln()
          ..writeln('Selector repair:')
          ..writeln(const JsonEncoder.withIndent('  ').convert(repair));
      }
      if (result.matchCandidates.isNotEmpty) {
        buffer
          ..writeln()
          ..writeln('Match candidates (${result.matchCandidates.length}):');
        for (final candidate in result.matchCandidates) {
          final bits = <String>[
            if (candidate['key'] != null) 'key=${candidate['key']}',
            if (candidate['text'] != null) 'text=${candidate['text']}',
            if (candidate['type'] != null) 'type=${candidate['type']}',
            if (candidate['left'] != null && candidate['top'] != null)
              '@(${candidate['left']},${candidate['top']})',
            if (candidate['ancestors'] != null) 'via ${candidate['ancestors']}',
          ];
          buffer.writeln('- ${bits.join(' ')}');
        }
      }
      if (result.screenLines.isNotEmpty) {
        buffer
          ..writeln()
          ..writeln('Screen (${result.screenLines.length}):')
          ..writeln(result.screenLines.join('\n'));
      }
      if (result.visibleKeys.isNotEmpty) {
        buffer
          ..writeln()
          ..writeln('Visible keys (${result.visibleKeys.length}):')
          ..writeln(result.visibleKeys.join(', '));
      }
      if (result.visibleTexts.isNotEmpty) {
        buffer
          ..writeln()
          ..writeln('Visible texts (${result.visibleTexts.length}):')
          ..writeln(result.visibleTexts.map((t) => '- $t').join('\n'));
      }
      final hasShot =
          result.screenshot != null && result.screenshot!.isNotEmpty;
      final hasBefore =
          result.beforeScreenshot != null &&
          result.beforeScreenshot!.isNotEmpty;
      if (hasShot || hasBefore) {
        buffer.writeln(
          'Screenshot: ${hasBefore ? 'before+after ' : ''}'
          'captured in the Fanny step detail (not in this text).',
        );
      }
      buffer.writeln();
    }

    buffer.writeln('Trace:');
    for (var i = 0; i < flow.steps.length; i++) {
      final name = flow.steps[i].name;
      final outcome = i < completed.length
          ? completed[i].outcome.name
          : 'not run';
      buffer.writeln('${i + 1}. $name — $outcome');
    }
    return buffer.toString().trimRight();
  }
}
