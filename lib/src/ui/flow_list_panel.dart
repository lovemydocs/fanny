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
  final FlowDefinition? selectedFlow;
  final ValueChanged<FlowDefinition?> onFlowSelected;
  final ValueChanged<List<FlowDefinition>> onRunAllFlows;
  final ValueChanged<List<FlowDefinition>>? onRunFailedFlows;
  final VoidCallback onResetAllData;
  final bool isRunningAllFlows;
  final bool hasAnyFlowData;

  const FlowListPanel({
    super.key,
    required this.flows,
    required this.flowStatesById,
    this.pastedFlowIds = const {},
    this.hostFlowIds = const {},
    required this.selectedFlow,
    required this.onFlowSelected,
    required this.onRunAllFlows,
    this.onRunFailedFlows,
    required this.onResetAllData,
    required this.isRunningAllFlows,
    required this.hasAnyFlowData,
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
  final _itemKeys = <String, GlobalKey>{};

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
    super.dispose();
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
      final target = (index * 96.0).clamp(0.0, position.maxScrollExtent);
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
    (_allLayer, 'All layers'),
    (FlowLayer.mw, 'Network'),
    (FlowLayer.ui, 'UI'),
  ];

  /// Flows matching every active filter except [ignoreDomain] / [ignoreLayer].
  /// Used so chip badges reflect the other axes (e.g. UI selected → domain
  /// chips show how many UI flows each domain has).
  List<FlowDefinition> _flowsForChipCounts({
    bool ignoreDomain = false,
    bool ignoreLayer = false,
  }) {
    return _visibleFlows.where((flow) {
      final domainOk =
          ignoreDomain ||
          _selectedDomain == _allDomain ||
          flow.domain == _selectedDomain;
      final layerOk =
          ignoreLayer ||
          _selectedLayer == _allLayer ||
          flow.layer == _selectedLayer;
      final outcomeOk =
          _outcomeFilter == null || _matchesOutcome(flow, _outcomeFilter!);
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

  /// Unfiltered catalog still skips Manual flows. Any domain/layer/outcome
  /// filter means the user chose that set, so Run All includes Manual too.
  bool get _filtersNarrowed =>
      _selectedDomain != _allDomain ||
      _selectedLayer != _allLayer ||
      _outcomeFilter != null;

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
      _OutcomeFilter.failed => state is FlowRunnerStateError,
      _OutcomeFilter.blocked =>
        state is FlowRunnerStateFlowCompleted &&
            state.completedSteps.any((s) => s.outcome == StepOutcome.blocked),
    };
  }

  void _toggleOutcome(_OutcomeFilter filter) {
    _applyFilters(() {
      _outcomeFilter = _outcomeFilter == filter ? null : filter;
    });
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

  void _applyFilters(VoidCallback update) {
    setState(update);
    _clearSelectionIfHidden();
  }

  void _clearSelectionIfHidden() {
    final selected = widget.selectedFlow;
    if (selected == null) return;
    final stillVisible = _filteredFlows.any((flow) => flow.id == selected.id);
    if (!stillVisible) {
      widget.onFlowSelected(null);
    }
  }

  (int passed, int failed, int blocked) _counts(
    List<FlowDefinition> visibleFlows,
  ) {
    var passed = 0;
    var failed = 0;
    var blocked = 0;
    for (final flow in visibleFlows) {
      final state = widget.flowStatesById[flow.id];
      if (state is FlowRunnerStateError) {
        failed++;
        continue;
      }
      if (state is FlowRunnerStateFlowCompleted) {
        final steps = state.completedSteps;
        if (steps.any((s) => s.outcome == StepOutcome.blocked)) {
          blocked++;
        } else if (steps.any((s) => s.errorMessage == 'Stopped by user')) {
          continue;
        } else {
          passed++;
        }
      }
    }
    return (passed, failed, blocked);
  }

  @override
  Widget build(BuildContext context) {
    if (_visibleFlows.isEmpty) {
      return Center(
        child: Text(
          'No flows found.\nAdd .json files to assets/dev_flows/.',
          textAlign: TextAlign.center,
          style: FannyStyles.bodySmall.copyWith(color: FannyPalette.muted),
        ),
      );
    }

    final state = FlowRunnerScope.watch(context).state;
    final isRunning =
        state is FlowRunnerStateRunning || widget.isRunningAllFlows;
    final domainFlows = _domainFlows;
    final filtered = _filteredFlows;
    final (passed, failed, blocked) = _counts(domainFlows);
    final runnable = _runAllFlows;
    final failedFlows = _failedFlows;
    final domains = _availableDomains;
    final entries = _listEntries;
    final hasRunResults = passed > 0 || failed > 0 || blocked > 0;
    final manualInView = domainFlows
        .where((flow) => flow.excludeFromRunAll)
        .length;
    final manualsExcluded = !_filtersNarrowed && manualInView > 0;
    final unknownActions = FlowCatalog.unknownActions;

    return Column(
      children: [
        if (unknownActions.isNotEmpty)
          Material(
            color: FannyPalette.warning.withValues(alpha: 0.18),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 18,
                    color: FannyPalette.warning,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Unknown actions: ${unknownActions.join(', ')}',
                      style: FannyStyles.bodySmall.copyWith(
                        color: FannyPalette.ink,
                        fontSize: 12,
                        height: 1.35,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        if (domains.length > 1 || _hasMultipleLayers || hasRunResults)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (domains.length > 1)
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (id, label) in domains)
                        _DomainChip(
                          label: label,
                          count: _countForDomainChip(id),
                          selected: _selectedDomain == id,
                          onTap: isRunning
                              ? null
                              : () => _applyFilters(() => _selectedDomain = id),
                        ),
                    ],
                  ),
                if (_hasMultipleLayers) ...[
                  if (domains.length > 1) const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final (id, label) in _availableLayers)
                        _DomainChip(
                          label: label,
                          count: _countForLayerChip(id),
                          selected: _selectedLayer == id,
                          onTap: isRunning
                              ? null
                              : () => _applyFilters(() => _selectedLayer = id),
                        ),
                    ],
                  ),
                ],
                if (hasRunResults) ...[
                  if (domains.length > 1 || _hasMultipleLayers)
                    const SizedBox(height: 8),
                  _ResultSummary(
                    passed: passed,
                    failed: failed,
                    blocked: blocked,
                    failedSelected: _outcomeFilter == _OutcomeFilter.failed,
                    blockedSelected: _outcomeFilter == _OutcomeFilter.blocked,
                    onFailedTap: isRunning || failed == 0
                        ? null
                        : () => _toggleOutcome(_OutcomeFilter.failed),
                    onBlockedTap: isRunning || blocked == 0
                        ? null
                        : () => _toggleOutcome(_OutcomeFilter.blocked),
                  ),
                ],
              ],
            ),
          ),
        if (domains.length > 1 || _hasMultipleLayers || hasRunResults)
          const Divider(height: 1),
        Expanded(
          child: filtered.isEmpty
              ? Center(
                  child: Text(
                    'No flows match the current filters.',
                    style: FannyStyles.bodySmall.copyWith(
                      color: FannyPalette.muted,
                    ),
                  ),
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
                    final tile = ListTile(
                      key: _keyFor(flow.id),
                      selected: isSelected,
                      selectedColor: FannyPalette.blue,
                      selectedTileColor: FannyTheme.isTerminal
                          ? FannyPalette.surface
                          : FannyPalette.blue.withValues(alpha: 0.12),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      leading: Checkbox(
                        value: included,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        visualDensity: VisualDensity.compact,
                        activeColor: FannyPalette.blue,
                        onChanged: isRunning
                            ? null
                            : (_) => _toggleIncluded(flow),
                      ),
                      title: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            flow.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: FannyStyles.bodySmall.copyWith(
                              color: FannyPalette.ink,
                              fontSize: 15,
                              fontWeight: isSelected
                                  ? FontWeight.bold
                                  : FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Row(
                            children: [
                              Text(
                                '${flow.steps.length} '
                                '${flow.steps.length == 1 ? 'step' : 'steps'}',
                                style: FannyStyles.bodySmall.copyWith(
                                  color: FannyPalette.muted,
                                  fontSize: 12,
                                  fontFamily: FannyTheme.isTerminal
                                      ? 'monospace'
                                      : null,
                                ),
                              ),
                              if (flow.layer == FlowLayer.ui) ...[
                                const SizedBox(width: 6),
                                const _LayerBadge(label: 'UI'),
                              ],
                              if (flow.layer == FlowLayer.mw) ...[
                                const SizedBox(width: 6),
                                const _LayerBadge(label: 'Network'),
                              ],
                              if (flow.mutates) ...[
                                const SizedBox(width: 4),
                                const _WriteBadge(),
                              ],
                              if (flow.excludeFromRunAll) ...[
                                const SizedBox(width: 4),
                                const _ManualBadge(),
                              ],
                              if (widget.pastedFlowIds.contains(flow.id)) ...[
                                const SizedBox(width: 4),
                                const _PastedBadge(),
                              ],
                              if (widget.hostFlowIds.contains(flow.id)) ...[
                                const SizedBox(width: 4),
                                const _HostBadge(),
                              ],
                            ],
                          ),
                          if (flow.description.isNotEmpty) ...[
                            const SizedBox(height: 2),
                            Text(
                              flow.description,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: FannyStyles.bodySmall.copyWith(
                                color: FannyPalette.muted,
                                fontSize: 12,
                                height: 1.3,
                              ),
                            ),
                          ],
                        ],
                      ),
                      trailing: _FlowStatusIcon(
                        state: widget.flowStatesById[flow.id],
                      ),
                      onTap: () => widget.onFlowSelected(flow),
                    );
                    if (!FannyTheme.isTerminal || !isSelected) {
                      return tile;
                    }
                    return DecoratedBox(
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: FannyPalette.blue, width: 2),
                        ),
                      ),
                      child: tile,
                    );
                  },
                ),
        ),
        Divider(height: 1, color: FannyPalette.line),
        Material(
          color: FannyTheme.isTerminal
              ? FannyPalette.surface
              : FannyPalette.paper,
          elevation: FannyTheme.useElevation ? 8 : 0,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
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
                        keycap: 'a',
                        onPressed: isRunning || runnable.isEmpty
                            ? null
                            : () => widget.onRunAllFlows(runnable),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FannyAction(
                      text: 'Reset',
                      icon: Icons.refresh,
                      filled: false,
                      keycap: 'r',
                      onPressed: isRunning || !widget.hasAnyFlowData
                          ? null
                          : widget.onResetAllData,
                    ),
                  ],
                ),
                if (widget.onRunFailedFlows != null &&
                    failedFlows.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  FannyAction(
                    text: 'Run failed (${failedFlows.length})',
                    icon: Icons.replay,
                    filled: false,
                    keycap: 'f',
                    onPressed: isRunning
                        ? null
                        : () => widget.onRunFailedFlows!(failedFlows),
                  ),
                ],
                if (manualsExcluded)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      '$manualInView Manual flow(s) excluded from '
                      'Run All · filter UI or a domain to include them',
                      style: FannyStyles.bodySmall.copyWith(
                        color: FannyPalette.muted,
                        fontSize: 11,
                      ),
                    ),
                  )
                else if (manualInView > 0 && _filtersNarrowed)
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      'Including $manualInView Manual flow(s) '
                      'in this filter',
                      style: FannyStyles.bodySmall.copyWith(
                        color: FannyPalette.muted,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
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
    return Container(
      width: double.infinity,
      color: FannyPalette.line.withValues(alpha: 0.55),
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Text(
            label.toUpperCase(),
            style: FannyStyles.bodySmall.copyWith(
              color: FannyPalette.ink,
              fontWeight: FontWeight.w700,
              fontSize: 11,
              letterSpacing: 0.5,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: FannyStyles.bodySmall.copyWith(
              color: FannyPalette.muted,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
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
    final labelColor = selected ? FannyPalette.paper : FannyPalette.ink;
    final countColor = selected
        ? FannyPalette.paper.withValues(alpha: 0.85)
        : FannyPalette.muted;

    final radius = BorderRadius.circular(FannyTheme.radiusPill);
    return Material(
      color: selected
          ? FannyPalette.blue
          : (FannyTheme.isTerminal ? FannyPalette.surface : FannyPalette.paper),
      borderRadius: radius,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: radius,
            border: Border.all(
              color: selected ? FannyPalette.blue : FannyPalette.mutedStrong,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                style: FannyStyles.bodySmall.copyWith(
                  color: labelColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 13,
                  height: 1.2,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count',
                style: FannyStyles.bodySmall.copyWith(
                  color: countColor,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                  height: 1.2,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _OutcomeFilter { failed, blocked }

class _ResultSummary extends StatelessWidget {
  final int passed;
  final int failed;
  final int blocked;
  final bool failedSelected;
  final bool blockedSelected;
  final VoidCallback? onFailedTap;
  final VoidCallback? onBlockedTap;

  const _ResultSummary({
    required this.passed,
    required this.failed,
    required this.blocked,
    required this.failedSelected,
    required this.blockedSelected,
    required this.onFailedTap,
    required this.onBlockedTap,
  });

  @override
  Widget build(BuildContext context) {
    if (FannyTheme.isTerminal) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
        child: Row(
          children: [
            _K9sStat(count: passed, label: 'ok', color: FannyPalette.green),
            const SizedBox(width: 12),
            _K9sStat(
              count: failed,
              label: 'fail',
              color: FannyPalette.warm,
              selected: failedSelected,
              onTap: onFailedTap,
            ),
            const SizedBox(width: 12),
            _K9sStat(
              count: blocked,
              label: 'block',
              color: FannyPalette.mutedStrong,
              selected: blockedSelected,
              onTap: onBlockedTap,
            ),
          ],
        ),
      );
    }
    return Material(
      color: FannyPalette.paper,
      elevation: 1,
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _ResultSummaryItem(
              color: FannyPalette.green,
              label: 'Passed $passed',
            ),
            const SizedBox(width: 10),
            _ResultSummaryItem(
              color: FannyPalette.warm,
              label: 'Failed $failed',
              selected: failedSelected,
              onTap: onFailedTap,
            ),
            const SizedBox(width: 10),
            _ResultSummaryItem(
              color: FannyPalette.ink,
              label: 'Blocked $blocked',
              selected: blockedSelected,
              onTap: onBlockedTap,
            ),
          ],
        ),
      ),
    );
  }
}

class _K9sStat extends StatelessWidget {
  const _K9sStat({
    required this.count,
    required this.label,
    required this.color,
    this.selected = false,
    this.onTap,
  });

  final int count;
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final child = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: '$count',
            style: FannyStyles.mono.copyWith(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          TextSpan(
            text: ' $label',
            style: FannyStyles.caption.copyWith(
              color: selected ? FannyPalette.ink : FannyPalette.muted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return child;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(FannyTheme.radius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
        child: child,
      ),
    );
  }
}

class _ResultSummaryItem extends StatelessWidget {
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  const _ResultSummaryItem({
    required this.color,
    required this.label,
    this.selected = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: FannyStyles.bodySmall.copyWith(
            color: FannyPalette.ink,
            fontSize: 11,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
          ),
        ),
      ],
    );
    if (onTap == null) return row;
    return Tooltip(
      message: selected ? 'Show all flows' : 'Show only these flows',
      child: Material(
        color: selected ? color.withValues(alpha: 0.16) : Colors.transparent,
        borderRadius: BorderRadius.circular(FannyTheme.radiusPill),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(FannyTheme.radiusPill),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            child: row,
          ),
        ),
      ),
    );
  }
}

class _LayerBadge extends StatelessWidget {
  final String label;

  const _LayerBadge({required this.label});

  @override
  Widget build(BuildContext context) {
    final color = FannyPalette.ink;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(FannyTheme.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        label,
        style: FannyStyles.bodySmall.copyWith(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _WriteBadge extends StatelessWidget {
  const _WriteBadge();

  @override
  Widget build(BuildContext context) {
    final color = FannyPalette.blue;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(FannyTheme.radiusPill),
        border: Border.all(color: color.withValues(alpha: 0.5)),
      ),
      child: Text(
        'Write',
        style: FannyStyles.bodySmall.copyWith(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _ManualBadge extends StatelessWidget {
  const _ManualBadge();

  @override
  Widget build(BuildContext context) {
    final color = FannyPalette.info;
    return Tooltip(
      message: 'Not included in Run All',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.15),
          borderRadius: BorderRadius.circular(FannyTheme.radiusPill),
          border: Border.all(color: color.withValues(alpha: 0.5)),
        ),
        child: Text(
          'Manual',
          style: FannyStyles.bodySmall.copyWith(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _HostBadge extends StatelessWidget {
  const _HostBadge();

  @override
  Widget build(BuildContext context) {
    final color = FannyPalette.blue;
    return Tooltip(
      message: 'Loaded by the app when Fanny opened',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(FannyTheme.radiusPill),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Text(
          'Host',
          style: FannyStyles.bodySmall.copyWith(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

class _PastedBadge extends StatelessWidget {
  const _PastedBadge();

  @override
  Widget build(BuildContext context) {
    final color = FannyPalette.mutedStrong;
    return Tooltip(
      message: 'Pasted this session; gone when you leave Fanny',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(FannyTheme.radiusPill),
          border: Border.all(color: color.withValues(alpha: 0.45)),
        ),
        child: Text(
          'Pasted',
          style: FannyStyles.bodySmall.copyWith(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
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
    if (FannyTheme.isTerminal) {
      return switch (state) {
        FlowRunnerStateRunning() => Text(
          'run',
          style: FannyStyles.mono.copyWith(
            color: FannyPalette.blue,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        FlowRunnerStateFlowCompleted(completedSteps: final steps) => Text(
          steps.any((s) => s.errorMessage == 'Stopped by user')
              ? 'stop'
              : steps.any((s) => s.outcome == StepOutcome.blocked)
              ? 'block'
              : 'ok',
          style: FannyStyles.mono.copyWith(
            color: steps.any((s) => s.errorMessage == 'Stopped by user')
                ? FannyPalette.muted
                : steps.any((s) => s.outcome == StepOutcome.blocked)
                ? FannyPalette.warning
                : FannyPalette.green,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        FlowRunnerStateError() => Text(
          'fail',
          style: FannyStyles.mono.copyWith(
            color: FannyPalette.warm,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
        _ => const SizedBox.shrink(),
      };
    }
    return switch (state) {
      FlowRunnerStateRunning() => SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: FannyPalette.blue,
        ),
      ),
      FlowRunnerStateFlowCompleted(completedSteps: final steps) => Icon(
        steps.any((s) => s.errorMessage == 'Stopped by user')
            ? Icons.stop_circle_outlined
            : steps.any((s) => s.outcome == StepOutcome.blocked)
            ? Icons.warning_amber_rounded
            : Icons.check_circle,
        color: steps.any((s) => s.errorMessage == 'Stopped by user')
            ? FannyPalette.muted
            : steps.any((s) => s.outcome == StepOutcome.blocked)
            ? FannyPalette.ink
            : FannyPalette.green,
        size: 20,
      ),
      FlowRunnerStateError() => Icon(
        Icons.error_outline,
        color: FannyPalette.warm,
        size: 20,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}
