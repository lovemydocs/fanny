import 'package:fanny/src/engine/flow_execution_context.dart';
import 'package:fanny/src/engine/flow_token_resolver.dart';

/// Resolves the `$token`s a step reads while the flow runs.
///
/// The grammar and the resolution rules live in [FlowTokenResolver], which
/// the expander and the precondition evaluator share: one `$` syntax, one
/// set of rules, wherever it is written.
class FlowParameterInterpolator {
  FlowParameterInterpolator._();

  /// Resolves every value in [params] against [context].
  ///
  /// [where] names the step in an error, `step "open_job"`.
  static Map<String, dynamic> interpolate(
    Map<String, dynamic> params,
    FlowExecutionContext context, {
    String? where,
  }) {
    final scope = scopeFor(context, where: where);
    return params.map(
      (key, value) => MapEntry(key, FlowTokenResolver.resolve(value, scope)),
    );
  }

  /// The run's scope: `$vars`, `$steps[N]`, `$today` and `$timestamp`.
  static FlowTokenScope scopeFor(
    FlowExecutionContext context, {
    String? where,
  }) => FlowTokenScope.run(
    vars: context.vars,
    steps: [for (final step in context.steps) step.extracted],
    timestamp: context.timestamp,
    where: where,
  );
}
