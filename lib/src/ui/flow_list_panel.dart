import 'package:flutter/material.dart';
import 'package:fanny/src/engine/fanny_assets.dart';
import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/ui/flow_runner_scope.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';

class FlowListPanel extends StatefulWidget {
  final List<FlowDefinition> flows;
  final Map<String, FlowRunnerState> flowStatesById;

  /// Flow ids loaded from Paste this session (not from assets).
  final Set<String> pastedFlowIds;

  /// Flow ids from [FannyAssets.extraCatalog] when the runner opened.
  final Set<String> hostFlowIds;

  /// What those flows are tagged with: `Host`, or whatever the host set
  /// `FannyAssets.extraCatalogLabel` to — `Remote` for a catalog off a URL.
  final String hostFlowLabel;

  /// Where each flow came from, by id — an asset key, or the host's label.
  /// Shown as the chip's tooltip, so the list answers "which of these is not
  /// in the build?" without opening anything.
  final Map<String, String> flowSourceById;
  final FlowDefinition? selectedFlow;
  final ValueChanged<FlowDefinition?> onFlowSelected;
  final ValueChanged<List<FlowDefinition>> onRunAllFlows;
  final ValueChanged<List<FlowDefinition>>? onRunFailedFlows;
  final ValueChanged<List<FlowDefinition>>? onExportCucumber;
  final VoidCallback onResetAllData;
  final bool isRunningAllFlows;
  final bool hasAnyFlowData;
  final bool isExportingCucumber;

  /// Case-insensitive query from the runner header search field.
  final String searchQuery;

  /// Clears the header search when the empty-state action is used.
  final VoidCallback? onClearSearch;

  const FlowListPanel({
    super.key,
    required this.flows,
    required this.flowStatesById,
    this.pastedFlowIds = const {},
    this.hostFlowIds = const {},
    this.hostFlowLabel = 'Host',
    this.flowSourceById = const {},
    required this.selectedFlow,
    required this.onFlowSelected,
    required this.onRunAllFlows,
    this.onRunFailedFlows,
    this.onExportCucumber,
    required this.onResetAllData,
    required this.isRunningAllFlows,
    required this.hasAnyFlowData,
    this.isExportingCucumber = false,
    this.searchQuery = '',
    this.onClearSearch,
  });

  @override
  State<FlowListPanel> createState() => _FlowListPanelState();
}

class _FlowListPanelState extends State<FlowListPanel> {
  static const _allDomain = 'all';
  static const _allLayer = 'all';

  String _selectedDomain = _allDomain;
  String _selectedLayer = _allLayer;
  _OutcomeFilter? _outcomeFilter;
  final _scrollController = ScrollController();
  final _domainChipScrollController = ScrollController();
  final _itemKeys = <String, GlobalKey>{};
  final _domainChipKeys = <String, GlobalKey>{};

  /// User overrides for Run All. Absent = follow the default rule
  /// (Manual off unless filters are narrowed; everything else on).
  final Map<String, bool> _runSelection = {};

  @override
  void didUpdateWidget(covariant FlowListPanel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.isRunningAllFlows && !oldWidget.isRunningAllFlows) {
      _outcomeFilter = null;
    }
    final selected = widget.selectedFlow;
    if (!widget.isRunningAllFlows || selected == null) return;
    final selectionChanged = oldWidget.selectedFlow?.id != selected.id;
    final runStarted = !oldWidget.isRunningAllFlows;
    if (selectionChanged || runStarted) {
      _revealFlow(selected.id);
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    _domainChipScrollController.dispose();
    super.dispose();
  }

  GlobalKey _domainChipKey(String id) =>
      _domainChipKeys.putIfAbsent(id, GlobalKey.new);

  void _revealDomainChip(String id) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final chipContext = _domainChipKeys[id]?.currentContext;
      if (chipContext == null) return;
      Scrollable.ensureVisible(
        chipContext,
        alignment: 0.5,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  GlobalKey _keyFor(String id) => _itemKeys.putIfAbsent(id, GlobalKey.new);

  void _revealFlow(String id) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final itemContext = _itemKeys[id]?.currentContext;
      if (itemContext != null) {
        Scrollable.ensureVisible(
          itemContext,
          alignment: 0.3,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
        return;
      }
      if (!_scrollController.hasClients) return;
      final index = _listEntries.indexWhere((entry) => entry.flow?.id == id);
      if (index < 0) return;
      final position = _scrollController.position;
      final target = (index * 56.0).clamp(0.0, position.maxScrollExtent);
      _scrollController.jumpTo(target);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final built = _itemKeys[id]?.currentContext;
        if (built == null) return;
        Scrollable.ensureVisible(
          built,
          alignment: 0.3,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOut,
        );
      });
    });
  }

  String _domainLabel(String domain) {
    if (domain.isEmpty) return 'General';
    return domain
        .split(RegExp(r'[_\s-]+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0].toUpperCase() + part.substring(1))
        .join(' ');
  }

  List<FlowDefinition> get _visibleFlows =>
      widget.flows.where((flow) => !flow.hidden).toList();

  List<(String id, String label)> get _availableDomains {
    final present = _visibleFlows.map((f) => f.domain).toSet();
    final chips = <(String, String)>[(_allDomain, 'All')];
    final domains =
        present
            .where((domain) => domain != 'general' && domain != FlowLayer.ui)
            .toList()
          ..sort();
    for (final domain in domains) {
      chips.add((domain, _domainLabel(domain)));
    }
    return chips;
  }

  bool get _hasMultipleLayers =>
      _visibleFlows.map((f) => f.layer).toSet().length > 1;

  List<(String id, String label)> get _availableLayers => [
    (_allLayer, 'All'),
    (FlowLayer.mw, 'Network'),
    (FlowLayer.ui, 'UI'),
  ];

  /// Flows matching every active filter except [ignoreDomain] / [ignoreLayer]
  /// / [ignoreOutcome]. Used so chip badges reflect the other axes
  /// (e.g. UI selected → domain chips show how many UI flows each domain has).
  List<FlowDefinition> _flowsForChipCounts({
    bool ignoreDomain = false,
    bool ignoreLayer = false,
    bool ignoreOutcome = false,
  }) {
    return _visibleFlows.where((flow) {
      if (!_matchesSearch(flow)) return false;
      final domainOk =
          ignoreDomain ||
          _selectedDomain == _allDomain ||
          flow.domain == _selectedDomain;
      final layerOk =
          ignoreLayer ||
          _selectedLayer == _allLayer ||
          flow.layer == _selectedLayer;
      final outcomeOk =
          ignoreOutcome ||
          _outcomeFilter == null ||
          _matchesOutcome(flow, _outcomeFilter!);
      return domainOk && layerOk && outcomeOk;
    }).toList();
  }

  int _countForDomainChip(String domainId) {
    final pool = _flowsForChipCounts(ignoreDomain: true);
    if (domainId == _allDomain) return pool.length;
    return pool.where((flow) => flow.domain == domainId).length;
  }

  int _countForLayerChip(String layerId) {
    final pool = _flowsForChipCounts(ignoreLayer: true);
    if (layerId == _allLayer) return pool.length;
    return pool.where((flow) => flow.layer == layerId).length;
  }

  List<FlowDefinition> get _domainFlows {
    return _visibleFlows.where((flow) {
      if (!_matchesSearch(flow)) return false;
      final domainOk =
          _selectedDomain == _allDomain || flow.domain == _selectedDomain;
      final layerOk =
          _selectedLayer == _allLayer || flow.layer == _selectedLayer;
      return domainOk && layerOk;
    }).toList();
  }

  List<FlowDefinition> get _filteredFlows {
    final filter = _outcomeFilter;
    if (filter == null) return _domainFlows;
    return _domainFlows.where((flow) => _matchesOutcome(flow, filter)).toList();
  }

  bool get _hasActiveSearch => widget.searchQuery.trim().isNotEmpty;

  bool get _hasActiveFilters =>
      _hasActiveSearch ||
      _selectedDomain != _allDomain ||
      _selectedLayer != _allLayer ||
      _outcomeFilter != null;

  /// Unfiltered catalog still skips Manual flows. Any domain/layer/outcome
  /// filter means the user chose that set, so Run All includes Manual too.
  bool get _filtersNarrowed =>
      _hasActiveSearch ||
      _selectedDomain != _allDomain ||
      _selectedLayer != _allLayer ||
      _outcomeFilter != null;

  bool _matchesSearch(FlowDefinition flow) {
    final query = widget.searchQuery.trim().toLowerCase();
    if (query.isEmpty) return true;
    if (flow.name.toLowerCase().contains(query)) return true;
    if (flow.id.toLowerCase().contains(query)) return true;
    if (flow.domain.toLowerCase().contains(query)) return true;
    if (flow.description.toLowerCase().contains(query)) return true;
    for (final tag in _searchTags(flow)) {
      if (tag.toLowerCase().contains(query)) return true;
    }
    return false;
  }

  List<String> _searchTags(FlowDefinition flow) {
    return [
      if (flow.layer == FlowLayer.ui) 'UI',
      if (flow.layer == FlowLayer.mw) 'Network',
      if (flow.mutates) 'Write',
      if (flow.excludeFromRunAll) 'Manual',
      if (widget.pastedFlowIds.contains(flow.id)) 'Pasted',
      if (widget.hostFlowIds.contains(flow.id)) widget.hostFlowLabel,
    ];
  }

  void _clearSearchAndFilters() {
    _applyFilters(() {
      _selectedDomain = _allDomain;
      _selectedLayer = _allLayer;
      _outcomeFilter = null;
    });
    widget.onClearSearch?.call();
  }

  bool _defaultIncluded(FlowDefinition flow) {
    if (_filtersNarrowed) return true;
    return !flow.excludeFromRunAll;
  }

  bool _isIncluded(FlowDefinition flow) =>
      _runSelection[flow.id] ?? _defaultIncluded(flow);

  void _toggleIncluded(FlowDefinition flow) {
    setState(() {
      _runSelection[flow.id] = !_isIncluded(flow);
    });
  }

  /// Same top-to-bottom order as the list (domains A–Z, then catalog order
  /// within each domain).
  List<FlowDefinition> get _runAllFlows {
    return [
      for (final entry in _listEntries)
        if (entry.flow != null && _isIncluded(entry.flow!)) entry.flow!,
    ];
  }

  List<FlowDefinition> get _failedFlows {
    return [
      for (final entry in _listEntries)
        if (entry.flow != null &&
            _isIncluded(entry.flow!) &&
            widget.flowStatesById[entry.flow!.id] is FlowRunnerStateError)
          entry.flow!,
    ];
  }

  bool _matchesOutcome(FlowDefinition flow, _OutcomeFilter filter) {
    final state = widget.flowStatesById[flow.id];
    return switch (filter) {
      _OutcomeFilter.passed => _isPassed(state),
      _OutcomeFilter.failed => _isFailed(state),
      _OutcomeFilter.notRun => _isNotRun(state),
    };
  }

  bool _isPassed(FlowRunnerState? state) {
    if (state is! FlowRunnerStateFlowCompleted) return false;
    final steps = state.completedSteps;
    if (steps.any((s) => s.errorMessage == 'Stopped by user')) return false;
    if (steps.any((s) => s.outcome == StepOutcome.blocked)) return false;
    return true;
  }

  bool _isFailed(FlowRunnerState? state) {
    if (state is FlowRunnerStateError) return true;
    if (state is FlowRunnerStateFlowCompleted) {
      return state.completedSteps.any(
        (s) => s.outcome == StepOutcome.blocked,
      );
    }
    return false;
  }

  bool _isNotRun(FlowRunnerState? state) =>
      state == null || state is FlowRunnerStateIdle;

  void _selectOutcome(_OutcomeFilter? filter) {
    _applyFilters(() => _outcomeFilter = filter);
  }

  Duration? _totalRunDuration(FlowRunnerState? state) {
    final steps = switch (state) {
      FlowRunnerStateFlowCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateError(:final completedSteps) => completedSteps,
      _ => null,
    };
    if (steps == null || steps.isEmpty) return null;
    var elapsedMs = 0;
    for (final step in steps) {
      final d = step.duration;
      if (d != null) elapsedMs += d.inMilliseconds;
    }
    if (elapsedMs <= 0) return null;
    return Duration(milliseconds: elapsedMs);
  }

  List<_ListEntry> get _listEntries {
    final filtered = _filteredFlows;
    if (_selectedDomain != _allDomain) {
      return [for (final flow in filtered) _ListEntry.flow(flow)];
    }

    final byDomain = <String, List<FlowDefinition>>{};
    for (final flow in filtered) {
      byDomain.putIfAbsent(flow.domain, () => []).add(flow);
    }

    final orderedDomains = byDomain.keys.toList()..sort();

    final entries = <_ListEntry>[];
    for (final domain in orderedDomains) {
      final flows = byDomain[domain]!;
      entries.add(
        _ListEntry.header(label: _domainLabel(domain), count: flows.length),
      );
      for (final flow in flows) {
        entries.add(_ListEntry.flow(flow));
      }
    }
    return entries;
  }

  void _applyFilters(VoidCallback update, {String? revealDomainChip}) {
    setState(update);
    _clearSelectionIfHidden();
    if (revealDomainChip != null) _revealDomainChip(revealDomainChip);
  }

  void _clearSelectionIfHidden() {
    final selected = widget.selectedFlow;
    if (selected == null) return;
    final stillVisible = _filteredFlows.any((flow) => flow.id == selected.id);
    if (!stillVisible) {
      widget.onFlowSelected(null);
    }
  }

  (int passed, int failed, int notRun) _outcomeCounts(
    List<FlowDefinition> visibleFlows,
  ) {
    var passed = 0;
    var failed = 0;
    var notRun = 0;
    for (final flow in visibleFlows) {
      final state = widget.flowStatesById[flow.id];
      if (_isPassed(state)) {
        passed++;
      } else if (_isFailed(state)) {
        failed++;
      } else if (_isNotRun(state)) {
        notRun++;
      }
    }
    return (passed, failed, notRun);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    if (_visibleFlows.isEmpty) {
      return Center(
        child: Text(
          'No flows found.\nAdd .json files to assets/dev_flows/.',
          textAlign: TextAlign.center,
          style: FannyStyles.bodySmall.copyWith(color: colors.muted),
        ),
      );
    }

    final state = FlowRunnerScope.watch(context).state;
    final isRunning =
        state is FlowRunnerStateRunning || widget.isRunningAllFlows;
    final domainFlows = _domainFlows;
    final filtered = _filteredFlows;
    final searchPool = _flowsForChipCounts(
      ignoreDomain: true,
      ignoreLayer: true,
      ignoreOutcome: true,
    );
    final (passed, failed, notRun) = _outcomeCounts(searchPool);
    final runnable = _runAllFlows;
    final failedFlows = _failedFlows;
    final exportable = filtered
        .where((flow) {
          final state = widget.flowStatesById[flow.id];
          return state != null && state is! FlowRunnerStateIdle;
        })
        .toList(growable: false);
    final domains = _availableDomains;
    final entries = _listEntries;
    final showFilters =
        domains.length > 1 || _hasMultipleLayers || _visibleFlows.isNotEmpty;
    final manualInView = domainFlows
        .where((flow) => flow.excludeFromRunAll)
        .length;
    final manualsExcluded = !_filtersNarrowed && manualInView > 0;
    final unknownActions = FlowCatalog.unknownActions;

    return Column(
      children: [
        if (unknownActions.isNotEmpty)
          Material(
            color: colors.warning.withValues(alpha: 0.18),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: colors.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Unknown actions: ${unknownActions.join(', ')}',
                      style: FannyStyles.bodySmall.copyWith(
                        color: colors.ink,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (showFilters)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wideFilters = constraints.maxWidth >= 520;
                final domainRail = domains.length > 1
                    ? SizedBox(
                        height: 40,
                        child: ListView.separated(
                          controller: _domainChipScrollController,
                          scrollDirection: Axis.horizontal,
                          itemCount: domains.length,
                          separatorBuilder: (_, _) => const SizedBox(width: 8),
                          itemBuilder: (context, index) {
                            final (id, label) = domains[index];
                            return KeyedSubtree(
                              key: _domainChipKey(id),
                              child: _DomainChip(
                                label: label,
                                count: _countForDomainChip(id),
                                selected: _selectedDomain == id,
                                onTap: isRunning
                                    ? null
                                    : () => _applyFilters(
                                        () => _selectedDomain = id,
                                        revealDomainChip: id,
                                      ),
                              ),
                            );
                          },
                        ),
                      )
                    : null;
                final layerControl = _hasMultipleLayers
                    ? _LayerSegmentedControl(
                        layers: _availableLayers,
                        selectedId: _selectedLayer,
                        countFor: _countForLayerChip,
                        onSelected: isRunning
                            ? null
                            : (id) =>
                                _applyFilters(() => _selectedLayer = id),
                      )
                    : null;
                final results = _OutcomeFilterBar(
                  total: searchPool.length,
                  passed: passed,
                  failed: failed,
                  notRun: notRun,
                  selected: _outcomeFilter,
                  onSelected: isRunning ? null : _selectOutcome,
                );

                if (wideFilters &&
                    domainRail != null &&
                    layerControl != null) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(child: domainRail),
                          const SizedBox(width: 12),
                          Expanded(child: layerControl),
                        ],
                      ),
                      const SizedBox(height: 8),
                      results,
                    ],
                  );
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (domainRail != null) domainRail,
                    if (layerControl != null) ...[
                      if (domainRail != null) const SizedBox(height: 8),
                      layerControl,
                    ],
                    if (domainRail != null || layerControl != null)
                      const SizedBox(height: 8),
                    results,
                  ],
                );
              },
            ),
          ),
        if (showFilters) Divider(height: 1, color: colors.line),
        Expanded(
          child: filtered.isEmpty
              ? _EmptyFilterState(
                  hasActiveFilters: _hasActiveFilters,
                  onClear: _hasActiveFilters ? _clearSearchAndFilters : null,
                )
              : ListView.builder(
                  controller: _scrollController,
                  clipBehavior: Clip.hardEdge,
                  itemCount: entries.length,
                  itemBuilder: (context, i) {
                    final entry = entries[i];
                    if (entry.isHeader) {
                      return _DomainHeader(
                        label: entry.headerLabel!,
                        count: entry.headerCount!,
                      );
                    }
                    final flow = entry.flow!;
                    final isSelected = flow.id == widget.selectedFlow?.id;
                    final included = _isIncluded(flow);
                    final flowState = widget.flowStatesById[flow.id];
                    final duration = _totalRunDuration(flowState);
                    return Ink(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? colors.blue.withValues(alpha: 0.06)
                            : Colors.transparent,
                        border: Border(
                          left: BorderSide(
                            color: isSelected
                                ? colors.blue
                                : Colors.transparent,
                            width: 2,
                          ),
                        ),
                      ),
                      child: ListTile(
                        key: _keyFor(flow.id),
                        dense: true,
                        visualDensity: VisualDensity.compact,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 0,
                        ),
                        leading: Checkbox(
                          value: included,
                          materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                          visualDensity: VisualDensity.compact,
                          activeColor: colors.blue,
                          onChanged: isRunning
                              ? null
                              : (_) => _toggleIncluded(flow),
                        ),
                        title: Text(
                          flow.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FannyStyles.proseSmall.copyWith(
                            color: colors.ink,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.w500,
                          ),
                        ),
                        subtitle: Row(
                          children: [
                            Text(
                              '${flow.steps.length} '
                              '${flow.steps.length == 1 ? 'step' : 'steps'}',
                              style: FannyStyles.caption.copyWith(
                                color: colors.muted,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                            if (flow.layer == FlowLayer.ui) ...[
                              const SizedBox(width: 6),
                              const _MetaLabel(label: 'UI'),
                            ],
                            if (flow.layer == FlowLayer.mw) ...[
                              const SizedBox(width: 6),
                              const _MetaLabel(label: 'Network'),
                            ],
                            if (flow.mutates) ...[
                              const SizedBox(width: 6),
                              const _MetaLabel(label: 'Write'),
                            ],
                            if (flow.excludeFromRunAll) ...[
                              const SizedBox(width: 6),
                              const _MetaLabel(label: 'Manual'),
                            ],
                            // Pasted stays a source chip (session-only). Host
                            // flows use the same compact meta pill as Write /
                            // Manual so the row reads as one family of tags.
                            if (widget.pastedFlowIds.contains(flow.id)) ...[
                              const SizedBox(width: 6),
                              _SourceChip(
                                label: 'Pasted',
                                icon: Icons.content_paste_outlined,
                                tooltip:
                                    widget.flowSourceById[flow.id] ??
                                    'Pasted into this session',
                              ),
                            ] else if (widget.hostFlowIds.contains(
                              flow.id,
                            )) ...[
                              const SizedBox(width: 6),
                              Tooltip(
                                message:
                                    'The app loaded this one at startup, not '
                                    'from its assets',
                                child: _MetaLabel(
                                  label: widget.hostFlowLabel,
                                ),
                              ),
                            ],
                          ],
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (duration != null) ...[
                              Text(
                                FannyPalette.formatCompactDuration(duration),
                                style: FannyStyles.caption.copyWith(
                                  color: colors.muted,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures(),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                            ],
                            _FlowStatusIcon(state: flowState),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: colors.muted.withValues(alpha: 0.7),
                            ),
                          ],
                        ),
                        onTap: () => widget.onFlowSelected(flow),
                      ),
                    );
                  },
                ),
        ),
        Divider(height: 1, color: colors.line),
        Material(
          color: colors.paper,
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: FannyAction(
                          text: widget.isRunningAllFlows
                              ? 'Running...'
                              : 'Run All (${runnable.length})',
                          icon: Icons.playlist_play,
                          onPressed: isRunning || runnable.isEmpty
                              ? null
                              : () => widget.onRunAllFlows(runnable),
                        ),
                      ),
                      const SizedBox(width: 8),
                      _MoreActionsButton(
                        isRunning: isRunning,
                        canReset: !isRunning && widget.hasAnyFlowData,
                        onReset: widget.onResetAllData,
                        exportLabel: widget.onExportCucumber != null &&
                                exportable.isNotEmpty
                            ? (widget.isExportingCucumber
                                ? 'Exporting…'
                                : 'Export Cucumber (${exportable.length})')
                            : null,
                        onExport: widget.onExportCucumber != null &&
                                exportable.isNotEmpty &&
                                !isRunning &&
                                !widget.isExportingCucumber
                            ? () => widget.onExportCucumber!(exportable)
                            : null,
                        runFailedLabel:
                            widget.onRunFailedFlows != null &&
                                failedFlows.isNotEmpty
                            ? 'Run failed (${failedFlows.length})'
                            : null,
                        onRunFailed:
                            widget.onRunFailedFlows != null &&
                                failedFlows.isNotEmpty &&
                                !isRunning
                            ? () => widget.onRunFailedFlows!(failedFlows)
                            : null,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _selectionCaption(
                      selected: runnable.length,
                      total: domainFlows.length,
                      manualCount: manualInView,
                      manualsExcluded: manualsExcluded,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: FannyStyles.caption.copyWith(
                      color: colors.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _selectionCaption({
    required int selected,
    required int total,
    required int manualCount,
    required bool manualsExcluded,
  }) {
    final base = '$selected of $total selected';
    if (manualCount <= 0) return base;
    if (manualsExcluded) return '$base · $manualCount Manual';
    return '$base · $manualCount Manual included';
  }
}

class _ListEntry {
  final FlowDefinition? flow;
  final String? headerLabel;
  final int? headerCount;

  const _ListEntry.flow(this.flow) : headerLabel = null, headerCount = null;

  const _ListEntry.header({required String label, required int count})
    : flow = null,
      headerLabel = label,
      headerCount = count;

  bool get isHeader => flow == null;
}

class _DomainHeader extends StatelessWidget {
  final String label;
  final int count;

  const _DomainHeader({required this.label, required this.count});

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Text(
                label.toUpperCase(),
                style: FannyStyles.captionStrong.copyWith(
                  color: colors.mutedStrong,
                  letterSpacing: 0.6,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count',
                style: FannyStyles.caption.copyWith(
                  color: colors.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Divider(height: 1, thickness: 1, color: colors.line),
        ],
      ),
    );
  }
}

class _EmptyFilterState extends StatelessWidget {
  final bool hasActiveFilters;
  final VoidCallback? onClear;

  const _EmptyFilterState({
    required this.hasActiveFilters,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              hasActiveFilters
                  ? 'No flows match search or filters.'
                  : 'No flows match the current filters.',
              textAlign: TextAlign.center,
              style: FannyStyles.bodySmall.copyWith(color: colors.muted),
            ),
            if (onClear != null) ...[
              const SizedBox(height: 12),
              TextButton(
                onPressed: onClear,
                style: TextButton.styleFrom(foregroundColor: colors.blue),
                child: const Text('Clear search & filters'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DomainChip extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback? onTap;

  const _DomainChip({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final radius = BorderRadius.circular(20);
    return Material(
      color: selected
          ? colors.blue.withValues(alpha: 0.08)
          : colors.paper,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? colors.blue : colors.line,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        customBorder: const StadiumBorder(),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: FannyStyles.captionStrong.copyWith(
                    color: selected ? colors.blue : colors.ink,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: selected
                        ? colors.blue.withValues(alpha: 0.12)
                        : colors.inset,
                    borderRadius: radius,
                  ),
                  child: Text(
                    '$count',
                    style: FannyStyles.caption.copyWith(
                      color: selected ? colors.blue : colors.mutedStrong,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LayerSegmentedControl extends StatelessWidget {
  final List<(String id, String label)> layers;
  final String selectedId;
  final int Function(String id) countFor;
  final ValueChanged<String>? onSelected;

  const _LayerSegmentedControl({
    required this.layers,
    required this.selectedId,
    required this.countFor,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.inset,
        borderRadius: BorderRadius.circular(FannyPalette.radius),
        border: Border.all(color: colors.line),
      ),
      child: Padding(
        padding: const EdgeInsets.all(3),
        child: SizedBox(
          height: 30,
          child: Row(
            children: [
              for (var i = 0; i < layers.length; i++)
                Expanded(
                  child: _LayerSegment(
                    label: layers[i].$2,
                    count: countFor(layers[i].$1),
                    selected: selectedId == layers[i].$1,
                    onTap: onSelected == null
                        ? null
                        : () => onSelected!(layers[i].$1),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LayerSegment extends StatelessWidget {
  final String label;
  final int count;
  final bool selected;
  final VoidCallback? onTap;

  const _LayerSegment({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    // Track is inset; selected needs an elevated fill that reads in both
    // modes — paper (white) on light, a step lighter than inset on dark.
    final selectedFill = colors.brightness == Brightness.dark
        ? Color.lerp(colors.inset, colors.ink, 0.14)!
        : colors.paper;
    final radius = BorderRadius.circular(FannyPalette.radiusCompact);
    return Material(
      color: selected ? selectedFill : Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: selected
            ? BorderSide(color: colors.line)
            : BorderSide.none,
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Text.rich(
              TextSpan(
                children: [
                  TextSpan(
                    text: label,
                    style: FannyStyles.captionStrong.copyWith(
                      color: selected ? colors.ink : colors.mutedStrong,
                    ),
                  ),
                  TextSpan(
                    text: ' $count',
                    style: FannyStyles.caption.copyWith(
                      color: selected ? colors.ink : colors.muted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
            ),
          ),
        ),
      ),
    );
  }
}

enum _DockAction { reset, export, runFailed }

class _MoreActionsButton extends StatelessWidget {
  final bool isRunning;
  final bool canReset;
  final VoidCallback onReset;
  final String? exportLabel;
  final VoidCallback? onExport;
  final String? runFailedLabel;
  final VoidCallback? onRunFailed;

  const _MoreActionsButton({
    required this.isRunning,
    required this.canReset,
    required this.onReset,
    required this.exportLabel,
    required this.onExport,
    required this.runFailedLabel,
    required this.onRunFailed,
  });

  @override
  Widget build(BuildContext context) {
    final hasExport = exportLabel != null;
    final hasRunFailed = runFailedLabel != null;
    final enabled = canReset || onExport != null || onRunFailed != null;
    return PopupMenuButton<_DockAction>(
      tooltip: 'More actions',
      enabled: enabled && !isRunning,
      offset: const Offset(0, -8),
      position: PopupMenuPosition.over,
      onSelected: (action) {
        switch (action) {
          case _DockAction.reset:
            onReset();
          case _DockAction.export:
            onExport?.call();
          case _DockAction.runFailed:
            onRunFailed?.call();
        }
      },
      itemBuilder: (context) => [
        PopupMenuItem(
          value: _DockAction.reset,
          enabled: canReset,
          child: const Text('Reset'),
        ),
        if (hasExport)
          PopupMenuItem(
            value: _DockAction.export,
            enabled: onExport != null,
            child: Text(exportLabel!),
          ),
        if (hasRunFailed)
          PopupMenuItem(
            value: _DockAction.runFailed,
            enabled: onRunFailed != null,
            child: Text(runFailedLabel!),
          ),
      ],
      child: Builder(
        builder: (context) {
          final colors = FannyPalette.of(context);
          return Material(
            color: colors.paper,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
              side: BorderSide(color: colors.line),
            ),
            child: SizedBox(
              width: 44,
              height: 40,
              child: Icon(Icons.more_horiz, size: 20, color: colors.ink),
            ),
          );
        },
      ),
    );
  }
}

enum _OutcomeFilter { passed, failed, notRun }

class _OutcomeFilterBar extends StatelessWidget {
  final int total;
  final int passed;
  final int failed;
  final int notRun;
  final _OutcomeFilter? selected;
  final ValueChanged<_OutcomeFilter?>? onSelected;

  const _OutcomeFilterBar({
    required this.total,
    required this.passed,
    required this.failed,
    required this.notRun,
    required this.selected,
    required this.onSelected,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final chips = <(String label, int count, _OutcomeFilter? filter, Color color)>[
      ('All', total, null, colors.mutedStrong),
      ('Passed', passed, _OutcomeFilter.passed, colors.green),
      ('Failed', failed, _OutcomeFilter.failed, colors.warm),
      ('Not run', notRun, _OutcomeFilter.notRun, colors.muted),
    ];

    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: chips.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          final (label, count, filter, color) = chips[index];
          final isSelected = selected == filter;
          final enabled = onSelected != null && (filter == null || count > 0);
          return _OutcomeChip(
            label: label,
            count: count,
            color: color,
            selected: isSelected,
            onTap: !enabled
                ? null
                : () => onSelected!(isSelected && filter != null ? null : filter),
          );
        },
      ),
    );
  }
}

class _OutcomeChip extends StatelessWidget {
  final String label;
  final int count;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  const _OutcomeChip({
    required this.label,
    required this.count,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final radius = BorderRadius.circular(20);
    final child = Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: selected
            ? color.withValues(alpha: 0.12)
            : colors.paper,
        borderRadius: radius,
        border: Border.all(
          color: selected ? color : colors.line,
          width: selected ? 1.5 : 1,
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          const SizedBox(width: 6),
          Text(
            label,
            style: FannyStyles.captionStrong.copyWith(
              color: selected ? colors.ink : colors.mutedStrong,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            '$count',
            style: FannyStyles.caption.copyWith(
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
    if (onTap == null) {
      return Opacity(opacity: 0.55, child: child);
    }
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: child,
      ),
    );
  }
}

/// Where a flow came from, as a chip the eye finds in a row of grey words.
class _SourceChip extends StatelessWidget {
  final String label;
  final IconData icon;
  final String tooltip;

  const _SourceChip({
    required this.label,
    required this.icon,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: colors.infoSoft,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: colors.info),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: colors.info),
            const SizedBox(width: 3),
            Text(
              label,
              style: FannyStyles.caption.copyWith(
                color: colors.info,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaLabel extends StatelessWidget {
  final String label;

  const _MetaLabel({required this.label});

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    // Manual / Write keep their tinted roles. Host (and any other origin
    // label such as "Remote") shares Manual's paper + hairline geometry so
    // it sits with the row meta pills instead of the info source chip.
    final (Color fill, Color ink, BorderSide? side) = switch (label) {
      'Manual' => (
        colors.paper,
        colors.mutedStrong,
        BorderSide(color: colors.line),
      ),
      'Write' => (
        colors.warningSoft,
        colors.mutedStrong,
        BorderSide(color: colors.warning.withValues(alpha: 0.45)),
      ),
      'UI' || 'Network' => (colors.inset, colors.mutedStrong, null),
      _ => (
        colors.paper,
        colors.mutedStrong,
        BorderSide(color: colors.line),
      ),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: fill,
        borderRadius: BorderRadius.circular(20),
        border: side == null ? null : Border.fromBorderSide(side),
      ),
      child: Text(
        label,
        style: FannyStyles.caption.copyWith(
          color: ink,
          fontSize: 10,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _FlowStatusIcon extends StatelessWidget {
  final FlowRunnerState? state;

  const _FlowStatusIcon({required this.state});

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final (IconData icon, Color iconColor, Color fill) = switch (state) {
      FlowRunnerStateRunning() => (
        Icons.hourglass_empty,
        colors.ink,
        colors.inset,
      ),
      FlowRunnerStateFlowCompleted(completedSteps: final steps) =>
        steps.any((s) => s.errorMessage == 'Stopped by user')
            ? (Icons.remove, colors.muted, colors.inset)
            : steps.any((s) => s.outcome == StepOutcome.blocked)
            ? (Icons.close, colors.warm, colors.dangerSoft)
            : (Icons.check, colors.green, colors.successSoft),
      FlowRunnerStateError() => (
        Icons.close,
        colors.warm,
        colors.dangerSoft,
      ),
      _ => (Icons.remove, colors.muted, colors.inset),
    };

    if (state is FlowRunnerStateRunning) {
      return Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: colors.inset,
          shape: BoxShape.circle,
        ),
        child: SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 1.5,
            color: colors.ink,
          ),
        ),
      );
    }

    return Container(
      width: 28,
      height: 28,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: Icon(icon, size: 14, color: iconColor),
    );
  }
}
