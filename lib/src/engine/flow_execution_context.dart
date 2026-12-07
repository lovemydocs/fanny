import 'package:fanny/src/models/step_result.dart';

class FlowExecutionContext {
  static final _arraySegmentPattern = RegExp(r'^(\w+)\[(\d+)\]$');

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
  static dynamic resolvePath(dynamic data, String path) {
    final segments = path.split('.');
    dynamic current = data;
    for (final segment in segments) {
      if (current == null) return null;

      final arrayMatch = _arraySegmentPattern.firstMatch(segment);
      if (arrayMatch != null) {
        final key = arrayMatch.group(1)!;
        final index = int.parse(arrayMatch.group(2)!);
        if (current is! Map) return null;
        final list = current[key];
        if (list is! List || index < 0 || index >= list.length) {
          return null;
        }
        current = list[index];
      } else {
        if (current is! Map) return null;
        current = current[segment];
      }
    }
    return current;
  }
}
