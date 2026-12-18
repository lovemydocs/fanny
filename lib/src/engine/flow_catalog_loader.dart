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
    this.notice,
  });

  /// Asset flows with [FannyAssets.extraCatalog] merged over them.
  final List<FlowDefinition> flows;

  /// Ids that came from the host catalog, which the list badges as Host.
  final Set<String> hostFlowIds;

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
    final load = await _mergeExtraCatalog(fromAssets);
    FlowCatalog.replace(load.flows);
    return load;
  }

  static Future<List<FlowDefinition>> _assetFlows() async {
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
    return flows;
  }

  /// Merges [FannyAssets.extraCatalog] over assets. Failures keep assets.
  static Future<FlowCatalogLoad> _mergeExtraCatalog(
    List<FlowDefinition> fromAssets,
  ) async {
    final loader = FannyAssets.extraCatalog;
    if (loader == null) return FlowCatalogLoad(flows: fromAssets);

    String? text;
    try {
      text = await loader();
    } catch (error) {
      return FlowCatalogLoad(
        flows: fromAssets,
        notice: 'Host catalog failed: $error',
      );
    }
    if (text == null || text.trim().isEmpty) {
      return FlowCatalogLoad(flows: fromAssets);
    }

    final parsed = FlowCatalogPaste.parse(
      text,
      allowEmpty: true,
      knownFlowIds: {for (final flow in fromAssets) flow.id},
      hostActions: FlowHandlerRegistry.instance.registeredActions,
    );
    switch (parsed) {
      case FlowCatalogPasteError(:final message):
        return FlowCatalogLoad(flows: fromAssets, notice: message);
      case FlowCatalogPasteOk(:final flows):
        if (flows.isEmpty) return FlowCatalogLoad(flows: fromAssets);
        final byId = <String, FlowDefinition>{
          for (final flow in fromAssets) flow.id: flow,
        };
        for (final flow in flows) {
          byId[flow.id] = flow;
        }
        return FlowCatalogLoad(
          flows: byId.values.toList(growable: false),
          hostFlowIds: {for (final flow in flows) flow.id},
        );
    }
  }
}
