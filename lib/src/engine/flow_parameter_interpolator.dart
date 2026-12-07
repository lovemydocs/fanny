import 'package:fanny/src/engine/flow_execution_context.dart';

class FlowParameterInterpolator {
  FlowParameterInterpolator._();

  static final _stepsPattern = RegExp(r'^\$steps\[(\d+)\]\.(.+)$');
  static final _varsPattern = RegExp(r'^\$vars\.(.+)$');

  static Map<String, dynamic> interpolate(
    Map<String, dynamic> params,
    FlowExecutionContext context,
  ) {
    return params.map((key, value) => MapEntry(key, _resolve(value, context)));
  }

  static dynamic _resolve(dynamic value, FlowExecutionContext context) {
    if (value is Map) {
      return value.map((key, child) => MapEntry(key, _resolve(child, context)));
    }
    if (value is List) {
      return value.map((child) => _resolve(child, context)).toList();
    }
    if (value is! String) return value;
    if (value == r'$today') return _todayString();
    if (value.contains(r'$timestamp')) {
      value = value.replaceAll(r'$timestamp', context.timestamp);
    }

    final varsMatch = _varsPattern.firstMatch(value);
    if (varsMatch != null) {
      final fieldPath = varsMatch.group(1)!;
      final resolved = context.vars[fieldPath];
      if (resolved == null) {
        throw InterpolationException(
          'Field "$fieldPath" not found in flow vars '
          '(available: ${context.vars.keys.join(', ')})',
        );
      }
      return resolved;
    }

    final match = _stepsPattern.firstMatch(value);
    if (match != null) {
      final stepIndex = int.parse(match.group(1)!);
      final fieldPath = match.group(2)!;

      if (stepIndex >= context.steps.length) {
        throw InterpolationException(
          'Step index $stepIndex out of range '
          '(${context.steps.length} steps completed so far)',
        );
      }
      final extracted = context.steps[stepIndex].extracted;
      if (!extracted.containsKey(fieldPath)) {
        throw InterpolationException(
          'Field "$fieldPath" not found in extracted results of step $stepIndex',
        );
      }
      return extracted[fieldPath];
    }

    return value;
  }

  static String _todayString() {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }
}

class InterpolationException implements Exception {
  final String message;
  const InterpolationException(this.message);

  @override
  String toString() => 'InterpolationException: $message';
}
