import 'package:flutter/foundation.dart';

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

  AsyncHandler get(String action) {
    final handler = _handlers[action];
    if (handler == null) throw UnregisteredActionException(action);
    return handler;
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
