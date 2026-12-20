import 'package:fanny/src/engine/flow_token_resolver.dart';
import 'package:fanny/src/models/step_result.dart';

class FlowExecutionContext {
  final List<StepResult> steps = [];

  /// Flow-scoped values from step `extract` maps. Later extracts with the
  /// same key overwrite earlier ones. Prefer `$vars.field` over `$steps[N]`
  /// so inserting steps does not break references.
  final Map<String, dynamic> vars = {};

  String? _timestamp;

  /// Stable for this run so every step shares the same `$timestamp`.
  String get timestamp =>
      _timestamp ??= DateTime.now().millisecondsSinceEpoch.toString();

  void addResult(StepResult result) {
    steps.add(result);
    for (final entry in result.extracted.entries) {
      if (entry.value != null) {
        vars[entry.key] = entry.value;
      }
    }
  }

  static Map<String, dynamic> extractFields(
    Map<String, dynamic> rawResult,
    Map<String, String> extractMap,
  ) {
    final extracted = <String, dynamic>{};
    for (final entry in extractMap.entries) {
      extracted[entry.key] = resolvePath(rawResult, entry.value);
    }
    return extracted;
  }

  /// Resolves a dotted/bracket path. Missing keys or out-of-range indexes
  /// return `null` instead of throwing so empty MW lists can block via
  /// `require` instead of failing the step as a hard error.
  ///
  /// The same walk a `$vars.user.name` token takes, so it lives with the
  /// grammar: see [FlowTokenResolver.resolvePath].
  static dynamic resolvePath(dynamic data, String path) =>
      FlowTokenResolver.resolvePath(data, path);
}
