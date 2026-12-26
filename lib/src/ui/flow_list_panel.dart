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
                  const Icon(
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
                final results = hasRunResults
                    ? _ResultSummary(
                        passed: passed,
                        failed: failed,
                        blocked: blocked,
                        failedSelected:
                            _outcomeFilter == _OutcomeFilter.failed,
                        blockedSelected:
                            _outcomeFilter == _OutcomeFilter.blocked,
                        onFailedTap: isRunning || failed == 0
                            ? null
                            : () => _toggleOutcome(_OutcomeFilter.failed),
                        onBlockedTap: isRunning || blocked == 0
                            ? null
                            : () => _toggleOutcome(_OutcomeFilter.blocked),
                      )
                    : null;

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
                          layerControl,
                        ],
                      ),
                      if (results != null) ...[
                        const SizedBox(height: 8),
                        results,
                      ],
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
                    if (results != null) ...[
                      if (domainRail != null || layerControl != null)
                        const SizedBox(height: 8),
                      results,
                    ],
                  ],
                );
              },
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
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            _FlowStatusIcon(
                              state: widget.flowStatesById[flow.id],
                            ),
                            const SizedBox(width: 2),
                            Icon(
                              Icons.chevron_right,
                              size: 18,
                              color: FannyPalette.muted.withValues(alpha: 0.7),
                            ),
                          ],
                        ),
                        onTap: () => widget.onFlowSelected(flow),
                      ),
                    );
                  },
                ),
        ),
        const Divider(height: 1, color: FannyPalette.line),
        Material(
          color: FannyPalette.paper,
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
                      color: FannyPalette.muted,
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
                  color: FannyPalette.mutedStrong,
                  letterSpacing: 0.6,
                  fontSize: 11,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '$count',
                style: FannyStyles.caption.copyWith(
                  color: FannyPalette.muted,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          const Divider(height: 1, thickness: 1, color: FannyPalette.line),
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
    final radius = BorderRadius.circular(20);
    return Material(
      color: selected
          ? FannyPalette.blue.withValues(alpha: 0.08)
          : FannyPalette.paper,
      shape: StadiumBorder(
        side: BorderSide(
          color: selected ? FannyPalette.blue : FannyPalette.line,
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
                    color: selected ? FannyPalette.blue : FannyPalette.ink,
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
                        ? FannyPalette.blue.withValues(alpha: 0.12)
                        : FannyPalette.inset,
                    borderRadius: radius,
                  ),
                  child: Text(
                    '$count',
                    style: FannyStyles.caption.copyWith(
                      color: selected
                          ? FannyPalette.blue
                          : FannyPalette.mutedStrong,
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
    return DecoratedBox(
      decoration: BoxDecoration(
        color: FannyPalette.inset,
        borderRadius: BorderRadius.circular(FannyPalette.radius),
        border: Border.all(color: FannyPalette.line),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < layers.length; i++) ...[
            if (i > 0)
              Container(width: 1, height: 24, color: FannyPalette.line),
            _LayerSegment(
              label: layers[i].$2,
              count: countFor(layers[i].$1),
              selected: selectedId == layers[i].$1,
              onTap: onSelected == null
                  ? null
                  : () => onSelected!(layers[i].$1),
            ),
          ],
        ],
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
    return Material(
      color: selected ? FannyPalette.paper : Colors.transparent,
      borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 40, minWidth: 56),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  label,
                  style: FannyStyles.captionStrong.copyWith(
                    color: selected ? FannyPalette.blue : FannyPalette.ink,
                  ),
                ),
                Text(
                  '$count',
                  style: FannyStyles.caption.copyWith(
                    color: FannyPalette.muted,
                    fontSize: 10,
                    fontFeatures: const [FontFeature.tabularFigures()],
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
      child: Material(
        color: FannyPalette.paper,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
          side: const BorderSide(color: FannyPalette.line),
        ),
        child: const SizedBox(
          width: 44,
          height: 40,
          child: Icon(Icons.more_horiz, size: 20, color: FannyPalette.ink),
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
    final interactive = onTap != null;
    final radius = BorderRadius.circular(20);
    final child = Container(
      constraints: const BoxConstraints(minHeight: 32),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: selected
            ? color.withValues(alpha: 0.10)
            : (interactive ? FannyPalette.paper : FannyPalette.inset),
        borderRadius: radius,
        border: Border.all(
          color: selected
              ? color
              : (interactive ? FannyPalette.line : FannyPalette.line),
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
            '$count',
            style: FannyStyles.captionStrong.copyWith(
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
          const SizedBox(width: 4),
          Text(
            label,
            style: FannyStyles.caption.copyWith(
              color: selected ? FannyPalette.ink : FannyPalette.mutedStrong,
            ),
          ),
        ],
      ),
    );
    if (!interactive) return child;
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
    final (Color fill, Color ink, BorderSide? side) = switch (label) {
      'Manual' => (
        FannyPalette.paper,
        FannyPalette.mutedStrong,
        const BorderSide(color: FannyPalette.line),
      ),
      'Write' => (
        FannyPalette.warningSoft,
        FannyPalette.mutedStrong,
        BorderSide(color: FannyPalette.warning.withValues(alpha: 0.45)),
      ),
      _ => (FannyPalette.inset, FannyPalette.mutedStrong, null),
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
    final (IconData icon, Color iconColor, Color fill) = switch (state) {
      FlowRunnerStateRunning() => (
        Icons.hourglass_empty,
        FannyPalette.ink,
        FannyPalette.inset,
      ),
      FlowRunnerStateFlowCompleted(completedSteps: final steps) =>
        steps.any((s) => s.errorMessage == 'Stopped by user')
            ? (Icons.remove, FannyPalette.muted, FannyPalette.inset)
            : steps.any((s) => s.outcome == StepOutcome.blocked)
            ? (Icons.close, FannyPalette.warm, FannyPalette.dangerSoft)
            : (Icons.check, FannyPalette.green, FannyPalette.successSoft),
      FlowRunnerStateError() => (
        Icons.close,
        FannyPalette.warm,
        FannyPalette.dangerSoft,
      ),
      _ => (Icons.remove, FannyPalette.muted, FannyPalette.inset),
    };

    if (state is FlowRunnerStateRunning) {
      return Container(
        width: 28,
        height: 28,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          color: FannyPalette.inset,
          shape: BoxShape.circle,
        ),
        child: const SizedBox(
          width: 14,
          height: 14,
          child: CircularProgressIndicator(
            strokeWidth: 1.5,
            color: FannyPalette.ink,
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
