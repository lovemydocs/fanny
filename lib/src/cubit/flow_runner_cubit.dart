import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/engine/fanny_actions.dart';
import 'package:fanny/src/engine/flow_traffic.dart';
import 'package:fanny/src/engine/flow_execution_context.dart';
import 'package:fanny/src/engine/flow_handler_registry.dart';
import 'package:fanny/src/engine/flow_parameter_interpolator.dart';
import 'package:fanny/src/engine/flow_precondition_evaluator.dart';
import 'package:fanny/src/engine/flow_step_expander.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';

/// Runs JSON flows and notifies listeners when [state] changes.
///
/// Named Cubit for historical reasons; it is a [ChangeNotifier], not a
/// `package:bloc` Cubit.
class FlowRunnerCubit extends ChangeNotifier {
  FlowRunnerState _state = const FlowRunnerState.idle();
  bool _closed = false;

  bool _stopRequested = false;
  FlowDefinition? _lastFlow;
  FlowExecutionContext? _lastContext;

  /// True as soon as [stop] is called; HUD shows "Stopping…" immediately.
  final ValueNotifier<bool> stopSignal = ValueNotifier(false);

  FlowRunnerState get state => _state;

  bool get isStopRequested => _stopRequested;

  void stop() {
    _stopRequested = true;
    stopSignal.value = true;
    // Unblock a paused driver so Stop can finish the drain.
    UiDriver.resume();
  }

  void pauseUi() => UiDriver.pause();

  void resumeUi() => UiDriver.resume();

  void _clearStop() {
    _stopRequested = false;
    stopSignal.value = false;
  }

  void _emit(FlowRunnerState next) {
    if (_closed || next == _state) return;
    _state = next;
    notifyListeners();
  }

  /// Releases driver hooks and disposes [stopSignal]. Safe to call once.
  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    UiDriver.resume();
    stopSignal.dispose();
    dispose();
  }

  Future<void> runFlow(FlowDefinition flow) async {
    _clearStop();
    // Not in rerunFrom or continueAfterFailure: those continue this run, and
    // the field someone just typed into is part of its state.
    UiDriver.resetRunState();
    final context = FlowExecutionContext();
    final FlowDefinition expanded;
    try {
      expanded = FlowStepExpander.expand(flow);
    } catch (e) {
      _lastFlow = flow;
      _lastContext = context;
      _emit(
        FlowRunnerState.error(
          flow: flow,
          failedStepIndex: 0,
          completedSteps: const [],
          errorMessage: e.toString(),
        ),
      );
      return;
    }
    await _runFrom(expanded, context, startIndex: 0);
  }

  Future<void> rerunFrom(int startIndex) async {
    final flow = _lastFlow;
    final previousContext = _lastContext;
    if (flow == null || previousContext == null) return;
    if (startIndex < 0 || startIndex >= flow.steps.length) return;

    _clearStop();
    UiDriver.resume();
    final context = FlowExecutionContext();
    for (var i = 0; i < startIndex && i < previousContext.steps.length; i++) {
      context.addResult(previousContext.steps[i]);
    }
    await _runFrom(flow, context, startIndex: startIndex);
  }

  /// HUD: retry the failed step with vars already extracted.
  Future<void> retryFailedStep() async {
    final state = this.state;
    if (state is! FlowRunnerStateError) return;
    await rerunFrom(state.failedStepIndex);
  }

  /// HUD: keep the failed result and continue with the next step.
  Future<void> continueAfterFailure() async {
    final state = this.state;
    if (state is! FlowRunnerStateError) return;
    final next = state.failedStepIndex + 1;
    if (next >= state.flow.steps.length) {
      _emit(
        FlowRunnerState.flowCompleted(
          flow: state.flow,
          completedSteps: state.completedSteps,
        ),
      );
      return;
    }
    await rerunFrom(next);
  }

  /// Runs [flow] from [startIndex], seeding vars from [priorSteps].
  Future<void> runFlowFrom(
    FlowDefinition flow, {
    required int startIndex,
    List<StepResult> priorSteps = const [],
  }) async {
    _clearStop();
    final FlowDefinition expanded;
    try {
      expanded = FlowStepExpander.expand(flow);
    } catch (e) {
      _lastFlow = flow;
      _lastContext = FlowExecutionContext();
      _emit(
        FlowRunnerState.error(
          flow: flow,
          failedStepIndex: 0,
          completedSteps: const [],
          errorMessage: e.toString(),
        ),
      );
      return;
    }
    if (startIndex < 0 || startIndex >= expanded.steps.length) return;

    final context = FlowExecutionContext();
    for (final step in priorSteps) {
      context.addResult(step);
    }
    await _runFrom(expanded, context, startIndex: startIndex);
  }

  Future<void> _runFrom(
    FlowDefinition flow,
    FlowExecutionContext context, {
    required int startIndex,
  }) async {
    _lastFlow = flow;
    final completed = List<StepResult>.from(context.steps);

    for (var i = startIndex; i < flow.steps.length; i++) {
      if (_stopRequested) {
        await _drainRemaining(
          flow: flow,
          fromIndex: i,
          completed: completed,
          context: context,
          skipReason: 'Stopped by user',
        );
        _emitFinished(flow, context, completed);
        return;
      }

      final halt = await _runStep(
        flow: flow,
        step: flow.steps[i],
        index: i,
        context: context,
        completed: completed,
      );
      if (halt != null) {
        await _drainRemaining(
          flow: flow,
          fromIndex: i + 1,
          completed: completed,
          context: context,
          skipReason: halt.skipReason,
        );
        _emitFinished(flow, context, completed, halt: halt, failedIndex: i);
        return;
      }

      final skipTo = _applySkipGroupIfNeeded(
        flow: flow,
        gateIndex: i,
        completed: completed,
        context: context,
      );
      if (skipTo != null) {
        i = skipTo - 1;
      }
    }

    _emitFinished(flow, context, completed);
  }

  /// When the last result has `skipGroup: true`, marks later steps that share
  /// the gate step's [FlowStep.group] as skipped. Returns the next index to
  /// run, or null when nothing was skipped.
  int? _applySkipGroupIfNeeded({
    required FlowDefinition flow,
    required int gateIndex,
    required List<StepResult> completed,
    required FlowExecutionContext context,
  }) {
    if (completed.isEmpty) return null;
    final result = completed.last;
    if (result.rawResult['skipGroup'] != true) return null;
    final group = flow.steps[gateIndex].group;
    if (group == null || group.isEmpty) return null;
    final reason =
        result.rawResult['message'] as String? ??
        'Skipped: group "$group" already satisfied';
    return _skipRemainingInGroup(
      flow: flow,
      fromIndex: gateIndex + 1,
      group: group,
      completed: completed,
      context: context,
      skipReason: reason,
    );
  }

  int _skipRemainingInGroup({
    required FlowDefinition flow,
    required int fromIndex,
    required String group,
    required List<StepResult> completed,
    required FlowExecutionContext context,
    required String skipReason,
  }) {
    var j = fromIndex;
    while (j < flow.steps.length && flow.steps[j].group == group) {
      _storeResult(
        context: context,
        completed: completed,
        replacePrevious: false,
        result: StepResult(
          rawResult: {},
          extracted: {},
          resolvedParams: {},
          errorMessage: skipReason,
          outcome: StepOutcome.skipped,
        ),
      );
      _emitStepCompleted(flow, j, completed);
      j++;
    }
    return j;
  }

  Future<_Halt?> _runStep({
    required FlowDefinition flow,
    required FlowStep step,
    required int index,
    required FlowExecutionContext context,
    required List<StepResult> completed,
  }) async {
    final maxAttempts = 1 + (step.retry < 0 ? 0 : step.retry);
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      final isLastAttempt = attempt == maxAttempts - 1;
      final halt = await _runStepOnce(
        flow: flow,
        step: step,
        index: index,
        context: context,
        completed: completed,
        attempt: attempt,
        replacePrevious: attempt > 0,
        markFlakyOnSuccess: attempt > 0,
      );
      if (halt == null) return null;
      if (halt.asError && !isLastAttempt && !step.continueOnFail) {
        // Drop the failed attempt from context so the retry replaces it.
        continue;
      }
      return halt;
    }
    return null;
  }

  Future<_Halt?> _runStepOnce({
    required FlowDefinition flow,
    required FlowStep step,
    required int index,
    required FlowExecutionContext context,
    required List<StepResult> completed,
    required int attempt,
    required bool replacePrevious,
    required bool markFlakyOnSuccess,
  }) async {
    _emit(
      FlowRunnerState.running(
        flow: flow,
        currentStepIndex: index,
        completedSteps: List.unmodifiable(completed),
      ),
    );

    // Whatever the last step found is not evidence about this one. A retry
    // counts as a step of its own here: the attempt that failed left a rect
    // and a candidate list behind it.
    if (step.action.startsWith('ui.')) UiDriver.beginStep();

    final startedAt = DateTime.now();
    Map<String, dynamic> resolvedParams = {};

    // Stopping the capture twice is not the no-op the default makes it look.
    // The success path stops it as soon as the handler returns, and anything
    // after that — the snapshot, extract, expect — can still throw into the
    // catch below, which used to stop it again. A host interceptor that
    // uninstalls its client on stop then throws *inside the catch*, and its
    // error replaces the failure the step was reporting.
    var capturing = false;
    var curl = const <String>[];
    List<String> stopCapture() {
      if (capturing) {
        capturing = false;
        curl = FlowTraffic.capture.stop();
      }
      return curl;
    }

    try {
      final preconditionFailure = FlowPreconditionEvaluator.evaluate(
        step.require,
        context,
      );
      if (preconditionFailure != null) {
        _storeResult(
          context: context,
          completed: completed,
          replacePrevious: replacePrevious,
          result: StepResult(
            rawResult: {},
            extracted: {},
            resolvedParams: {},
            duration: DateTime.now().difference(startedAt),
            errorMessage: preconditionFailure.message,
            outcome: StepOutcome.blocked,
          ),
        );
        _emitStepCompleted(flow, index, completed);
        if (step.continueOnFail) return null;
        return _Halt(
          asError: false,
          message: preconditionFailure.message,
          skipReason:
              'Not executed: step ${index + 1} ("${step.name}") was '
              'blocked — ${preconditionFailure.message}',
        );
      }

      final whenSkip = await _evaluateWhenGate(
        step: step,
        startedAt: startedAt,
        replacePrevious: replacePrevious,
        context: context,
        completed: completed,
        flow: flow,
        index: index,
      );
      if (whenSkip) return null;

      final handler = FlowHandlerRegistry.instance.get(step.action);
      resolvedParams = FlowParameterInterpolator.interpolate(
        step.params,
        context,
        where: 'step "${step.id}"',
      );
      FlowTraffic.capture.start();
      capturing = true;
      final rawResult = await _withDeadline(
        step,
        () => _invokeWithRepeat(
          step: step,
          handler: handler,
          resolvedParams: resolvedParams,
          context: context,
        ),
      );
      final curlCommands = stopCapture();
      final duration = DateTime.now().difference(startedAt);
      final extracted = FlowExecutionContext.extractFields(
        rawResult,
        step.extract,
      );

      // curl / curlCommands sit beside the handler result for expect paths.
      final expectPayload = <String, dynamic>{
        ...rawResult,
        'curlCommands': curlCommands,
        'curl': curlCommands.join('\n\n'),
      };
      final expectationFailure = FlowPreconditionEvaluator.evaluateOnResult(
        step.expect,
        expectPayload,
      );
      if (expectationFailure != null) {
        final failContext = await _captureUiFailContext(step.action);
        _storeResult(
          context: context,
          completed: completed,
          replacePrevious: replacePrevious,
          result: StepResult(
            rawResult: rawResult,
            extracted: extracted,
            resolvedParams: resolvedParams,
            curlCommands: curlCommands,
            duration: duration,
            errorMessage: expectationFailure.message,
            outcome: StepOutcome.failed,
            screenshot: failContext.screenshot,
            beforeScreenshot: failContext.beforeScreenshot,
            targetRect: failContext.targetRect,
            matchCandidates: failContext.matchCandidates,
            visibleKeys: failContext.visibleKeys,
            visibleTexts: failContext.visibleTexts,
            screenLines: failContext.screenLines,
          ),
        );
        return _haltOrContinue(
          step: step,
          index: index,
          flow: flow,
          completed: completed,
          message: expectationFailure.message,
        );
      }

      final snapshot = await _captureUiStepSnapshot(step.action);
      _storeResult(
        context: context,
        completed: completed,
        replacePrevious: replacePrevious,
        result: StepResult(
          rawResult: rawResult,
          extracted: extracted,
          resolvedParams: resolvedParams,
          curlCommands: curlCommands,
          duration: duration,
          outcome: markFlakyOnSuccess ? StepOutcome.flaky : StepOutcome.success,
          screenshot: snapshot.screenshot,
          targetRect: snapshot.targetRect,
          matchCandidates: snapshot.matchCandidates,
        ),
      );
      _emitStepCompleted(flow, index, completed);
      return null;
    } catch (e) {
      final curlCommands = stopCapture();
      final duration = DateTime.now().difference(startedAt);
      if (e is UiFlowStopped) {
        const message = 'Stopped by user';
        _storeResult(
          context: context,
          completed: completed,
          replacePrevious: replacePrevious,
          result: StepResult(
            rawResult: {},
            extracted: {},
            resolvedParams: resolvedParams,
            curlCommands: curlCommands,
            duration: duration,
            errorMessage: message,
            outcome: StepOutcome.skipped,
          ),
        );
        return _Halt(
          asError: false,
          message: message,
          skipReason:
              'Not executed: step ${index + 1} ("${step.name}") was '
              'stopped by user',
        );
      }
      final errorMessage = _extractErrorMessage(e);
      final failContext = await _captureUiFailContext(
        step.action,
        finder: e is UiFinderNotFound ? e.params : null,
        originalParams: step.params,
      );
      _storeResult(
        context: context,
        completed: completed,
        replacePrevious: replacePrevious,
        result: StepResult(
          rawResult: {},
          extracted: {},
          resolvedParams: resolvedParams,
          curlCommands: curlCommands,
          duration: duration,
          errorMessage: errorMessage,
          outcome: StepOutcome.failed,
          screenshot: failContext.screenshot,
          beforeScreenshot: failContext.beforeScreenshot,
          targetRect: failContext.targetRect,
          matchCandidates: failContext.matchCandidates,
          visibleKeys: failContext.visibleKeys,
          visibleTexts: failContext.visibleTexts,
          screenLines: failContext.screenLines,
          selectorRepair: failContext.selectorRepair,
        ),
      );
      return _haltOrContinue(
        step: step,
        index: index,
        flow: flow,
        completed: completed,
        message: errorMessage,
      );
    }
  }

  /// Returns true when the step was skipped by [FlowStep.when].
  Future<bool> _evaluateWhenGate({
    required FlowStep step,
    required DateTime startedAt,
    required bool replacePrevious,
    required FlowExecutionContext context,
    required List<StepResult> completed,
    required FlowDefinition flow,
    required int index,
  }) async {
    final gate = step.when;
    if (gate == null) return false;

    final hasPlatform = gate.platforms != null && gate.platforms!.isNotEmpty;
    final hasVisible = gate.visible != null;
    final hasNotVisible = gate.notVisible != null;
    if (hasVisible && hasNotVisible) {
      throw StateError(
        'Step "${step.id}" when cannot set both visible and notVisible',
      );
    }
    if (!hasPlatform && !hasVisible && !hasNotVisible) {
      throw StateError(
        'Step "${step.id}" when requires platform and/or '
        'visible or notVisible',
      );
    }

    // All listed conditions AND: platform first (no UI wait), then finder.
    if (hasPlatform &&
        !gate.matchesPlatform(FlowStepWhen.currentPlatformId())) {
      const message = 'Skipped: when.platform not met';
      _storeSkippedWhen(
        context: context,
        completed: completed,
        replacePrevious: replacePrevious,
        flow: flow,
        index: index,
        startedAt: startedAt,
        gate: gate,
        message: message,
      );
      return true;
    }

    if (!hasVisible && !hasNotVisible) return false;

    final finderRaw = hasVisible ? gate.visible! : gate.notVisible!;
    final finder = Map<String, dynamic>.from(
      FlowParameterInterpolator.interpolate(
        finderRaw,
        context,
        where: 'the "when" of step "${step.id}"',
      ),
    );
    final met = await UiDriver.probe(
      finder: finder,
      expectVisible: hasVisible,
      timeoutSeconds: gate.timeoutSeconds,
    );
    if (met) return false;

    const message = 'Skipped: when not met';
    _storeSkippedWhen(
      context: context,
      completed: completed,
      replacePrevious: replacePrevious,
      flow: flow,
      index: index,
      startedAt: startedAt,
      gate: gate,
      message: message,
    );
    return true;
  }

  void _storeSkippedWhen({
    required FlowExecutionContext context,
    required List<StepResult> completed,
    required bool replacePrevious,
    required FlowDefinition flow,
    required int index,
    required DateTime startedAt,
    required FlowStepWhen gate,
    required String message,
  }) {
    _storeResult(
      context: context,
      completed: completed,
      replacePrevious: replacePrevious,
      result: StepResult(
        rawResult: {if (gate.skipGroup) 'skipGroup': true, 'message': message},
        extracted: {},
        resolvedParams: {},
        duration: DateTime.now().difference(startedAt),
        errorMessage: message,
        outcome: StepOutcome.skipped,
      ),
    );
    _emitStepCompleted(flow, index, completed);
  }

  /// How long [step] may take, or null when nothing set a ceiling.
  ///
  /// A step's own `timeoutSeconds` wins over [UiFlowConfig.stepTimeout]; a
  /// step that waits for a person has no deadline at all.
  static Duration? deadlineFor(FlowStep step) {
    if (fannyHumanGatedActions.contains(step.action)) return null;
    final own = step.timeoutSeconds;
    if (own != null) {
      return own <= 0 ? null : Duration(milliseconds: (own * 1000).round());
    }
    return UiFlowConfig.stepTimeout;
  }

  /// Runs [work] and gives up on it after [deadlineFor].
  ///
  /// The deadline is read from `DateTime.now()` and polled, never handed to
  /// `Future.timeout`: a widget test drives a fake clock, so a timer-based
  /// budget would fire a few hundred pumps into a step that has taken no
  /// real time at all — and a CI gate reaches that in seconds. The poll is
  /// awaited in line, so nothing is left pending behind a finished step.
  ///
  /// Dart cannot cancel a future, so [work] keeps running after this
  /// returns. The step is already failed and says what it waited for.
  static Future<Map<String, dynamic>> _withDeadline(
    FlowStep step,
    Future<Map<String, dynamic>> Function() work,
  ) async {
    final deadline = deadlineFor(step);
    if (deadline == null) return work();

    Map<String, dynamic>? value;
    Object? error;
    StackTrace? stack;
    var done = false;
    unawaited(
      work().then(
        (result) {
          value = result;
          done = true;
        },
        onError: (Object e, StackTrace s) {
          error = e;
          stack = s;
          done = true;
        },
      ),
    );

    final giveUpAt = DateTime.now().add(deadline);
    while (!done) {
      if (DateTime.now().isAfter(giveUpAt)) {
        throw TimeoutException(
          'Step "${step.id}" (${step.action}) did not return in '
          '${_describe(deadline)}. Raise it with "timeoutSeconds" on the '
          'step, or UiFlowConfig.stepTimeout for every step.',
          deadline,
        );
      }
      await Future<void>.delayed(const Duration(milliseconds: 25));
    }

    if (error != null) Error.throwWithStackTrace(error!, stack!);
    return value!;
  }

  static String _describe(Duration deadline) {
    final seconds = deadline.inMilliseconds / 1000;
    return seconds == seconds.roundToDouble()
        ? '${seconds.round()}s'
        : '${seconds}s';
  }

  Future<Map<String, dynamic>> _invokeWithRepeat({
    required FlowStep step,
    required AsyncHandler handler,
    required Map<String, dynamic> resolvedParams,
    required FlowExecutionContext context,
  }) async {
    final repeat = step.repeat;
    if (repeat == null) {
      return handler(resolvedParams);
    }

    final hasTimes = repeat.times != null;
    final hasWhile = repeat.whileVisible != null;
    if (hasTimes == hasWhile) {
      throw StateError(
        'Step "${step.id}" repeat requires exactly one of '
        'times or whileVisible',
      );
    }

    if (hasTimes) {
      final times = repeat.times!;
      if (times < 1) {
        throw StateError('Step "${step.id}" repeat.times must be ≥ 1');
      }
      Map<String, dynamic> last = {};
      for (var i = 0; i < times; i++) {
        last = await handler(resolvedParams);
      }
      return {...last, 'iterations': times};
    }

    final whileFinder = Map<String, dynamic>.from(
      FlowParameterInterpolator.interpolate(
        repeat.whileVisible!,
        context,
        where: 'the "repeat" of step "${step.id}"',
      ),
    );
    final max = repeat.max < 1 ? 20 : repeat.max;
    Map<String, dynamic> last = {};
    var iterations = 0;
    while (iterations < max) {
      final stillVisible = await UiDriver.probe(
        finder: whileFinder,
        expectVisible: true,
      );
      if (!stillVisible) break;
      last = await handler(resolvedParams);
      iterations++;
    }
    return {...last, 'iterations': iterations};
  }

  static Future<UiFailContext> _captureUiFailContext(
    String action, {
    Map<String, dynamic>? finder,
    Map<String, dynamic>? originalParams,
  }) async {
    if (!action.startsWith('ui.')) {
      return const UiFailContext();
    }
    return UiDriver.captureFailContext(
      finder: finder,
      originalParams: originalParams,
      action: action,
    );
  }

  static Future<UiStepSnapshot> _captureUiStepSnapshot(String action) async {
    if (!action.startsWith('ui.')) {
      return const UiStepSnapshot();
    }
    return UiDriver.captureStepSnapshot();
  }

  _Halt? _haltOrContinue({
    required FlowStep step,
    required int index,
    required FlowDefinition flow,
    required List<StepResult> completed,
    required String message,
  }) {
    if (step.continueOnFail) {
      _emitStepCompleted(flow, index, completed);
      return null;
    }
    return _Halt(
      asError: true,
      message: message,
      skipReason:
          'Not executed: step ${index + 1} ("${step.name}") failed — $message',
    );
  }

  /// After Stop or a hard abort, run [FlowStep.alwaysRun] steps and skip
  /// the rest. Failures inside those steps stay on the step and do not
  /// cancel the remaining cleanup.
  Future<void> _drainRemaining({
    required FlowDefinition flow,
    required int fromIndex,
    required List<StepResult> completed,
    required FlowExecutionContext context,
    required String skipReason,
  }) async {
    for (var j = fromIndex; j < flow.steps.length; j++) {
      final step = flow.steps[j];
      if (step.alwaysRun) {
        await _runStep(
          flow: flow,
          step: step,
          index: j,
          context: context,
          completed: completed,
        );
        final skipTo = _applySkipGroupIfNeeded(
          flow: flow,
          gateIndex: j,
          completed: completed,
          context: context,
        );
        if (skipTo != null) {
          j = skipTo - 1;
        }
        continue;
      }
      _storeResult(
        context: context,
        completed: completed,
        replacePrevious: false,
        result: StepResult(
          rawResult: {},
          extracted: {},
          resolvedParams: {},
          errorMessage: skipReason,
          outcome: StepOutcome.skipped,
        ),
      );
      _emitStepCompleted(flow, j, completed);
    }
  }

  void _storeResult({
    required FlowExecutionContext context,
    required List<StepResult> completed,
    required StepResult result,
    required bool replacePrevious,
  }) {
    if (replacePrevious && completed.isNotEmpty) {
      completed.removeLast();
    }
    if (replacePrevious) {
      completed.add(result);
      context.steps.clear();
      context.vars.clear();
      for (final prior in completed) {
        context.addResult(prior);
      }
      return;
    }
    context.addResult(result);
    completed.add(result);
  }

  void _emitStepCompleted(
    FlowDefinition flow,
    int index,
    List<StepResult> completed,
  ) {
    _emit(
      FlowRunnerState.stepCompleted(
        flow: flow,
        completedStepIndex: index,
        completedSteps: List.unmodifiable(completed),
      ),
    );
  }

  void _emitFinished(
    FlowDefinition flow,
    FlowExecutionContext context,
    List<StepResult> completed, {
    _Halt? halt,
    int? failedIndex,
  }) {
    _lastContext = context;
    if (halt != null && halt.asError) {
      _emit(
        FlowRunnerState.error(
          flow: flow,
          failedStepIndex: failedIndex!,
          completedSteps: List.unmodifiable(completed),
          errorMessage: halt.message,
        ),
      );
      return;
    }
    _emit(
      FlowRunnerState.flowCompleted(
        flow: flow,
        completedSteps: List.unmodifiable(completed),
      ),
    );
  }

  void resetFlow() {
    _clearStop();
    UiDriver.resume();
    _lastFlow = null;
    _lastContext = null;
    _emit(const FlowRunnerState.idle());
  }

  /// Restores a finished run so Fanny flow can show it and rerun from a step.
  void adopt(FlowRunnerState state) {
    final flow = switch (state) {
      FlowRunnerStateIdle() => null,
      FlowRunnerStateRunning(:final flow) => flow,
      FlowRunnerStateStepCompleted(:final flow) => flow,
      FlowRunnerStateFlowCompleted(:final flow) => flow,
      FlowRunnerStateError(:final flow) => flow,
    };
    if (flow == null) return;

    final steps = switch (state) {
      FlowRunnerStateIdle() => const <StepResult>[],
      FlowRunnerStateRunning(:final completedSteps) => completedSteps,
      FlowRunnerStateStepCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateFlowCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateError(:final completedSteps) => completedSteps,
    };

    _clearStop();
    _lastFlow = flow;
    final context = FlowExecutionContext();
    for (final step in steps) {
      context.addResult(step);
    }
    _lastContext = context;
    _emit(state);
  }

  /// Swaps the active flow after a session selector repair without clearing
  /// the current outcome. Later [rerunFrom] / [retryFailedStep] use [flow].
  void adoptSessionFlow(FlowDefinition flow) {
    _lastFlow = flow;
    switch (_state) {
      case FlowRunnerStateError(
        :final failedStepIndex,
        :final completedSteps,
        :final errorMessage,
      ):
        _emit(
          FlowRunnerState.error(
            flow: flow,
            failedStepIndex: failedStepIndex,
            completedSteps: completedSteps,
            errorMessage: errorMessage,
          ),
        );
      case FlowRunnerStateFlowCompleted(:final completedSteps):
        _emit(
          FlowRunnerState.flowCompleted(
            flow: flow,
            completedSteps: completedSteps,
          ),
        );
      case FlowRunnerStateRunning(
        :final currentStepIndex,
        :final completedSteps,
      ):
        _emit(
          FlowRunnerState.running(
            flow: flow,
            currentStepIndex: currentStepIndex,
            completedSteps: completedSteps,
          ),
        );
      case FlowRunnerStateStepCompleted(
        :final completedStepIndex,
        :final completedSteps,
      ):
        _emit(
          FlowRunnerState.stepCompleted(
            flow: flow,
            completedStepIndex: completedStepIndex,
            completedSteps: completedSteps,
          ),
        );
      case FlowRunnerStateIdle():
        break;
    }
  }

  /// Formats HTTP client errors that expose `response` and `message`.
  ///
  /// Any other error is [Object.toString]. No HTTP package is required.
  static String _extractErrorMessage(Object e) {
    try {
      final dynamic error = e;
      final dynamic response = error.response;
      if (response == null) return e.toString();
      final status = response.statusCode;
      final data = response.data;

      String? body;
      if (data is Map && data.isNotEmpty) {
        final msg =
            data['message'] ?? data['error'] ?? data['detail'] ?? data['title'];
        body = msg?.toString() ?? jsonEncode(data);
      } else if (data is String && data.isNotEmpty) {
        body = data;
      }

      if (body != null) {
        return status != null ? 'HTTP $status: $body' : body;
      }
      if (status != null) {
        final message = error.message?.toString();
        final typeName = error.type?.name?.toString() ?? '';
        return 'HTTP $status: ${message ?? typeName}';
      }
      return error.message?.toString() ?? e.toString();
    } catch (_) {
      return e.toString();
    }
  }
}

class _Halt {
  const _Halt({
    required this.asError,
    required this.message,
    required this.skipReason,
  });

  final bool asError;
  final String message;
  final String skipReason;
}
