import 'package:fanny/src/engine/flow_execution_context.dart';
import 'package:fanny/src/engine/flow_parameter_interpolator.dart';
import 'package:fanny/src/engine/flow_token_resolver.dart';
import 'package:fanny/src/models/flow_definition.dart';

class FlowPreconditionFailure {
  final String message;
  final FlowStepRequire rule;

  const FlowPreconditionFailure({required this.message, required this.rule});
}

class FlowPreconditionEvaluator {
  FlowPreconditionEvaluator._();

  /// Evaluates `require` rules against previous step extracted values.
  static FlowPreconditionFailure? evaluate(
    List<FlowStepRequire> rules,
    FlowExecutionContext context,
  ) {
    for (final rule in rules) {
      final failure = _evaluateRule(
        rule,
        () => _resolveFromContext(rule.path, context),
      );
      if (failure != null) return failure;
    }
    return null;
  }

  /// Evaluates `expect` rules against the current step raw result.
  static FlowPreconditionFailure? evaluateOnResult(
    List<FlowStepRequire> rules,
    Map<String, dynamic> rawResult,
  ) {
    for (final rule in rules) {
      final failure = _evaluateRule(
        rule,
        () => FlowExecutionContext.resolvePath(rawResult, rule.path),
      );
      if (failure != null) return failure;
    }
    return null;
  }

  static FlowPreconditionFailure? _evaluateRule(
    FlowStepRequire rule,
    dynamic Function() resolveValue,
  ) {
    final value = resolveValue();

    if (rule.equals != null && value != rule.equals) {
      return FlowPreconditionFailure(
        message:
            rule.message ??
            'Expected ${rule.path} == ${rule.equals}, got $value',
        rule: rule,
      );
    }

    if (rule.notEmpty == true && !_isPresent(value)) {
      return FlowPreconditionFailure(
        message: rule.message ?? '${rule.path} is required but was empty',
        rule: rule,
      );
    }

    if (rule.min != null) {
      final number = _asNum(value);
      if (number == null || number < rule.min!) {
        return FlowPreconditionFailure(
          message:
              rule.message ??
              'Expected ${rule.path} >= ${rule.min}, got $value',
          rule: rule,
        );
      }
    }

    if (rule.notEquals != null && value == rule.notEquals) {
      return FlowPreconditionFailure(
        message:
            rule.message ??
            'Expected ${rule.path} != ${rule.notEquals}, got $value',
        rule: rule,
      );
    }

    if (rule.max != null) {
      final number = _asNum(value);
      if (number == null || number > rule.max!) {
        return FlowPreconditionFailure(
          message:
              rule.message ??
              'Expected ${rule.path} <= ${rule.max}, got $value',
          rule: rule,
        );
      }
    }

    if (rule.oneOf != null && !rule.oneOf!.contains(value)) {
      return FlowPreconditionFailure(
        message:
            rule.message ??
            'Expected ${rule.path} to be one of '
                '${rule.oneOf!.join(', ')}, got $value',
        rule: rule,
      );
    }

    if (rule.matches != null) {
      final pattern = _compile(rule.matches!);
      if (pattern == null) {
        return FlowPreconditionFailure(
          message:
              '"${rule.matches}" is not a regular expression Dart can read, '
              'so ${rule.path} could not be checked',
          rule: rule,
        );
      }
      if (!pattern.hasMatch(value?.toString() ?? '')) {
        return FlowPreconditionFailure(
          message:
              rule.message ??
              'Expected ${rule.path} to match /${rule.matches}/, got $value',
          rule: rule,
        );
      }
    }

    if (rule.contains != null) {
      final needle = rule.contains!;
      final matched = switch (value) {
        final String text => text.contains(needle),
        final Iterable items => items.any(
          (item) => item?.toString().contains(needle) ?? false,
        ),
        _ => (value?.toString() ?? '').contains(needle),
      };
      if (!matched) {
        return FlowPreconditionFailure(
          message:
              rule.message ??
              'Expected ${rule.path} to contain "$needle", '
                  'got $value',
          rule: rule,
        );
      }
    }

    return null;
  }

  /// Resolves a `require` path, which is a token and nothing else.
  ///
  /// A path that is not a token resolves to null, so the rule fails and says
  /// so. It used to resolve to *the path itself*, which is worse than wrong:
  /// `{"path": "status", "contains": "s"}` passed because the word "status"
  /// contains an "s". The `require-path-token` lint rule catches it before a
  /// run; this is what happens to a catalog that was never linted.
  static dynamic _resolveFromContext(
    String path,
    FlowExecutionContext context,
  ) => FlowTokenResolver.resolveToken(
    path,
    FlowParameterInterpolator.scopeFor(context),
  );

  /// Compiled patterns, so a `matches` in a repeating step is read once.
  ///
  /// A pattern Dart cannot parse caches as null and fails the rule with a
  /// sentence instead of throwing out of the step; `fanny_lint` reports it
  /// as `invalid-regex` before anything runs.
  static final Map<String, RegExp?> _compiled = {};

  static RegExp? _compile(String pattern) => _compiled.putIfAbsent(pattern, () {
    try {
      return RegExp(pattern);
    } on FormatException {
      return null;
    }
  });

  static bool _isPresent(dynamic value) {
    if (value == null) return false;
    if (value is String) return value.trim().isNotEmpty;
    if (value is Iterable) return value.isNotEmpty;
    if (value is Map) return value.isNotEmpty;
    return true;
  }

  static num? _asNum(dynamic value) {
    if (value is num) return value;
    if (value is String) return num.tryParse(value);
    return null;
  }
}
