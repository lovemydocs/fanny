import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fanny/src/ui/flow_runner_scope.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_cubit.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/engine/fanny_assets.dart';
import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/engine/flow_step_expander.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/flow_execution_panel.dart';
import 'package:fanny/src/ui/flow_failure_report.dart';
import 'package:fanny/src/ui/flow_list_panel.dart';
import 'package:fanny/src/ui/ui_flow_handoff.dart';
import 'package:fanny/src/ui/ui_flow_launcher.dart';

/// Catalog and runner UI for JSON flows under [FannyAssets.prefixes].
///
/// Open from a debug menu after registering handlers and host hooks.
class FlowRunnerPage extends StatefulWidget {
  const FlowRunnerPage({super.key});

  /// Next open shows the flow list, not the UI run that just finished.
  static void openFresh() => UiFlowHandoff.openFresh();

  @override
  State<FlowRunnerPage> createState() => _FlowRunnerPageState();
}

class _FlowRunnerPageState extends State<FlowRunnerPage> {
  static const _narrowBreakpoint = 700.0;

  late final Future<List<FlowDefinition>> _loadFlows;
  FlowDefinition? _selectedFlow;
  bool _isRunningAllFlows = false;
  bool _stopAllRequested = false;
  int? _runAllCurrentIndex;
  int? _runAllTotal;
  final Map<String, FlowRunnerState> _flowStateById = {};

  FlowRunnerState? _adoptOnCreate;
  FlowRunnerCubit? _cubit;
  int _appliedGeneration = -1;

  @override
  void initState() {
    super.initState();
    _loadFlows = _loadAllFlows();
    _applyHandoff();
    UiFlowHandoff.generation.addListener(_onHandoff);
  }

  @override
  void dispose() {
    UiFlowHandoff.generation.removeListener(_onHandoff);
    final cubit = _cubit;
    if (cubit != null) {
      cubit.removeListener(_onCubitState);
      cubit.close();
    }
    _cubit = null;
    super.dispose();
  }

  FlowRunnerCubit _ensureCubit() {
    final existing = _cubit;
    if (existing != null) return existing;
    final cubit = FlowRunnerCubit();
    _cubit = cubit;
    cubit.addListener(_onCubitState);
    final pending = _adoptOnCreate;
    if (pending != null) cubit.adopt(pending);
    return cubit;
  }

  void _onCubitState() {
    final cubit = _cubit;
    if (cubit == null || !mounted) return;
    final state = cubit.state;
    final flowId = _flowIdFromState(state);
    if (flowId == null) return;
    setState(() => _flowStateById[flowId] = state);
  }

  void _onHandoff() {
    if (!mounted) return;
    _applyHandoff();
    setState(() {});
    final pending = _adoptOnCreate;
    final cubit = _cubit;
    if (cubit == null) return;
    if (pending != null) {
      cubit.adopt(pending);
    } else {
      cubit.resetFlow();
    }
  }

  void _applyHandoff() {
    final generation = UiFlowHandoff.generation.value;
    if (_appliedGeneration == generation) return;
    _appliedGeneration = generation;

    final batch = UiFlowHandoff.pendingBatch;
    final showSummary = UiFlowHandoff.showBatchSummary;
    if (batch != null && batch.isNotEmpty) {
      _flowStateById.addAll(batch);
      final lastId = batch.keys.last;
      _selectedFlow = null;
      _adoptOnCreate = batch[lastId];
      if (showSummary) {
        final elapsed = UiFlowHandoff.batchElapsed;
        final snapshot = Map<String, FlowRunnerState>.from(batch);
        _scheduleBatchSummary(snapshot, elapsed, generation);
      } else {
        UiFlowHandoff.pendingBatch = null;
      }
      return;
    }

    final pending = UiFlowHandoff.pending;
    final flow = pending == null ? null : flowFromRunnerState(pending);
    if (pending != null && flow != null) {
      _selectedFlow = flow;
      _flowStateById[flow.id] = pending;
      _adoptOnCreate = pending;
    } else {
      _selectedFlow = null;
      _adoptOnCreate = null;
    }
  }

  void _scheduleBatchSummary(
    Map<String, FlowRunnerState> batch,
    Duration? elapsed,
    int generation, {
    int attempt = 0,
  }) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (UiFlowHandoff.generation.value != generation) return;
      if (!UiFlowHandoff.showBatchSummary) return;
      final route = ModalRoute.of(context);
      // A route push can swallow a dialog opened before this page is current.
      if (route != null && !route.isCurrent && attempt < 20) {
        _scheduleBatchSummary(batch, elapsed, generation, attempt: attempt + 1);
        return;
      }
      UiFlowHandoff.showBatchSummary = false;
      UiFlowHandoff.pendingBatch = null;
      UiFlowHandoff.batchElapsed = null;
      _showBatchSummaryFromStates(batch, elapsed: elapsed);
    });
  }

  Future<void> _showBatchSummaryFromStates(
    Map<String, FlowRunnerState> states, {
    Duration? elapsed,
  }) async {
    final results = <_FlowRunSummary>[];
    for (final entry in states.entries) {
      final state = entry.value;
      final flow = flowFromRunnerState(state);
      if (flow == null) continue;
      results.add(_FlowRunSummary.fromState(flow, state));
    }
    if (results.isEmpty || !mounted) return;
    await _showRunAllSummary(
      context,
      results,
      stoppedAfter: null,
      total: results.length,
      elapsed: elapsed,
    );
  }

  Future<List<FlowDefinition>> _loadAllFlows() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final keys = manifest
        .listAssets()
        .where(
          (k) => k.endsWith('.json') && FannyAssets.prefixes.any(k.startsWith),
        )
        .toList();

    final flows = <FlowDefinition>[];
    for (final key in keys) {
      final content = await rootBundle.loadString(key);
      final decoded = jsonDecode(content) as Map<String, dynamic>;
      for (final raw in decoded['flows'] as List<dynamic>) {
        flows.add(FlowDefinitionJson.fromJson(raw as Map<String, dynamic>));
      }
    }
    FlowCatalog.replace(flows);
    return flows;
  }

  FlowDefinition _displayFlow(
    FlowDefinition selected,
    FlowRunnerState resolved,
  ) {
    return switch (resolved) {
      FlowRunnerStateRunning(:final flow) => flow,
      FlowRunnerStateStepCompleted(:final flow) => flow,
      FlowRunnerStateFlowCompleted(:final flow) => flow,
      FlowRunnerStateError(:final flow) => flow,
      FlowRunnerStateIdle() => FlowStepExpander.tryExpand(selected),
    };
  }

  Future<void> _runAllFlowsSequentially(
    BuildContext context,
    List<FlowDefinition> flows,
    FlowRunnerCubit cubit,
  ) async {
    if (_isRunningAllFlows || flows.isEmpty) return;
    if (UiFlowLauncher.isActive) return;

    final uiFlows = flows.where((flow) => flow.isUiFlow).toList();
    final mwFlows = flows.where((flow) => !flow.isUiFlow).toList();

    // UI flows must leave Fanny and start from Home between each run.
    if (uiFlows.isNotEmpty && mwFlows.isEmpty) {
      setState(() {
        _isRunningAllFlows = true;
        _stopAllRequested = false;
        _runAllCurrentIndex = 0;
        _runAllTotal = uiFlows.length;
        _selectedFlow = null;
      });
      try {
        await UiFlowLauncher.launchBatch(context: context, flows: uiFlows);
      } finally {
        // Page is usually disposed after leaveShell; guard for in-place apps.
        if (mounted) {
          setState(() {
            _isRunningAllFlows = false;
            _stopAllRequested = false;
            _runAllCurrentIndex = null;
            _runAllTotal = null;
          });
        }
      }
      return;
    }

    setState(() {
      _isRunningAllFlows = true;
      _stopAllRequested = false;
      _runAllCurrentIndex = 0;
      _runAllTotal = flows.length;
    });
    final results = <_FlowRunSummary>[];
    var stopped = false;
    final watch = Stopwatch()..start();

    try {
      for (var i = 0; i < flows.length; i++) {
        if (_stopAllRequested) break;
        final flow = flows[i];
        if (!mounted || !context.mounted) return;
        if (flow.isUiFlow) {
          // Mixed MW+UI: run remaining UI as a Home-reset batch and stop.
          final rest = flows.sublist(i).where((f) => f.isUiFlow).toList();
          await UiFlowLauncher.launchBatch(context: context, flows: rest);
          return;
        }
        setState(() {
          _selectedFlow = flow;
          _runAllCurrentIndex = i;
        });
        await cubit.runFlow(flow);
        _cacheCurrentStateForFlow(flow.id, cubit.state);
        results.add(_FlowRunSummary.fromState(flow, cubit.state));
      }
    } finally {
      watch.stop();
      stopped = _stopAllRequested;
      if (mounted) {
        setState(() {
          _isRunningAllFlows = false;
          _stopAllRequested = false;
          _runAllCurrentIndex = null;
          _runAllTotal = null;
        });
      }
    }

    if (!mounted || !context.mounted || results.isEmpty) return;
    await _showRunAllSummary(
      context,
      results,
      stoppedAfter: stopped ? results.length : null,
      total: flows.length,
      elapsed: watch.elapsed,
    );
  }

  void _requestStop(FlowRunnerCubit cubit) {
    if (_isRunningAllFlows) {
      setState(() => _stopAllRequested = true);
    }
    cubit.stop();
  }

  Future<void> _showRunAllSummary(
    BuildContext context,
    List<_FlowRunSummary> results, {
    int? stoppedAfter,
    required int total,
    Duration? elapsed,
  }) async {
    final passed = results.where((r) => r.kind == _SummaryKind.passed).length;
    final failed = results.where((r) => r.kind == _SummaryKind.failed).length;
    final blocked = results.where((r) => r.kind == _SummaryKind.blocked).length;
    final issues = results
        .where((r) => r.kind != _SummaryKind.passed)
        .toList(growable: false);
    final copyText = _formatRunAllSummaryCopy(
      passed: passed,
      failed: failed,
      blocked: blocked,
      results: results,
      stoppedAfter: stoppedAfter,
      total: total,
      elapsed: elapsed,
    );
    final failuresCopy = _formatRunAllFailuresCopy(results);

    await showDialog<void>(
      context: context,
      useRootNavigator: true,
      builder: (dialogContext) => FannyDialog(
        titleText: 'Run All summary',
        maxWidth: 560,
        cancelableDialog: true,
        primaryButtonText: 'Close',
        secondaryButtonText: failuresCopy == null
            ? 'Copy summary'
            : 'Copy failures',
        onTapPrimaryButton: () => Navigator.of(dialogContext).pop(),
        onTapSecondaryButton: () async {
          final text = failuresCopy ?? copyText;
          await Clipboard.setData(ClipboardData(text: text));
          if (!dialogContext.mounted) return;
          showFannyNotice(
            dialogContext,
            title: failuresCopy == null ? 'Summary copied' : 'Failures copied',
            duration: const Duration(seconds: 2),
          );
        },
        body: _RunAllSummaryBody(
          passed: passed,
          failed: failed,
          blocked: blocked,
          issues: issues,
          stoppedAfter: stoppedAfter,
          total: total,
          elapsed: elapsed,
        ),
      ),
    );
  }

  static String? _formatRunAllFailuresCopy(List<_FlowRunSummary> results) {
    final parts = <String>[];
    for (final result in results) {
      if (result.kind == _SummaryKind.passed) continue;
      final state = result.state;
      if (state == null) continue;
      final report = FlowFailureReport.forRun(result.flow, state);
      if (report == null) continue;
      parts.add(report);
    }
    if (parts.isEmpty) return null;
    return parts.join('\n\n---\n\n');
  }

  static List<StepResult> _priorStepsForRerun(
    FlowRunnerState state,
    int startIndex,
  ) {
    final completed = switch (state) {
      FlowRunnerStateIdle() => const <StepResult>[],
      FlowRunnerStateRunning(:final completedSteps) => completedSteps,
      FlowRunnerStateStepCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateFlowCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateError(:final completedSteps) => completedSteps,
    };
    if (startIndex <= 0 || completed.isEmpty) return const [];
    final end = startIndex < completed.length ? startIndex : completed.length;
    return completed.sublist(0, end);
  }

  static String _formatRunElapsed(Duration duration) {
    final minutes = duration.inMinutes;
    final seconds = duration.inSeconds % 60;
    if (minutes > 0) {
      return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
    }
    if (duration.inSeconds > 0) return '${duration.inSeconds}s';
    return '${duration.inMilliseconds} ms';
  }

  static String _formatRunAllSummaryCopy({
    required int passed,
    required int failed,
    required int blocked,
    required List<_FlowRunSummary> results,
    int? stoppedAfter,
    required int total,
    Duration? elapsed,
  }) {
    final buffer = StringBuffer()..writeln('Run All summary');
    if (stoppedAfter != null) {
      buffer.writeln('Stopped after $stoppedAfter of $total');
    }
    buffer.writeln('Passed $passed · Failed $failed · Blocked $blocked');
    if (elapsed != null) {
      buffer.writeln('Elapsed ${_formatRunElapsed(elapsed)}');
    }
    if (results.isEmpty) return buffer.toString().trimRight();

    buffer.writeln();
    for (final result in results) {
      final label = switch (result.kind) {
        _SummaryKind.passed => 'PASSED',
        _SummaryKind.failed => 'FAILED',
        _SummaryKind.blocked => 'BLOCKED',
        _SummaryKind.stopped => 'STOPPED',
      };
      buffer.writeln('[$label] ${result.flowName}: ${result.message}');
    }
    return buffer.toString().trimRight();
  }

  void _cacheCurrentStateForFlow(String flowId, FlowRunnerState state) {
    final stateFlowId = _flowIdFromState(state);
    if (stateFlowId == flowId) {
      setState(() => _flowStateById[flowId] = state);
    }
  }

  String? _flowIdFromState(FlowRunnerState state) => switch (state) {
    FlowRunnerStateRunning(flow: final flow) => flow.id,
    FlowRunnerStateStepCompleted(flow: final flow) => flow.id,
    FlowRunnerStateFlowCompleted(flow: final flow) => flow.id,
    FlowRunnerStateError(flow: final flow) => flow.id,
    FlowRunnerStateIdle() => null,
  };

  FlowRunnerState _resolveStateForSelectedFlow(
    FlowRunnerState currentState,
    FlowDefinition selectedFlow,
  ) {
    final currentFlowId = _flowIdFromState(currentState);
    if (currentFlowId == selectedFlow.id) return currentState;
    return _flowStateById[selectedFlow.id] ?? const FlowRunnerState.idle();
  }

  Future<void> _confirmAndResetAll(FlowRunnerCubit cubit) async {
    if (_isRunningAllFlows) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => FannyDialog(
        titleText: 'Reset results?',
        bodyText:
            'Clears run results on this screen. It does not undo any '
            'calls already made.',
        primaryButtonText: 'Reset',
        secondaryButtonText: 'Cancel',
        cancelableDialog: true,
        onTapPrimaryButton: () => Navigator.of(dialogContext).pop(true),
        onTapSecondaryButton: () => Navigator.of(dialogContext).pop(false),
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _flowStateById.clear();
    });
    cubit.resetFlow();
  }

  Future<void> _confirmAndRun(
    FlowDefinition flow,
    FlowRunnerCubit cubit,
  ) async {
    if (_isRunningAllFlows) return;
    if (UiFlowLauncher.isActive) return;

    if (flow.isUiFlow) {
      if (!mounted) return;
      setState(() => _selectedFlow = null);
      await UiFlowLauncher.launch(context: context, flow: flow);
      return;
    }

    setState(() => _selectedFlow = flow);
    await cubit.runFlow(flow);
    _cacheCurrentStateForFlow(flow.id, cubit.state);
  }

  @override
  Widget build(BuildContext context) {
    // Fanny paints with its own light paper surfaces. Do not inherit a dark
    // host ThemeData or translucent status fills wash out over dark scaffolds.
    final flowTheme = ThemeData(
      useMaterial3: true,
      brightness: Brightness.light,
      scaffoldBackgroundColor: FannyPalette.paper,
      colorScheme: ColorScheme.light(
        primary: FannyTheme.primary,
        onPrimary: FannyPalette.paper,
        surface: FannyPalette.paper,
        onSurface: FannyPalette.ink,
      ),
      dividerColor: FannyPalette.line,
      appBarTheme: AppBarTheme(
        backgroundColor: FannyPalette.paper,
        foregroundColor: FannyPalette.ink,
        elevation: 0,
      ),
    );

    return Theme(
      data: flowTheme,
      child: Scaffold(
        backgroundColor: FannyPalette.paper,
        body: FlowRunnerScope(
          cubit: _ensureCubit(),
          child: FutureBuilder<List<FlowDefinition>>(
            future: _loadFlows,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Center(
                  child: Text(
                    'Failed to load flows: ${snapshot.error}',
                    style: FannyStyles.bodySmall.copyWith(
                      color: FannyPalette.warm,
                    ),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return Center(
                  child: SizedBox(
                    width: 28,
                    height: 28,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: FannyPalette.blue,
                    ),
                  ),
                );
              }
              final flows = snapshot.data!;
              return LayoutBuilder(
                builder: (context, constraints) {
                  final isNarrow = constraints.maxWidth < _narrowBreakpoint;
                  if (isNarrow) {
                    return _buildNarrowBody(context, flows);
                  }
                  return _buildWideBody(context, flows);
                },
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildWideBody(BuildContext context, List<FlowDefinition> flows) {
    return Row(
      children: [
        SizedBox(width: 360, child: _buildFlowList(context, flows)),
        const VerticalDivider(width: 1, thickness: 1),
        Expanded(
          child: _selectedFlow == null
              ? _EmptySelection(flowCount: flows.where((f) => !f.hidden).length)
              : _buildExecutionPanel(context, compact: false),
        ),
      ],
    );
  }

  Widget _buildNarrowBody(BuildContext context, List<FlowDefinition> flows) {
    if (_selectedFlow != null) {
      return ColoredBox(
        color: FannyPalette.paper,
        child: SafeArea(
          child: _buildExecutionPanel(
            context,
            compact: true,
            onBack: () {
              if (_isRunningAllFlows) {
                setState(() => _selectedFlow = null);
                return;
              }
              setState(() => _selectedFlow = null);
            },
          ),
        ),
      );
    }

    return Column(
      children: [
        Material(
          color: FannyPalette.paper,
          child: SafeArea(
            bottom: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 12, 4),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Back',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: Icon(Icons.arrow_back, color: FannyPalette.ink),
                  ),
                  Expanded(
                    child: Text(
                      'Fanny flow',
                      style: FannyStyles.title.copyWith(
                        color: FannyPalette.ink,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1),
        Expanded(child: _buildFlowList(context, flows)),
      ],
    );
  }

  Widget _buildFlowList(BuildContext context, List<FlowDefinition> flows) {
    return FlowListPanel(
      flows: flows,
      flowStatesById: _flowStateById,
      selectedFlow: _selectedFlow,
      onFlowSelected: (flow) {
        if (_isRunningAllFlows) return;
        setState(() => _selectedFlow = flow);
      },
      onRunAllFlows: (runnable) => _runAllFlowsSequentially(
        context,
        runnable,
        FlowRunnerScope.read(context),
      ),
      onRunFailedFlows: (failed) => _runAllFlowsSequentially(
        context,
        failed,
        FlowRunnerScope.read(context),
      ),
      onResetAllData: () => _confirmAndResetAll(FlowRunnerScope.read(context)),
      isRunningAllFlows: _isRunningAllFlows,
      hasAnyFlowData: _flowStateById.isNotEmpty,
    );
  }

  Widget _buildExecutionPanel(
    BuildContext context, {
    required bool compact,
    VoidCallback? onBack,
  }) {
    final cubit = FlowRunnerScope.watch(context);
    final state = cubit.state;
    final isRunning = state is FlowRunnerStateRunning || _isRunningAllFlows;
    final selected = _selectedFlow!;
    final resolved = _resolveStateForSelectedFlow(state, selected);
    return FlowExecutionPanel(
      flow: _displayFlow(selected, resolved),
      state: resolved,
      isRunning: isRunning,
      runAllCurrentIndex: _runAllCurrentIndex,
      runAllTotal: _runAllTotal,
      compact: compact,
      onBack: onBack,
      onRun: () => _confirmAndRun(selected, cubit),
      onStop: () => _requestStop(cubit),
      onRerunFrom: (index) async {
        if (_isRunningAllFlows) return;
        if (selected.isUiFlow) {
          if (UiFlowLauncher.isActive) return;
          final prior = _priorStepsForRerun(resolved, index);
          await UiFlowLauncher.launch(
            context: context,
            flow: selected,
            startIndex: index,
            priorSteps: prior,
          );
          return;
        }
        await cubit.rerunFrom(index);
        _cacheCurrentStateForFlow(selected.id, cubit.state);
      },
    );
  }
}

class _EmptySelection extends StatelessWidget {
  final int flowCount;

  const _EmptySelection({required this.flowCount});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              'Fanny flow',
              style: FannyStyles.title.copyWith(color: FannyPalette.ink),
            ),
            const SizedBox(height: 8),
            Text(
              'Select a flow on the left to inspect its steps and run it.',
              textAlign: TextAlign.center,
              style: FannyStyles.bodySmall.copyWith(color: FannyPalette.muted),
            ),
            const SizedBox(height: 4),
            Text(
              '$flowCount flow${flowCount == 1 ? '' : 's'} available',
              style: FannyStyles.bodySmall.copyWith(
                color: FannyPalette.mutedStrong,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _SummaryKind { passed, failed, blocked, stopped }

class _FlowRunSummary {
  final FlowDefinition flow;
  final FlowRunnerState? state;
  final String flowName;
  final _SummaryKind kind;
  final String message;

  const _FlowRunSummary({
    required this.flow,
    required this.state,
    required this.flowName,
    required this.kind,
    required this.message,
  });

  factory _FlowRunSummary.fromState(
    FlowDefinition flow,
    FlowRunnerState state,
  ) {
    if (state is FlowRunnerStateError) {
      return _FlowRunSummary(
        flow: flow,
        state: state,
        flowName: flow.name,
        kind: _SummaryKind.failed,
        message: state.errorMessage,
      );
    }

    final steps = switch (state) {
      FlowRunnerStateFlowCompleted(completedSteps: final s) => s,
      FlowRunnerStateStepCompleted(completedSteps: final s) => s,
      FlowRunnerStateRunning(completedSteps: final s) => s,
      _ => const <StepResult>[],
    };

    final blocked = steps.where((s) => s.outcome == StepOutcome.blocked);
    if (blocked.isNotEmpty) {
      return _FlowRunSummary(
        flow: flow,
        state: state,
        flowName: flow.name,
        kind: _SummaryKind.blocked,
        message: blocked.first.errorMessage ?? 'Blocked',
      );
    }

    final failed = steps.where((s) => s.outcome == StepOutcome.failed);
    if (failed.isNotEmpty) {
      return _FlowRunSummary(
        flow: flow,
        state: state,
        flowName: flow.name,
        kind: _SummaryKind.failed,
        message: failed.first.errorMessage ?? 'Failed',
      );
    }

    final stopped = steps.any((s) => s.errorMessage == 'Stopped by user');
    if (stopped) {
      return _FlowRunSummary(
        flow: flow,
        state: state,
        flowName: flow.name,
        kind: _SummaryKind.stopped,
        message: 'Stopped by user',
      );
    }

    return _FlowRunSummary(
      flow: flow,
      state: state,
      flowName: flow.name,
      kind: _SummaryKind.passed,
      message: 'Passed',
    );
  }
}

class _RunAllSummaryBody extends StatelessWidget {
  final int passed;
  final int failed;
  final int blocked;
  final List<_FlowRunSummary> issues;
  final int? stoppedAfter;
  final int total;
  final Duration? elapsed;

  const _RunAllSummaryBody({
    required this.passed,
    required this.failed,
    required this.blocked,
    required this.issues,
    required this.stoppedAfter,
    required this.total,
    this.elapsed,
  });

  @override
  Widget build(BuildContext context) {
    final allPassed = issues.isEmpty && failed == 0 && blocked == 0;
    final (verdictIcon, verdictColor, verdictBg, verdictText) = allPassed
        ? (
            Icons.check_circle_rounded,
            FannyPalette.green,
            FannyPalette.green.withValues(alpha: 0.12),
            'All runnable flows passed.',
          )
        : failed > 0
        ? (
            Icons.error_rounded,
            FannyPalette.warm,
            FannyPalette.warmSoft,
            '$failed flow${failed == 1 ? '' : 's'} failed.',
          )
        : (
            Icons.block_rounded,
            FannyPalette.ink,
            FannyPalette.lemon,
            '$blocked flow${blocked == 1 ? '' : 's'} blocked.',
          );

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (stoppedAfter != null) ...[
          _SummaryBanner(
            icon: Icons.pause_circle_filled_rounded,
            color: FannyPalette.muted,
            background: FannyPalette.line,
            text: 'Stopped after $stoppedAfter of $total.',
          ),
          const SizedBox(height: 16),
        ],
        Row(
          children: [
            Expanded(
              child: _SummaryStatCard(
                label: 'Passed',
                count: passed,
                color: FannyPalette.green,
                background: FannyPalette.green.withValues(alpha: 0.12),
                icon: Icons.check_circle_outline_rounded,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryStatCard(
                label: 'Failed',
                count: failed,
                color: FannyPalette.warm,
                background: FannyPalette.warmSoft,
                icon: Icons.cancel_outlined,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _SummaryStatCard(
                label: 'Blocked',
                count: blocked,
                color: FannyPalette.ink,
                background: FannyPalette.lemon,
                icon: Icons.block_flipped,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        _SummaryBanner(
          icon: verdictIcon,
          color: verdictColor,
          background: verdictBg,
          text: verdictText,
        ),
        if (elapsed != null) ...[
          const SizedBox(height: 12),
          _SummaryBanner(
            icon: Icons.timer_outlined,
            color: FannyPalette.ink,
            background: FannyPalette.paper,
            text: 'Elapsed ${_FlowRunnerPageState._formatRunElapsed(elapsed!)}',
          ),
        ],
        if (issues.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            'Issues',
            style: FannyStyles.title.copyWith(color: FannyPalette.ink),
          ),
          const SizedBox(height: 12),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 280),
            child: ListView.separated(
              shrinkWrap: true,
              itemCount: issues.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, index) {
                return _SummaryIssueTile(issue: issues[index]);
              },
            ),
          ),
        ],
      ],
    );
  }
}

class _SummaryBanner extends StatelessWidget {
  const _SummaryBanner({
    required this.icon,
    required this.color,
    required this.background,
    required this.text,
  });

  final IconData icon;
  final Color color;
  final Color background;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 20),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              text,
              style: FannyStyles.bodyMedium.copyWith(color: color),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryStatCard extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final Color background;
  final IconData icon;

  const _SummaryStatCard({
    required this.label,
    required this.count,
    required this.color,
    required this.background,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 8),
          Text('$count', style: FannyStyles.headline.copyWith(color: color)),
          const SizedBox(height: 4),
          Text(
            label,
            style: FannyStyles.caption.copyWith(
              color: FannyPalette.ink.withValues(alpha: 0.72),
            ),
          ),
        ],
      ),
    );
  }
}

class _SummaryIssueTile extends StatelessWidget {
  final _FlowRunSummary issue;

  const _SummaryIssueTile({required this.issue});

  @override
  Widget build(BuildContext context) {
    final isFailed = issue.kind == _SummaryKind.failed;
    final isStopped = issue.kind == _SummaryKind.stopped;
    final accent = isFailed
        ? FannyPalette.warm
        : isStopped
        ? FannyPalette.muted
        : FannyPalette.warning;
    final background = isFailed
        ? FannyPalette.warmSoft
        : isStopped
        ? FannyPalette.line
        : FannyPalette.lemon;
    final label = isFailed
        ? 'Failed'
        : isStopped
        ? 'Stopped'
        : 'Blocked';
    final icon = isFailed
        ? Icons.cancel_outlined
        : isStopped
        ? Icons.pause_circle_outline_rounded
        : Icons.block_flipped;

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: accent.withValues(alpha: 0.35)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              width: 4,
              decoration: BoxDecoration(
                color: accent,
                borderRadius: const BorderRadius.horizontal(
                  left: Radius.circular(8),
                ),
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(icon, size: 16, color: accent),
                        const SizedBox(width: 8),
                        Text(
                          label.toUpperCase(),
                          style: FannyStyles.captionStrong.copyWith(
                            color: accent,
                            letterSpacing: 0.4,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      issue.flowName,
                      style: FannyStyles.title.copyWith(
                        color: FannyPalette.ink,
                      ),
                    ),
                    const SizedBox(height: 8),
                    SelectableText(
                      issue.message,
                      style: FannyStyles.caption.copyWith(
                        color: FannyPalette.ink.withValues(alpha: 0.85),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
