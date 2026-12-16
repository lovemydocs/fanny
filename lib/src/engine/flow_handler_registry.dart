import 'package:flutter/foundation.dart';
import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/engine/flow_step_expander.dart';
import 'package:fanny/src/models/flow_definition.dart';

typedef AsyncHandler =
    Future<Map<String, dynamic>> Function(Map<String, dynamic> params);

/// Maps flow action names to async handlers.
///
/// Register built-in `ui.*` actions with [registerFannyUiHandlers], then add
/// product-specific actions on [instance].
class FlowHandlerRegistry {
  FlowHandlerRegistry._();
  static final instance = FlowHandlerRegistry._();

  final _handlers = <String, AsyncHandler>{};

  void register(String action, AsyncHandler handler) {
    _handlers[action] = handler;
  }

  bool isRegistered(String action) => _handlers.containsKey(action);

  /// Every registered action name, for `FlowCatalogLint.hostActions`.
  Set<String> get registeredActions => _handlers.keys.toSet();

  AsyncHandler get(String action) {
    final handler = _handlers[action];
    if (handler == null) throw UnregisteredActionException(action);
    return handler;
  }

  /// Actions referenced by [flows] (including nested `ui.runFlow`) that have
  /// no handler. `ui.runFlow` itself is expanded away, so it is never listed.
  List<String> unknownActionsIn(Iterable<FlowDefinition> flows) {
    final unknown = <String>{};
    final visitedFlows = <String>{};
    for (final flow in flows) {
      _collectUnknownActions(
        flow.steps,
        unknown: unknown,
        visitedFlows: visitedFlows,
      );
    }
    final sorted = unknown.toList()..sort();
    return sorted;
  }

  void _collectUnknownActions(
    List<FlowStep> steps, {
    required Set<String> unknown,
    required Set<String> visitedFlows,
  }) {
    for (final step in steps) {
      if (step.action == FlowStepExpander.runFlowAction) {
        final flowId = step.params['flowId'] as String?;
        if (flowId == null || flowId.isEmpty) continue;
        if (!visitedFlows.add(flowId)) continue;
        final child = FlowCatalog.byId(flowId);
        if (child != null) {
          _collectUnknownActions(
            child.steps,
            unknown: unknown,
            visitedFlows: visitedFlows,
          );
        }
        continue;
      }
      if (!isRegistered(step.action)) {
        unknown.add(step.action);
      }
    }
  }

  @visibleForTesting
  void clear() => _handlers.clear();
}

class UnregisteredActionException implements Exception {
  final String action;
  const UnregisteredActionException(this.action);

  @override
  String toString() => 'No handler registered for action "$action"';
}
