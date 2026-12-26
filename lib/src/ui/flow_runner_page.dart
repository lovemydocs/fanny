import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:fanny/src/ui/flow_runner_scope.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_cubit.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/engine/fanny_assets.dart';
import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/engine/flow_catalog_lint.dart';
import 'package:fanny/src/engine/flow_catalog_loader.dart';
import 'package:fanny/src/engine/flow_catalog_paste.dart';
import 'package:fanny/src/engine/flow_handler_registry.dart';
import 'package:fanny/src/engine/flow_recorder.dart';
import 'package:fanny/src/engine/flow_session_overrides.dart';
import 'package:fanny/src/engine/flow_step_expander.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/flow_cucumber_report.dart';
import 'package:fanny/src/ui/flow_run_archive.dart';
import 'package:fanny/src/ui/flow_execution_panel.dart';
import 'package:fanny/src/ui/flow_failure_report.dart';
import 'package:fanny/src/ui/flow_list_panel.dart';
import 'package:fanny/src/ui/human_prompt.dart';
import 'package:fanny/src/ui/selector_repair_session.dart';
import 'package:fanny/src/ui/step_presentation.dart';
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
  List<FlowDefinition>? _flows;
  final Set<String> _pastedFlowIds = {};
  final Set<String> _hostFlowIds = {};
  final Map<String, String> _flowSourceById = {};
  String? _extraCatalogNotice;
  FlowDefinition? _selectedFlow;
  bool _isRunningAllFlows = false;
  bool _stopAllRequested = false;
  int? _runAllCurrentIndex;
  int? _runAllTotal;
  final Map<String, FlowRunnerState> _flowStateById = {};
  bool _exportingCucumber = false;
  bool _hostActionInProgress = false;
  bool _searchOpen = false;
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocus = FocusNode();

  FlowRunnerState? _adoptOnCreate;
  FlowRunnerCubit? _cubit;
  int _appliedGeneration = -1;
  int _appliedArchive = -1;

  @override
  void initState() {
    super.initState();
    _loadFlows = _loadAllFlows();
    _applyHandoff();
    UiFlowHandoff.generation.addListener(_onHandoff);
    FlowRunArchive.generation.addListener(_onHandoff);
    FlowSessionOverrides.generation.addListener(_onSessionOverrides);
    final screenNotice = UiFlowLauncher.pendingScreenNotice;
    if (screenNotice != null) {
      UiFlowLauncher.pendingScreenNotice = null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        showFannyNotice(context, title: screenNotice);
      });
    }
  }

  @override
  void dispose() {
    UiFlowHandoff.generation.removeListener(_onHandoff);
    FlowRunArchive.generation.removeListener(_onHandoff);
    FlowSessionOverrides.generation.removeListener(_onSessionOverrides);
    _searchController.dispose();
    _searchFocus.dispose();
    final cubit = _cubit;
    if (cubit != null) {
      cubit.removeListener(_onCubitState);
      cubit.close();
    }
    _cubit = null;
    super.dispose();
  }

  void _onSessionOverrides() {
    if (!mounted) return;
    _syncSessionOverrides();
  }

  /// Pulls HUD / paste session overrides into the list badges and selection.
  void _syncSessionOverrides() {
    final current = _flows;
    if (current == null) return;
    final byId = <String, FlowDefinition>{
      for (final flow in current) flow.id: flow,
    };
    var changed = false;
    for (final id in FlowSessionOverrides.ids) {
      final catalogFlow = FlowCatalog.byId(id);
      if (catalogFlow == null) continue;
      if (!identical(byId[id], catalogFlow)) {
        byId[id] = catalogFlow;
        changed = true;
      }
      if (_pastedFlowIds.add(id)) changed = true;
      final label = FlowSessionOverrides.labelFor(id);
      if (label != null && _flowSourceById[id] != label) {
        _flowSourceById[id] = label;
        changed = true;
      }
    }
    if (!changed) return;
    setState(() {
      _flows = byId.values.toList(growable: false);
      final selectedId = _selectedFlow?.id;
      if (selectedId != null) {
        _selectedFlow = byId[selectedId];
      }
    });
  }

  void _openSearch() {
    setState(() => _searchOpen = true);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _searchFocus.requestFocus();
    });
  }

  void _closeSearch() {
    setState(() {
      _searchOpen = false;
      _searchController.clear();
    });
  }

  void _clearSearchQuery() {
    setState(_searchController.clear);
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
    void apply() {
      if (!mounted) return;
      setState(() => _flowStateById[flowId] = state);
    }

    // adopt() from _ensureCubit can notify during build (theme builder).
    final phase = SchedulerBinding.instance.schedulerPhase;
    if (phase == SchedulerPhase.idle ||
        phase == SchedulerPhase.postFrameCallbacks) {
      apply();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) => apply());
    }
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
    final archived = FlowRunArchive.generation.value;
    if (_appliedGeneration == generation && _appliedArchive == archived) {
      return;
    }
    _appliedGeneration = generation;
    _appliedArchive = archived;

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
      return;
    }

    // Dismissed with Close, so nothing was handed off, but the archive kept
    // the run: re-open it here so its reports stay reachable.
    if (!FlowRunArchive.isEmpty) {
      _flowStateById.addAll(FlowRunArchive.runs);
      final archived = FlowRunArchive.single;
      final archivedFlow = archived == null
          ? null
          : flowFromRunnerState(archived);
      _selectedFlow = archivedFlow;
      _adoptOnCreate = archivedFlow == null ? null : archived;
      return;
    }

    _selectedFlow = null;
    _adoptOnCreate = null;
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
    final load = await FlowCatalogLoader.load();
    _hostFlowIds.addAll(load.hostFlowIds);
    _flowSourceById.addAll(load.sourceById);
    _extraCatalogNotice = load.notice;
    return load.flows;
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
        await _runMwFlow(cubit, flow);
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
          results: results,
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
      final meta = [
        result.layerLabel,
        result.domain,
        '${result.stepTotal} steps',
        if (result.duration != null) _formatRunElapsed(result.duration!),
      ].join(' · ');
      buffer.writeln('[$label] ${result.flowName} ($meta)');
      if (result.kind != _SummaryKind.passed) {
        final detail = [
          if (result.failedStepName != null) result.failedStepName!,
          result.message,
        ].join(' · ');
        buffer.writeln('  $detail');
      }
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

  bool _canRecord(FlowRunnerCubit cubit) {
    if (_isRunningAllFlows) return false;
    if (UiFlowLauncher.isActive || UiFlowLauncher.isRecording) return false;
    return cubit.state is FlowRunnerStateIdle;
  }

  bool _canPaste(FlowRunnerCubit cubit) => _canRecord(cubit);

  bool _canUseHostScreen(FlowRunnerCubit cubit) {
    final state = cubit.state;
    return !_hostActionInProgress &&
        !_isRunningAllFlows &&
        !UiFlowLauncher.isActive &&
        !UiFlowLauncher.isRecording &&
        !FlowRecorder.isActive &&
        state is! FlowRunnerStateRunning &&
        state is! FlowRunnerStateStepCompleted;
  }

  Future<void> _startRecording() async {
    if (!_canRecord(_ensureCubit())) return;
    if (!mounted) return;
    setState(() => _selectedFlow = null);
    await UiFlowLauncher.startRecording(context: context);
  }

  Future<void> _useHostScreen({required bool copyOutline}) async {
    if (!mounted || !_canUseHostScreen(_ensureCubit())) return;
    setState(() => _hostActionInProgress = true);
    try {
      if (copyOutline) {
        final notice = await UiFlowLauncher.copyScreenOutline(context: context);
        if (mounted) showFannyNotice(context, title: notice);
      } else {
        final leave = UiFlowConfig.leaveRunnerShell;
        if (leave != null) {
          await leave(context);
        } else {
          await Navigator.of(context).maybePop();
        }
      }
    } finally {
      if (mounted) setState(() => _hostActionInProgress = false);
    }
  }

  Future<void> _pasteCatalog() async {
    if (!_canPaste(_ensureCubit())) return;
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text;
    if (!mounted) return;
    if (text == null || text.trim().isEmpty) {
      showFannyNotice(context, title: 'Clipboard is empty');
      return;
    }

    final result = FlowCatalogPaste.parse(
      text,
      knownFlowIds: {
        for (final flow in _flows ?? const <FlowDefinition>[]) flow.id,
      },
      hostActions: FlowHandlerRegistry.instance.registeredActions,
    );
    if (!mounted) return;
    switch (result) {
      case FlowCatalogPasteError(:final message):
        showFannyNotice(context, title: message);
      case FlowCatalogPasteOk(:final flows, :final errors):
        _mergePastedFlows(flows, errors: errors);
    }
  }

  void _mergePastedFlows(
    List<FlowDefinition> pasted, {
    List<FlowLintIssue> errors = const [],
  }) {
    final current = _flows;
    if (current == null) return;

    FlowSessionOverrides.put(
      pasted,
      label: FlowSessionOverrides.pastedLabel,
    );
    final byId = <String, FlowDefinition>{
      for (final flow in FlowCatalog.all) flow.id: flow,
    };
    for (final flow in pasted) {
      _pastedFlowIds.add(flow.id);
      _flowSourceById[flow.id] = FlowSessionOverrides.pastedLabel;
    }
    setState(() {
      _flows = byId.values.toList(growable: false);
      final selectedId = _selectedFlow?.id;
      if (selectedId != null) {
        _selectedFlow = byId[selectedId];
      }
    });
    final n = pasted.length;
    final pastedLabel = n == 1 ? '1 flow pasted' : '$n flows pasted';
    if (errors.isEmpty) {
      showFannyNotice(context, title: pastedLabel);
      return;
    }
    // Merged anyway: the flows parsed, and running one gives a HUD report.
    final first = errors.first;
    final more = errors.length == 1 ? '' : ' (+${errors.length - 1} more)';
    showFannyNotice(
      context,
      title: '$pastedLabel · ${first.format()}$more',
      duration: const Duration(seconds: 6),
    );
  }

  Future<void> _applySelectorRepair(
    int stepIndex, {
    required bool rerun,
  }) async {
    if (_isRunningAllFlows) return;
    final selected = _selectedFlow;
    if (selected == null) return;
    final cubit = _ensureCubit();
    final resolved = _resolveStateForSelectedFlow(cubit.state, selected);
    final display = _displayFlow(selected, resolved);
    final result = StepPresentation.resolveResult(
      stepIndex: stepIndex,
      state: resolved,
    );
    if (result == null || result.selectorRepair == null) {
      if (!mounted) return;
      showFannyNotice(context, title: 'No selector repair on this step');
      return;
    }

    final applied = SelectorRepairSession.apply(
      displayFlow: display,
      stepIndex: stepIndex,
      result: result,
    );
    if (!applied.ok || applied.displayFlow == null) {
      if (!mounted) return;
      showFannyNotice(
        context,
        title: applied.message ?? 'Could not apply repair',
      );
      return;
    }

    _syncSessionOverrides();
    final patched = applied.displayFlow!;
    final catalogPatched = FlowCatalog.byId(selected.id) ?? patched;
    setState(() {
      _selectedFlow = catalogPatched;
      _pastedFlowIds.add(catalogPatched.id);
      _flowSourceById[catalogPatched.id] =
          FlowSessionOverrides.labelFor(catalogPatched.id) ??
          FlowSessionOverrides.repairedLabel;
    });
    cubit.adoptSessionFlow(patched);

    if (!mounted) return;
    showFannyNotice(
      context,
      title: applied.message ?? 'Repair applied for this session',
    );
    if (!rerun) return;

    final startIndex = applied.rerunIndex ?? stepIndex;
    if (selected.isUiFlow || catalogPatched.isUiFlow) {
      if (UiFlowLauncher.isActive) return;
      final prior = _priorStepsForRerun(resolved, startIndex);
      await UiFlowLauncher.launch(
        context: context,
        flow: catalogPatched,
        startIndex: startIndex,
        priorSteps: prior,
      );
      return;
    }
    await cubit.rerunFrom(startIndex);
    _cacheCurrentStateForFlow(catalogPatched.id, cubit.state);
  }

  void _adoptLoadedFlows(List<FlowDefinition> loaded) {
    if (_flows != null) return;
    // Assign without setState: called from FutureBuilder build when data
    // first arrives. The builder already rebuilds with snapshot.data.
    _flows = loaded;
    final notice = _extraCatalogNotice;
    if (notice == null) return;
    _extraCatalogNotice = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      showFannyNotice(context, title: notice);
    });
  }

  Future<void> _confirmAndRun(
    FlowDefinition flow,
    FlowRunnerCubit cubit,
  ) async {
    if (_isRunningAllFlows) return;
    if (UiFlowLauncher.isActive || UiFlowLauncher.isRecording) return;

    if (flow.isUiFlow) {
      if (!mounted) return;
      setState(() => _selectedFlow = null);
      await UiFlowLauncher.launch(context: context, flow: flow);
      return;
    }

    setState(() => _selectedFlow = flow);
    await _runMwFlow(cubit, flow);
    _cacheCurrentStateForFlow(flow.id, cubit.state);
  }

  /// Runs a non-UI flow with a dialog host for `ui.confirm` / `ui.ask`.
  Future<void> _runMwFlow(FlowRunnerCubit cubit, FlowDefinition flow) async {
    HumanPrompt.contextResolver = () => mounted ? context : null;
    try {
      await cubit.runFlow(flow);
    } finally {
      HumanPrompt.contextResolver = null;
    }
  }

  /// Fanny's page, in Fanny's own chrome.
  ///
  /// The theme lives on [FannyPalette.chrome] rather than the host: the page
  /// sits inside the host's app, and a `Theme.of` would hand it whatever the
  /// app is painted with — a different Fanny in every app, and an unreadable
  /// one wherever the app's colors do not suit a dense tool.
  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Theme(
      data: FannyPalette.chromeOf(context),
      child: Scaffold(
        backgroundColor: colors.paper,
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
                      color: colors.warm,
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
                      color: colors.blue,
                    ),
                  ),
                );
              }
              _adoptLoadedFlows(snapshot.data!);
              final flows = _flows ?? snapshot.data!;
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

  Widget _buildListHeader() {
    final cubit = _ensureCubit();
    final colors = FannyPalette.of(context);
    return Material(
      color: colors.paper,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 8, 4),
          child: ListenableBuilder(
            listenable: Listenable.merge([cubit, _searchController]),
            builder: (context, _) {
              if (_searchOpen) {
                return _buildSearchHeader(colors);
              }
              final canRecord = !_hostActionInProgress && _canRecord(cubit);
              final canPaste = !_hostActionInProgress && _canPaste(cubit);
              final hasHost =
                  UiFlowConfig.leaveRunnerShell != null ||
                  Navigator.canPop(context);
              final canUseHost = hasHost && _canUseHostScreen(cubit);
              return LayoutBuilder(
                builder: (context, constraints) {
                  // Narrow phones and the 360px wide sidebar: icon-only back.
                  // Wider list panes keep the full "Back to app" label.
                  final compactBack = constraints.maxWidth < 480;
                  return Row(
                    children: [
                      if (hasHost) ...[
                        _buildBackToAppControl(
                          colors: colors,
                          compact: compactBack,
                          enabled: canUseHost,
                        ),
                        SizedBox(width: compactBack ? 8 : 12),
                      ] else
                        const SizedBox(width: 8),
                      Text(
                        'Fanny',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FannyStyles.title.copyWith(
                          color: colors.ink,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Search flows',
                        onPressed: _openSearch,
                        visualDensity: VisualDensity.compact,
                        icon: Icon(
                          Icons.search,
                          size: 20,
                          color: colors.ink,
                        ),
                      ),
                      const SizedBox(width: 4),
                      TextButton(
                        onPressed: canRecord ? _startRecording : null,
                        style: TextButton.styleFrom(
                          foregroundColor: canRecord
                              ? colors.warm
                              : colors.muted,
                          disabledForegroundColor: colors.muted,
                          textStyle: FannyStyles.captionStrong,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                          ),
                          minimumSize: const Size(40, 40),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.fiber_manual_record,
                              size: 12,
                              color: canRecord
                                  ? colors.warm
                                  : colors.muted,
                            ),
                            const SizedBox(width: 4),
                            const Text('Record'),
                          ],
                        ),
                      ),
                      const SizedBox(width: 4),
                      PopupMenuButton<_HeaderAction>(
                        tooltip: 'More actions',
                        enabled: canUseHost || canPaste,
                        offset: const Offset(0, 40),
                        padding: EdgeInsets.zero,
                        onSelected: (action) {
                          switch (action) {
                            case _HeaderAction.copyOutline:
                              _useHostScreen(copyOutline: true);
                            case _HeaderAction.paste:
                              _pasteCatalog();
                          }
                        },
                        itemBuilder: (context) => [
                          PopupMenuItem(
                            value: _HeaderAction.copyOutline,
                            enabled: canUseHost,
                            child: const Text('Copy screen outline'),
                          ),
                          PopupMenuItem(
                            value: _HeaderAction.paste,
                            enabled: canPaste,
                            child: const Text('Paste'),
                          ),
                        ],
                        icon: Icon(
                          Icons.more_horiz,
                          size: 20,
                          color: (canUseHost || canPaste)
                              ? colors.ink
                              : colors.muted,
                        ),
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  /// Host back control: chevron-only under 480px, labeled otherwise.
  Widget _buildBackToAppControl({
    required FannyColors colors,
    required bool compact,
    required bool enabled,
  }) {
    final onPressed = enabled
        ? () => _useHostScreen(copyOutline: false)
        : null;
    if (compact) {
      return IconButton(
        tooltip: 'Back to app',
        onPressed: onPressed,
        visualDensity: VisualDensity.compact,
        padding: const EdgeInsets.all(8),
        constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
        icon: Icon(
          Icons.chevron_left,
          size: 20,
          color: enabled ? colors.blue : colors.muted,
        ),
      );
    }
    return TextButton.icon(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: colors.blue,
        disabledForegroundColor: colors.muted,
        textStyle: FannyStyles.captionStrong,
        padding: const EdgeInsets.symmetric(horizontal: 2),
        minimumSize: const Size(40, 40),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        visualDensity: VisualDensity.compact,
      ),
      icon: const Icon(Icons.chevron_left, size: 18),
      label: const Text(
        'Back to app',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
    );
  }

  Widget _buildSearchHeader(FannyColors colors) {
    final query = _searchController.text;
    return Row(
      children: [
        IconButton(
          tooltip: 'Close search',
          onPressed: _closeSearch,
          visualDensity: VisualDensity.compact,
          icon: Icon(Icons.arrow_back, size: 20, color: colors.ink),
        ),
        Expanded(
          child: TextField(
            controller: _searchController,
            focusNode: _searchFocus,
            autofocus: true,
            textInputAction: TextInputAction.search,
            style: FannyStyles.proseSmall.copyWith(color: colors.ink),
            cursorColor: colors.blue,
            decoration: InputDecoration(
              isDense: true,
              hintText: 'Search flows...',
              hintStyle: FannyStyles.proseSmall.copyWith(color: colors.muted),
              border: InputBorder.none,
              contentPadding: const EdgeInsets.symmetric(vertical: 10),
            ),
            onChanged: (_) => setState(() {}),
          ),
        ),
        if (query.isNotEmpty)
          IconButton(
            tooltip: 'Clear',
            onPressed: _clearSearchQuery,
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.close, size: 18, color: colors.muted),
          ),
      ],
    );
  }

  Future<void> _exportCucumber(List<FlowDefinition> flows) async {
    if (UiFlowConfig.exportRunFile == null || _exportingCucumber) return;
    final runs = <FlowDefinition, FlowRunnerState>{};
    for (final flow in flows) {
      final state = _flowStateById[flow.id];
      if (state != null && state is! FlowRunnerStateIdle) {
        runs[flow] = state;
      }
    }
    final report = FlowCucumberReport.forBatch(runs);
    if (report == null) return;

    setState(() => _exportingCucumber = true);
    try {
      await exportRunFileToHost(
        context,
        fileName: FlowCucumberReport.batchFileName(),
        contents: report,
      );
    } finally {
      if (mounted) setState(() => _exportingCucumber = false);
    }
  }

  Widget _buildWideBody(BuildContext context, List<FlowDefinition> flows) {
    final colors = FannyPalette.of(context);
    return Row(
      children: [
        SizedBox(
          width: 360,
          child: Column(
            children: [
              _buildListHeader(),
              Divider(height: 1, color: colors.line),
              Expanded(child: _buildFlowList(context, flows)),
            ],
          ),
        ),
        VerticalDivider(width: 1, thickness: 1, color: colors.line),
        Expanded(
          child: _selectedFlow == null
              ? _EmptySelection(flowCount: flows.where((f) => !f.hidden).length)
              : _buildExecutionPanel(context, compact: false),
        ),
      ],
    );
  }

  Widget _buildNarrowBody(BuildContext context, List<FlowDefinition> flows) {
    final colors = FannyPalette.of(context);
    if (_selectedFlow != null) {
      return ColoredBox(
        color: colors.paper,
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
        _buildListHeader(),
        Divider(height: 1, color: colors.line),
        Expanded(child: _buildFlowList(context, flows)),
      ],
    );
  }

  Widget _buildFlowList(BuildContext context, List<FlowDefinition> flows) {
    return FlowListPanel(
      flows: flows,
      flowStatesById: _flowStateById,
      pastedFlowIds: _pastedFlowIds,
      hostFlowIds: _hostFlowIds,
      hostFlowLabel: FannyAssets.extraCatalogLabel,
      flowSourceById: _flowSourceById,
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
      onExportCucumber: UiFlowConfig.exportRunFile == null
          ? null
          : _exportCucumber,
      onResetAllData: () => _confirmAndResetAll(FlowRunnerScope.read(context)),
      isRunningAllFlows: _isRunningAllFlows,
      hasAnyFlowData: _flowStateById.isNotEmpty,
      isExportingCucumber: _exportingCucumber,
      searchQuery: _searchController.text,
      onClearSearch: _closeSearch,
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
      source: _flowSourceById[selected.id],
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
      onApplySelectorRepair: isRunning
          ? null
          : (index) => _applySelectorRepair(index, rerun: false),
      onApplySelectorRepairAndRerun: isRunning
          ? null
          : (index) => _applySelectorRepair(index, rerun: true),
    );
  }
}

class _EmptySelection extends StatelessWidget {
  final int flowCount;

  const _EmptySelection({required this.flowCount});

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
          'Select a flow · $flowCount available',
          textAlign: TextAlign.center,
          style: FannyStyles.proseSmall.copyWith(color: colors.muted),
        ),
      ),
    );
  }
}

enum _HeaderAction { copyOutline, paste }

enum _SummaryKind { passed, failed, blocked, stopped }

class _FlowRunSummary {
  final FlowDefinition flow;
  final FlowRunnerState? state;
  final String flowName;
  final String domain;
  final String layerLabel;
  final _SummaryKind kind;
  final String message;
  final String? failedStepName;
  final int okCount;
  final int flakyCount;
  final int failedCount;
  final int blockedCount;
  final int skippedCount;
  final int stepTotal;
  final Duration? duration;

  const _FlowRunSummary({
    required this.flow,
    required this.state,
    required this.flowName,
    required this.domain,
    required this.layerLabel,
    required this.kind,
    required this.message,
    this.failedStepName,
    this.okCount = 0,
    this.flakyCount = 0,
    this.failedCount = 0,
    this.blockedCount = 0,
    this.skippedCount = 0,
    this.stepTotal = 0,
    this.duration,
  });

  factory _FlowRunSummary.fromState(
    FlowDefinition flow,
    FlowRunnerState state,
  ) {
    final steps = switch (state) {
      FlowRunnerStateError(completedSteps: final s) => s,
      FlowRunnerStateFlowCompleted(completedSteps: final s) => s,
      FlowRunnerStateStepCompleted(completedSteps: final s) => s,
      FlowRunnerStateRunning(completedSteps: final s) => s,
      _ => const <StepResult>[],
    };

    var ok = 0;
    var flaky = 0;
    var failedN = 0;
    var blockedN = 0;
    var skipped = 0;
    var elapsedMs = 0;
    for (final step in steps) {
      switch (step.outcome) {
        case StepOutcome.success:
          ok++;
        case StepOutcome.flaky:
          flaky++;
        case StepOutcome.failed:
          failedN++;
        case StepOutcome.blocked:
          blockedN++;
        case StepOutcome.skipped:
          skipped++;
      }
      final d = step.duration;
      if (d != null) elapsedMs += d.inMilliseconds;
    }
    final duration = elapsedMs > 0 ? Duration(milliseconds: elapsedMs) : null;
    final layerLabel = flow.layer == FlowLayer.ui ? 'UI' : 'Network';

    String? stepNameAt(int index) {
      if (index < 0 || index >= flow.steps.length) return null;
      return flow.steps[index].name;
    }

    if (state is FlowRunnerStateError) {
      return _FlowRunSummary(
        flow: flow,
        state: state,
        flowName: flow.name,
        domain: flow.domain,
        layerLabel: layerLabel,
        kind: _SummaryKind.failed,
        message: state.errorMessage,
        failedStepName: stepNameAt(state.failedStepIndex),
        okCount: ok,
        flakyCount: flaky,
        failedCount: failedN > 0 ? failedN : 1,
        blockedCount: blockedN,
        skippedCount: skipped,
        stepTotal: flow.steps.length,
        duration: duration,
      );
    }

    final blocked = steps.where((s) => s.outcome == StepOutcome.blocked);
    if (blocked.isNotEmpty) {
      final index = steps.indexWhere((s) => s.outcome == StepOutcome.blocked);
      return _FlowRunSummary(
        flow: flow,
        state: state,
        flowName: flow.name,
        domain: flow.domain,
        layerLabel: layerLabel,
        kind: _SummaryKind.blocked,
        message: blocked.first.errorMessage ?? 'Blocked',
        failedStepName: stepNameAt(index),
        okCount: ok,
        flakyCount: flaky,
        failedCount: failedN,
        blockedCount: blockedN,
        skippedCount: skipped,
        stepTotal: flow.steps.length,
        duration: duration,
      );
    }

    final failed = steps.where((s) => s.outcome == StepOutcome.failed);
    if (failed.isNotEmpty) {
      final index = steps.indexWhere((s) => s.outcome == StepOutcome.failed);
      return _FlowRunSummary(
        flow: flow,
        state: state,
        flowName: flow.name,
        domain: flow.domain,
        layerLabel: layerLabel,
        kind: _SummaryKind.failed,
        message: failed.first.errorMessage ?? 'Failed',
        failedStepName: stepNameAt(index),
        okCount: ok,
        flakyCount: flaky,
        failedCount: failedN,
        blockedCount: blockedN,
        skippedCount: skipped,
        stepTotal: flow.steps.length,
        duration: duration,
      );
    }

    final stopped = steps.any((s) => s.errorMessage == 'Stopped by user');
    if (stopped) {
      return _FlowRunSummary(
        flow: flow,
        state: state,
        flowName: flow.name,
        domain: flow.domain,
        layerLabel: layerLabel,
        kind: _SummaryKind.stopped,
        message: 'Stopped by user',
        okCount: ok,
        flakyCount: flaky,
        failedCount: failedN,
        blockedCount: blockedN,
        skippedCount: skipped,
        stepTotal: flow.steps.length,
        duration: duration,
      );
    }

    return _FlowRunSummary(
      flow: flow,
      state: state,
      flowName: flow.name,
      domain: flow.domain,
      layerLabel: layerLabel,
      kind: _SummaryKind.passed,
      message: 'Passed',
      okCount: ok,
      flakyCount: flaky,
      failedCount: failedN,
      blockedCount: blockedN,
      skippedCount: skipped,
      stepTotal: flow.steps.length,
      duration: duration,
    );
  }
}

class _RunAllSummaryBody extends StatelessWidget {
  final int passed;
  final int failed;
  final int blocked;
  final List<_FlowRunSummary> results;
  final int? stoppedAfter;
  final int total;
  final Duration? elapsed;

  const _RunAllSummaryBody({
    required this.passed,
    required this.failed,
    required this.blocked,
    required this.results,
    required this.stoppedAfter,
    required this.total,
    this.elapsed,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final allPassed = failed == 0 && blocked == 0;
    final hasStopped = results.any((r) => r.kind == _SummaryKind.stopped);
    final (verdictIcon, verdictColor, verdictText) = allPassed && !hasStopped
        ? (Icons.check, colors.green, 'All passed')
        : failed > 0
        ? (Icons.close, colors.warm, '$failed failed')
        : hasStopped
        ? (Icons.remove, colors.muted, 'Stopped')
        : (Icons.close, colors.warm, '$blocked blocked');

    final metaParts = <String>[
      if (elapsed != null) _FlowRunnerPageState._formatRunElapsed(elapsed!),
      if (stoppedAfter != null) '$stoppedAfter of $total',
      '${results.length} flow${results.length == 1 ? '' : 's'}',
    ];

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Icon(verdictIcon, color: verdictColor, size: 16),
            const SizedBox(width: 8),
            Expanded(
              child: Text.rich(
                TextSpan(
                  children: [
                    TextSpan(
                      text: verdictText,
                      style: FannyStyles.title.copyWith(color: verdictColor),
                    ),
                    if (metaParts.isNotEmpty)
                      TextSpan(
                        text: '  ·  ${metaParts.join(' · ')}',
                        style: FannyStyles.caption.copyWith(
                          color: colors.muted,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Text.rich(
          TextSpan(
            style: FannyStyles.bodySmall.copyWith(color: colors.muted),
            children: [
              TextSpan(
                text: '$passed',
                style: TextStyle(
                  color: colors.green,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const TextSpan(text: ' passed  ·  '),
              TextSpan(
                text: '$failed',
                style: TextStyle(
                  color: failed > 0 ? colors.warm : colors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const TextSpan(text: ' failed  ·  '),
              TextSpan(
                text: '$blocked',
                style: TextStyle(
                  color: blocked > 0 ? colors.warm : colors.muted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const TextSpan(text: ' blocked'),
            ],
          ),
        ),
        if (results.isNotEmpty) ...[
          const SizedBox(height: 14),
          // AlertDialog measures intrinsic height; a bare shrink-wrap
          // ListView cannot answer that. Bound the viewport instead.
          SizedBox(
            width: double.maxFinite,
            height: (results.length * 72.0).clamp(56.0, 320.0),
            child: ListView.separated(
              itemCount: results.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                thickness: 1,
                color: colors.line.withValues(alpha: 0.85),
              ),
              itemBuilder: (context, index) {
                return _SummaryFlowRow(result: results[index]);
              },
            ),
          ),
        ],
        _CucumberExportAction(results: results),
      ],
    );
  }
}

/// Writes the whole Run All batch as one Cucumber Messages file.
///
/// Lives in the dialog body rather than as a dialog button: [FannyDialog]
/// offers only primary and secondary slots, and hosts can replace the whole
/// dialog, so a new button field would be
/// dropped by every host builder already out there.
class _CucumberExportAction extends StatefulWidget {
  const _CucumberExportAction({required this.results});

  final List<_FlowRunSummary> results;

  @override
  State<_CucumberExportAction> createState() => _CucumberExportActionState();
}

class _CucumberExportActionState extends State<_CucumberExportAction> {
  bool _exporting = false;

  Map<FlowDefinition, FlowRunnerState> get _runs => {
    for (final result in widget.results)
      if (result.state != null) result.flow: result.state!,
  };

  Future<void> _export() async {
    if (UiFlowConfig.exportRunFile == null || _exporting) return;
    final report = FlowCucumberReport.forBatch(
      _runs,
      elapsed: UiFlowHandoff.batchElapsed ?? FlowRunArchive.batchElapsed,
    );
    if (report == null) return;
    setState(() => _exporting = true);
    try {
      await exportRunFileToHost(
        context,
        fileName: FlowCucumberReport.batchFileName(),
        contents: report,
      );
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    if (UiFlowConfig.exportRunFile == null || _runs.isEmpty) {
      return const SizedBox.shrink();
    }
    return Align(
      alignment: Alignment.centerLeft,
      child: TextButton.icon(
        onPressed: _exporting ? null : _export,
        icon: Icon(Icons.science, size: 16, color: colors.blue),
        label: Text(
          _exporting ? 'Exporting…' : 'Export Cucumber',
          style: FannyStyles.bodySmall.copyWith(color: colors.blue),
        ),
      ),
    );
  }
}

class _SummaryFlowRow extends StatelessWidget {
  final _FlowRunSummary result;

  const _SummaryFlowRow({required this.result});

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final (icon, color) = switch (result.kind) {
      _SummaryKind.passed => (Icons.check, colors.green),
      _SummaryKind.failed => (Icons.close, colors.warm),
      _SummaryKind.blocked => (Icons.close, colors.warm),
      _SummaryKind.stopped => (Icons.remove, colors.muted),
    };

    final trailing = [
      if (result.stepTotal > 0)
        '${result.stepTotal} '
            'step${result.stepTotal == 1 ? '' : 's'}',
      if (result.duration != null)
        _FlowRunnerPageState._formatRunElapsed(result.duration!),
    ].join(' · ');

    final detail = result.kind == _SummaryKind.passed
        ? null
        : [
            if (result.failedStepName != null) result.failedStepName!,
            result.message,
          ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 16, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        result.flowName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: FannyStyles.bodySmall.copyWith(
                          color: colors.ink,
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                      ),
                    ),
                    if (trailing.isNotEmpty) ...[
                      const SizedBox(width: 8),
                      Text(
                        trailing,
                        style: FannyStyles.caption.copyWith(
                          color: colors.muted,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  '${result.layerLabel} · ${result.domain}'
                  '${result.okCount + result.flakyCount > 0 ? ' · ${result.okCount + result.flakyCount} ok' : ''}'
                  '${result.flakyCount > 0 ? ' · ${result.flakyCount} flaky' : ''}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FannyStyles.caption.copyWith(
                    color: colors.muted,
                  ),
                ),
                if (detail != null && detail.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  SelectableText(
                    detail,
                    maxLines: 2,
                    style: FannyStyles.caption.copyWith(
                      color: color.withValues(alpha: 0.95),
                      height: 1.3,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}
