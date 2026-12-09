import 'package:fanny/src/engine/flow_handler_registry.dart';
import 'package:fanny/src/models/flow_definition.dart';

/// In-memory index of loaded Fanny flows (MW + UI), including hidden ones.
abstract final class FlowCatalog {
  static List<FlowDefinition> _flows = const [];
  static List<String> _unknownActions = const [];

  static List<FlowDefinition> get all => _flows;

  /// Actions used by the catalog that are not in [FlowHandlerRegistry].
  /// Refreshed on every [replace].
  static List<String> get unknownActions => _unknownActions;

  static void replace(List<FlowDefinition> flows) {
    _flows = List.unmodifiable(flows);
    _unknownActions = List.unmodifiable(
      FlowHandlerRegistry.instance.unknownActionsIn(_flows),
    );
  }

  static FlowDefinition? byId(String id) {
    for (final flow in _flows) {
      if (flow.id == id) return flow;
    }
    return null;
  }
}
