import 'package:fanny/src/models/flow_definition.dart';

/// In-memory index of loaded Fanny flows (MW + UI), including hidden ones.
abstract final class FlowCatalog {
  static List<FlowDefinition> _flows = const [];

  static List<FlowDefinition> get all => _flows;

  static void replace(List<FlowDefinition> flows) {
    _flows = List.unmodifiable(flows);
  }

  static FlowDefinition? byId(String id) {
    for (final flow in _flows) {
      if (flow.id == id) return flow;
    }
    return null;
  }
}
