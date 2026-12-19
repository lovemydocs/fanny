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
    final exportable = filtered
        .where((flow) {
          final state = widget.flowStatesById[flow.id];
          return state != null && state is! FlowRunnerStateIdle;
        })
        .toList(growable: false);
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
                    return Ink(
                      decoration: BoxDecoration(
                        color: isSelected
                            ? FannyPalette.blue.withValues(alpha: 0.06)
                            : Colors.transparent,
                        border: Border(
                          left: BorderSide(
                            color: isSelected
                                ? FannyPalette.blue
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
                          activeColor: FannyPalette.blue,
                          onChanged: isRunning
                              ? null
                              : (_) => _toggleIncluded(flow),
                        ),
                        title: Text(
                          flow.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: FannyStyles.proseSmall.copyWith(
                            color: FannyPalette.ink,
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
                                color: FannyPalette.muted,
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
                            // Where a flow lives is not one more adjective
                            // like Write or Manual: it says whether editing
                            // it needs a release. So it reads as a chip, not
                            // as another grey word in the row.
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
                              _SourceChip(
                                label: widget.hostFlowLabel,
                                icon: Icons.cloud_outlined,
                                tooltip:
                                    'The app loaded this one at startup, not '
                                    'from its assets',
                              ),
                            ],
                          ],
                        ),
                        trailing: _FlowStatusIcon(
                          state: widget.flowStatesById[flow.id],
                        ),
                        onTap: () => widget.onFlowSelected(flow),
                      ),
                    );
                  },
                ),
        ),
        Divider(height: 1, color: FannyPalette.line),
        Material(
          color: FannyPalette.paper,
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
                if (widget.onExportCucumber != null &&
                    exportable.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Tooltip(
                    message:
                        'Exports results for visible flows with the current '
                        'filters, regardless of Run All checkboxes.',
                    child: FannyAction(
                      text: widget.isExportingCucumber
                          ? 'Exporting…'
                          : 'Export Cucumber (${exportable.length})',
                      icon: Icons.file_download_outlined,
                      filled: false,
                      onPressed: isRunning || widget.isExportingCucumber
                          ? null
                          : () => widget.onExportCucumber!(exportable),
                    ),
                  ),
                ],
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
      color: FannyPalette.inset,
      padding: const EdgeInsets.fromLTRB(14, 6, 14, 6),
      child: Row(
        children: [
          Text(
            label,
            style: FannyStyles.captionStrong.copyWith(
              color: FannyPalette.mutedStrong,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            '$count',
            style: FannyStyles.caption.copyWith(color: FannyPalette.muted),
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
    final radius = BorderRadius.circular(FannyTheme.radiusCompact);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: label,
                  style: FannyStyles.captionStrong.copyWith(
                    color: selected ? FannyPalette.blue : FannyPalette.ink,
                    decoration: selected ? TextDecoration.underline : null,
                    decorationColor: FannyPalette.blue,
                  ),
                ),
                TextSpan(
                  text: ' $count',
                  style: FannyStyles.caption.copyWith(
                    color: FannyPalette.muted,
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
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
      child: Wrap(
        spacing: 12,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          _ResultStat(
            count: passed,
            label: 'passed',
            color: FannyPalette.green,
          ),
          _ResultStat(
            count: failed,
            label: 'failed',
            color: FannyPalette.warm,
            selected: failedSelected,
            onTap: onFailedTap,
          ),
          _ResultStat(
            count: blocked,
            label: 'blocked',
            color: FannyPalette.mutedStrong,
            selected: blockedSelected,
            onTap: onBlockedTap,
          ),
        ],
      ),
    );
  }
}

class _ResultStat extends StatelessWidget {
  const _ResultStat({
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
            style: FannyStyles.captionStrong.copyWith(color: color),
          ),
          TextSpan(
            text: ' $label',
            style: FannyStyles.caption.copyWith(
              color: selected ? FannyPalette.ink : FannyPalette.muted,
              decoration: selected ? TextDecoration.underline : null,
            ),
          ),
        ],
      ),
    );
    if (onTap == null) return child;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(FannyTheme.radiusCompact),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 2),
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
    return Tooltip(
      message: tooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
        decoration: BoxDecoration(
          color: FannyPalette.infoSoft,
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: FannyPalette.info),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 11, color: FannyPalette.info),
            const SizedBox(width: 3),
            Text(
              label,
              style: FannyStyles.caption.copyWith(
                color: FannyPalette.info,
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
    return Text(
      label,
      style: FannyStyles.caption.copyWith(color: FannyPalette.muted),
    );
  }
}

class _FlowStatusIcon extends StatelessWidget {
  final FlowRunnerState? state;

  const _FlowStatusIcon({required this.state});

  @override
  Widget build(BuildContext context) {
    return switch (state) {
      FlowRunnerStateRunning() => SizedBox(
        width: 14,
        height: 14,
        child: CircularProgressIndicator(
          strokeWidth: 1.5,
          color: FannyPalette.ink,
        ),
      ),
      FlowRunnerStateFlowCompleted(completedSteps: final steps) => Icon(
        steps.any((s) => s.errorMessage == 'Stopped by user')
            ? Icons.remove
            : steps.any((s) => s.outcome == StepOutcome.blocked)
            ? Icons.close
            : Icons.check,
        color: steps.any((s) => s.errorMessage == 'Stopped by user')
            ? FannyPalette.muted
            : steps.any((s) => s.outcome == StepOutcome.blocked)
            ? FannyPalette.warm
            : FannyPalette.green,
        size: 14,
      ),
      FlowRunnerStateError() => Icon(
        Icons.close,
        color: FannyPalette.warm,
        size: 14,
      ),
      _ => const SizedBox.shrink(),
    };
  }
}
