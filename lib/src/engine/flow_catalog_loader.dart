import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'package:fanny/src/engine/fanny_assets.dart';
import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/engine/flow_catalog_paste.dart';
import 'package:fanny/src/engine/flow_handler_registry.dart';
import 'package:fanny/src/engine/flow_source_location.dart';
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
/// **One unreadable file does not take the rest with it.** A `*.json` that
/// does not parse, or whose shape is wrong, is skipped and named in
/// [FlowCatalogLoad.notice]; everything that parses loads. It used to throw
/// out of [load], so a comma in the wrong place left the HUD with no flows at
/// all and `ext.fanny.run` answering "No flow" — the host catalog path below
/// had been careful about this from the start, and the asset path never was.
/// `dart run fanny:fanny_lint` still catches these before a build; this is
/// about the app already in someone's hands.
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
  /// Shared in-flight load so a preload and a first tap do not race twice.
  static Future<FlowCatalogLoad>? _inFlight;

  /// Loads assets, merges the host catalog over them, and publishes the
  /// result as [FlowCatalog.all].
  static Future<FlowCatalogLoad> load() {
    final existing = _inFlight;
    if (existing != null) return existing;
    late final Future<FlowCatalogLoad> future;
    future = _loadBody().whenComplete(() {
      if (identical(_inFlight, future)) _inFlight = null;
    });
    _inFlight = future;
    return future;
  }

  static Future<FlowCatalogLoad> _loadBody() async {
    final fromAssets = await _assetFlows();
    final merged = await _mergeExtraCatalog(
      fromAssets.flows,
      assetSources: fromAssets.sourceById,
    );
    final load = fromAssets.notice == null
        ? merged
        : FlowCatalogLoad(
            flows: merged.flows,
            hostFlowIds: merged.hostFlowIds,
            sourceById: merged.sourceById,
            notice: [
              fromAssets.notice!,
              if (merged.notice != null) merged.notice!,
            ].join('\n'),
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
    return readCatalogs(keys, rootBundle.loadString);
  }

  /// Reads and parses [keys] with [read], keeping whatever parses.
  ///
  /// Asset reads run in parallel via [Future.wait]; parsing stays sequential
  /// so flow order and skip notices stay stable.
  ///
  /// Split out from the bundle so the skipping can be tested: this package's
  /// own test bundle has no flow assets, which is exactly why the asset path
  /// went years without one.
  @visibleForTesting
  static Future<FlowCatalogLoad> readCatalogs(
    Iterable<String> keys,
    Future<String> Function(String key) read,
  ) async {
    final keyList = keys.toList(growable: false);
    final reads = await Future.wait([
      for (final key in keyList)
        () async {
          try {
            return (key: key, content: await read(key), error: null);
          } catch (error) {
            return (key: key, content: null, error: error);
          }
        }(),
    ]);

    final flows = <FlowDefinition>[];
    final sources = <String, String>{};
    final assetEntries = <({FlowDefinition flow, String asset, int index})>[];
    final skipped = <String>[];

    for (final result in reads) {
      final key = result.key;
      final error = result.error;
      if (error != null) {
        skipped.add('$key could not be read: $error');
        continue;
      }
      final content = result.content;
      if (content == null) {
        skipped.add('$key could not be read');
        continue;
      }
      try {
        final decoded = jsonDecode(content);
        if (decoded is! Map) {
          skipped.add('$key is not a JSON object');
          continue;
        }
        final raw = decoded['flows'];
        if (raw is! List) {
          skipped.add('$key has no "flows" array');
          continue;
        }
        for (var flowIndex = 0; flowIndex < raw.length; flowIndex++) {
          final entry = raw[flowIndex];
          try {
            final flow = FlowDefinitionJson.fromJson(
              Map<String, dynamic>.from(entry as Map),
            );
            flows.add(flow);
            sources[flow.id] = key;
            assetEntries.add((flow: flow, asset: key, index: flowIndex));
          } catch (parseError) {
            skipped.add('a flow in $key could not be read: $parseError');
          }
        }
      } catch (parseError) {
        skipped.add('$key could not be read: $parseError');
      }
    }

    final seen = <String>{};
    final duplicateIds = {
      for (final flow in flows)
        if (!seen.add(flow.id)) flow.id,
    };
    for (final entry in assetEntries) {
      if (!duplicateIds.contains(entry.flow.id)) {
        FlowSourceLocation.attach(entry.flow, entry.asset, entry.index);
      }
    }

    return FlowCatalogLoad(
      flows: flows,
      sourceById: sources,
      notice: skipped.isEmpty
          ? null
          : 'Skipped ${skipped.length} of ${keyList.length} catalogs: '
                '${skipped.join('; ')}',
    );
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
