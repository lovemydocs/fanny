import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_result.dart';

part 'flow_runner_state.freezed.dart';

@freezed
sealed class FlowRunnerState with _$FlowRunnerState {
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
