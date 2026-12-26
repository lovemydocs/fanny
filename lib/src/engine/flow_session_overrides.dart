import 'package:flutter/foundation.dart';

import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/models/flow_definition.dart';

/// In-memory session replacements for catalog flows (paste / selector repair).
///
/// Asset JSON on disk is never modified. Overridden ids are badged like a
/// pasted catalog entry for the rest of the session.
abstract final class FlowSessionOverrides {
  static final Set<String> _ids = <String>{};
  static final Map<String, String> _labels = <String, String>{};

  /// Bumps when the override set or catalog contents change.
  static final ValueNotifier<int> generation = ValueNotifier<int>(0);

  /// Flow ids replaced for this session.
  static Set<String> get ids => Set<String>.unmodifiable(_ids);

  /// Label shown under a session override, by flow id.
  static String? labelFor(String id) => _labels[id];

  static bool contains(String id) => _ids.contains(id);

  /// Default source chip for a selector repair applied in the HUD / inspector.
  static const repairedLabel = 'Repaired in this session';

  /// Default source chip for a pasted catalog.
  static const pastedLabel = 'Pasted into this session';

  /// Merges [flows] into [FlowCatalog], marking each id as a session override.
  static void put(
    Iterable<FlowDefinition> flows, {
    String label = pastedLabel,
  }) {
    final list = flows.toList(growable: false);
    if (list.isEmpty) return;

    final byId = <String, FlowDefinition>{
      for (final flow in FlowCatalog.all) flow.id: flow,
    };
    for (final flow in list) {
      byId[flow.id] = flow;
      _ids.add(flow.id);
      _labels[flow.id] = label;
    }
    FlowCatalog.replace(byId.values.toList(growable: false));
    generation.value++;
  }

  /// Drops session tracking without restoring asset flows.
  ///
  /// Used by tests. Hosts that need a full restore should reload the catalog.
  @visibleForTesting
  static void clear() {
    _ids.clear();
    _labels.clear();
    generation.value++;
  }
}
