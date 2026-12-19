import 'dart:convert';

import 'package:flutter/services.dart';

import 'package:fanny/src/engine/fanny_assets.dart';
import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/engine/flow_catalog_paste.dart';
import 'package:fanny/src/engine/flow_handler_registry.dart';
import 'package:fanny/src/models/flow_definition.dart';

/// What one [FlowCatalogLoader.load] produced.
class FlowCatalogLoad {
  const FlowCatalogLoad({
    required this.flows,
    this.hostFlowIds = const {},
    this.sourceById = const {},
    this.notice,
  });

  /// Asset flows with [FannyAssets.extraCatalog] merged over them.
  final List<FlowDefinition> flows;

  /// Ids that came from the host catalog, which the list badges as Host.
  final Set<String> hostFlowIds;

  /// Where each flow came from, by id: the asset key it was read from, or
  /// [FannyAssets.extraCatalogLabel] for the ones the host handed over.
  ///
  /// "Which of these is the one I can edit without a release?" is a fair
  /// question to ask of a list of flows, and the answer used to exist only in
  /// whoever wired the app's head.
  final Map<String, String> sourceById;

  /// Why the host catalog was skipped, when it was. The asset flows stand.
  final String? notice;
}

/// Reads the flow catalog out of the asset bundle and the host.
///
/// Call it when something other than the runner page needs the flows: a test
/// that runs the catalog under `flutter test`, a script, your own screen.
/// It publishes what it read as [FlowCatalog.all], so one load serves
/// whatever asks next.
///
/// ```dart
/// final load = await FlowCatalogLoader.load();
/// for (final flow in load.flows.where((f) => !f.excludeFromRunAll)) { … }
/// ```
///
/// It used to live inside the runner page's State, which meant the catalog
/// only existed once a person had opened Fanny. A tool driving the app
/// through `ext.fanny.*` opens nothing, so `run` answered "No flow" with a
/// perfectly good catalog sitting in the bundle.
abstract final class FlowCatalogLoader {
  /// Loads assets, merges the host catalog over them, and publishes the
  /// result as [FlowCatalog.all].
  static Future<FlowCatalogLoad> load() async {
    final fromAssets = await _assetFlows();
    final load = await _mergeExtraCatalog(
      fromAssets.flows,
      assetSources: fromAssets.sourceById,
    );
    FlowCatalog.replace(load.flows);
    return load;
  }

  static Future<FlowCatalogLoad> _assetFlows() async {
    final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
    final keys = manifest
        .listAssets()
        .where(
          (k) => k.endsWith('.json') && FannyAssets.prefixes.any(k.startsWith),
        )
        .toList();

    final flows = <FlowDefinition>[];
    final sources = <String, String>{};
    for (final key in keys) {
      final content = await rootBundle.loadString(key);
      final decoded = jsonDecode(content) as Map<String, dynamic>;
      for (final raw in decoded['flows'] as List<dynamic>) {
        final flow = FlowDefinitionJson.fromJson(raw as Map<String, dynamic>);
        flows.add(flow);
        sources[flow.id] = key;
      }
    }
    return FlowCatalogLoad(flows: flows, sourceById: sources);
  }

  /// Merges [FannyAssets.extraCatalog] over assets. Failures keep assets.
  static Future<FlowCatalogLoad> _mergeExtraCatalog(
    List<FlowDefinition> fromAssets, {
    required Map<String, String> assetSources,
  }) async {
    final loader = FannyAssets.extraCatalog;
    if (loader == null) {
      return FlowCatalogLoad(flows: fromAssets, sourceById: assetSources);
    }

    String? text;
    try {
      text = await loader();
    } catch (error) {
      return FlowCatalogLoad(
        flows: fromAssets,
        sourceById: assetSources,
        notice: 'Host catalog failed: $error',
      );
    }
    if (text == null || text.trim().isEmpty) {
      return FlowCatalogLoad(flows: fromAssets, sourceById: assetSources);
    }

    final parsed = FlowCatalogPaste.parse(
      text,
      allowEmpty: true,
      knownFlowIds: {for (final flow in fromAssets) flow.id},
      hostActions: FlowHandlerRegistry.instance.registeredActions,
    );
    switch (parsed) {
      case FlowCatalogPasteError(:final message):
        return FlowCatalogLoad(
          flows: fromAssets,
          sourceById: assetSources,
          notice: message,
        );
      case FlowCatalogPasteOk(:final flows):
        if (flows.isEmpty) {
          return FlowCatalogLoad(flows: fromAssets, sourceById: assetSources);
        }
        final byId = <String, FlowDefinition>{
          for (final flow in fromAssets) flow.id: flow,
        };
        for (final flow in flows) {
          byId[flow.id] = flow;
        }
        return FlowCatalogLoad(
          flows: byId.values.toList(growable: false),
          hostFlowIds: {for (final flow in flows) flow.id},
          sourceById: {
            ...assetSources,
            for (final flow in flows) flow.id: FannyAssets.extraCatalogLabel,
          },
        );
    }
  }
}
