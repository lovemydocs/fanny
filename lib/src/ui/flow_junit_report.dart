import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';

/// JUnit XML for a completed (or in-progress) run. No PNG payloads.
abstract final class FlowJunitReport {
  static String? forRun(FlowDefinition flow, FlowRunnerState state) {
    final steps = _completed(state);
    if (steps.isEmpty && state is FlowRunnerStateIdle) return null;

    var failures = 0;
    var errors = 0;
    var skipped = 0;
    var totalMs = 0;
    final cases = StringBuffer();

    for (var i = 0; i < flow.steps.length; i++) {
      final step = flow.steps[i];
      final result = i < steps.length ? steps[i] : null;
      final ms = result?.duration?.inMilliseconds ?? 0;
      totalMs += ms;
      final time = (ms / 1000).toStringAsFixed(3);
      final name = _xml(step.name.isEmpty ? step.id : step.name);
      final classname = _xml(flow.id);

      cases.writeln(
        '    <testcase classname="$classname" name="$name" time="$time">',
      );

      switch (result?.outcome) {
        case StepOutcome.failed:
          failures++;
          final message = _xml(result!.errorMessage ?? 'failed');
          cases.writeln('      <failure message="$message"/>');
        case StepOutcome.blocked:
          errors++;
          final message = _xml(result!.errorMessage ?? 'blocked');
          cases.writeln('      <error message="$message"/>');
        case StepOutcome.skipped:
          skipped++;
          cases.writeln('      <skipped/>');
        case StepOutcome.flaky:
        case StepOutcome.success:
        case null:
          break;
      }

      cases.writeln('    </testcase>');
    }

    final suiteTime = (totalMs / 1000).toStringAsFixed(3);
    final suiteName = _xml(flow.name.isEmpty ? flow.id : flow.name);
    final buffer = StringBuffer()
      ..writeln('<?xml version="1.0" encoding="UTF-8"?>')
      ..writeln('<testsuites>')
      ..writeln(
        '  <testsuite name="$suiteName" tests="${flow.steps.length}" '
        'failures="$failures" errors="$errors" skipped="$skipped" '
        'time="$suiteTime">',
      )
      ..write(cases)
      ..writeln('  </testsuite>')
      ..writeln('</testsuites>');
    return buffer.toString();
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

  static String _xml(String value) {
    return value
        .replaceAll('&', '&amp;')
        .replaceAll('<', '&lt;')
        .replaceAll('>', '&gt;')
        .replaceAll('"', '&quot;')
        .replaceAll("'", '&apos;');
  }
}
