import 'package:flutter/foundation.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_result.dart';

sealed class FlowRunnerState {
  const FlowRunnerState();

  const factory FlowRunnerState.idle() = FlowRunnerStateIdle;

  const factory FlowRunnerState.running({
    required FlowDefinition flow,
    required int currentStepIndex,
    required List<StepResult> completedSteps,
  }) = FlowRunnerStateRunning;

  const factory FlowRunnerState.stepCompleted({
    required FlowDefinition flow,
    required int completedStepIndex,
    required List<StepResult> completedSteps,
  }) = FlowRunnerStateStepCompleted;

  const factory FlowRunnerState.flowCompleted({
    required FlowDefinition flow,
    required List<StepResult> completedSteps,
  }) = FlowRunnerStateFlowCompleted;

  const factory FlowRunnerState.error({
    required FlowDefinition flow,
    required int failedStepIndex,
    required List<StepResult> completedSteps,
    required String errorMessage,
  }) = FlowRunnerStateError;
}

final class FlowRunnerStateIdle extends FlowRunnerState {
  const FlowRunnerStateIdle();

  @override
  bool operator ==(Object other) =>
      identical(this, other) || other is FlowRunnerStateIdle;

  @override
  int get hashCode => runtimeType.hashCode;
}

final class FlowRunnerStateRunning extends FlowRunnerState {
  const FlowRunnerStateRunning({
    required this.flow,
    required this.currentStepIndex,
    required this.completedSteps,
  });

  final FlowDefinition flow;
  final int currentStepIndex;
  final List<StepResult> completedSteps;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FlowRunnerStateRunning &&
            other.flow == flow &&
            other.currentStepIndex == currentStepIndex &&
            listEquals(other.completedSteps, completedSteps);
  }

  @override
  int get hashCode =>
      Object.hash(flow, currentStepIndex, Object.hashAll(completedSteps));
}

final class FlowRunnerStateStepCompleted extends FlowRunnerState {
  const FlowRunnerStateStepCompleted({
    required this.flow,
    required this.completedStepIndex,
    required this.completedSteps,
  });

  final FlowDefinition flow;
  final int completedStepIndex;
  final List<StepResult> completedSteps;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FlowRunnerStateStepCompleted &&
            other.flow == flow &&
            other.completedStepIndex == completedStepIndex &&
            listEquals(other.completedSteps, completedSteps);
  }

  @override
  int get hashCode =>
      Object.hash(flow, completedStepIndex, Object.hashAll(completedSteps));
}

final class FlowRunnerStateFlowCompleted extends FlowRunnerState {
  const FlowRunnerStateFlowCompleted({
    required this.flow,
    required this.completedSteps,
  });

  final FlowDefinition flow;
  final List<StepResult> completedSteps;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FlowRunnerStateFlowCompleted &&
            other.flow == flow &&
            listEquals(other.completedSteps, completedSteps);
  }

  @override
  int get hashCode => Object.hash(flow, Object.hashAll(completedSteps));
}

final class FlowRunnerStateError extends FlowRunnerState {
  const FlowRunnerStateError({
    required this.flow,
    required this.failedStepIndex,
    required this.completedSteps,
    required this.errorMessage,
  });

  final FlowDefinition flow;
  final int failedStepIndex;
  final List<StepResult> completedSteps;
  final String errorMessage;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FlowRunnerStateError &&
            other.flow == flow &&
            other.failedStepIndex == failedStepIndex &&
            listEquals(other.completedSteps, completedSteps) &&
            other.errorMessage == errorMessage;
  }

  @override
  int get hashCode => Object.hash(
    flow,
    failedStepIndex,
    Object.hashAll(completedSteps),
    errorMessage,
  );
}
