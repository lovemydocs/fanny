import 'package:fanny/src/engine/fanny_actions.dart';
import 'package:fanny/src/engine/flow_token_resolver.dart';

// Static checks for Fanny flow catalogs.
//
// Flutter-free on purpose: this works on decoded JSON rather than on
// `FlowDefinition` (which imports package:flutter/foundation.dart), so
// `dart run fanny:fanny_lint` can check a catalog without booting the app.
//
// Every rule here mirrors something the runtime already rejects, but
// rejects late: an unknown action surfaces when the catalog loads, an
// unknown flowId and a missing param only when the step runs. Catching
// them here saves an app restart per iteration.

/// How much a [FlowLintIssue] matters.
///
/// [error] is something the runtime rejects or silently gets wrong.
/// [warning] is something that probably is not what you meant.
enum FlowLintSeverity { error, warning }

/// One problem found in a catalog.
final class FlowLintIssue {
  const FlowLintIssue({
    required this.rule,
    required this.severity,
    required this.message,
    required this.path,
    this.flowId,
    this.stepId,
  });

  /// Stable kebab-case id, so a caller can filter a rule it disagrees with.
  final String rule;
  final FlowLintSeverity severity;
  final String message;

  /// Catalog this came from, as given to [FlowCatalogLint.run].
  final String path;
  final String? flowId;
  final String? stepId;

  bool get isError => severity == FlowLintSeverity.error;

  /// The same fields, for a caller that parses rather than reads: the CLI's
  /// `--json`, and the `lint` a service response carries.
  ///
  /// `flowId` and `stepId` are omitted when null rather than sent as null, so
  /// a consumer can test for the key.
  Map<String, Object?> toJson() => {
    'rule': rule,
    'severity': severity.name,
    'message': message,
    'path': path,
    if (flowId != null) 'flowId': flowId,
    if (stepId != null) 'stepId': stepId,
  };

  /// `path › flow.step: message [rule]`, one line, for a CLI or the HUD.
  String format() {
    final where = StringBuffer(path);
    if (flowId != null) {
      where.write(' › $flowId');
      if (stepId != null) where.write('.$stepId');
    }
    return '$where: $message [$rule]';
  }

  @override
  String toString() => format();
}

/// Checks Fanny catalogs without running them.
abstract final class FlowCatalogLint {
  /// Every rule this linter can report, and the severity it reports it at.
  ///
  /// Published so a caller can filter a rule it disagrees with by id without
  /// hard-coding the string, and so `doc/reference.md` can be checked against
  /// it: a rule added here but left undocumented fails
  /// `test/src/docs/lint_rules_sync_test.dart`.
  static const Map<String, FlowLintSeverity> rules = {
    // Shape: the JSON is not a catalog, a flow or a step.
    'catalog-shape': FlowLintSeverity.error,
    'flow-shape': FlowLintSeverity.error,
    'step-shape': FlowLintSeverity.error,
    // Identity.
    'duplicate-flow-id': FlowLintSeverity.error,
    'duplicate-step-id': FlowLintSeverity.error,
    // What a step asks for.
    'unknown-action': FlowLintSeverity.error,
    'missing-param': FlowLintSeverity.error,
    'same-param': FlowLintSeverity.error,
    'missing-finder': FlowLintSeverity.error,
    'bad-enum-param': FlowLintSeverity.error,
    'repeat-on-runflow': FlowLintSeverity.error,
    'missing-direction': FlowLintSeverity.warning,
    'tap-after-enter-text': FlowLintSeverity.warning,
    // What only the whole catalog can answer.
    'unknown-param': FlowLintSeverity.error,
    'unknown-var': FlowLintSeverity.error,
    'require-path-token': FlowLintSeverity.error,
    'invalid-regex': FlowLintSeverity.error,
    'unknown-flow-id': FlowLintSeverity.error,
    'runflow-cycle': FlowLintSeverity.error,
    'runflow-depth': FlowLintSeverity.error,
    'unused-fragment': FlowLintSeverity.warning,
  };

  /// Lints every catalog in [catalogsByPath] (path → decoded JSON).
  ///
  /// All catalogs are passed together so `ui.runFlow` can resolve a
  /// fragment that lives in another file.
  ///
  /// [hostActions] are the `app.*` names the host registers. When empty,
  /// any `app.*` is accepted (the host may register anything at run time);
  /// when given, an `app.*` outside it is reported.
  ///
  /// [hostSpecs] are what those `app.*` actions take, as passed to
  /// `FlowHandlerRegistry.register`. An action with a spec gets its required
  /// params checked the same way a `ui.*` action does; one without is
  /// accepted as it always was.
  ///
  /// [knownFlowIds] are flows that exist but are not in [catalogsByPath] —
  /// what the app has already loaded when checking a single pasted
  /// catalog. A `ui.runFlow` into one of those is accepted and not walked.
  static List<FlowLintIssue> run(
    Map<String, Object?> catalogsByPath, {
    Set<String> hostActions = const {},
    Map<String, FannyActionSpec> hostSpecs = const {},
    Set<String> knownFlowIds = const {},
  }) {
    final issues = <FlowLintIssue>[];
    final flows = <String, _Flow>{};

    catalogsByPath.forEach((path, raw) {
      _readCatalog(path, raw, flows, issues);
    });

    for (final flow in flows.values) {
      _checkDefinition(flow, hostActions, hostSpecs, issues);
    }

    // Reachability pass: $vars ordering, $params, cycles and depth all
    // depend on the expanded step order, so walk from each entry point.
    final called = <String>{};
    for (final flow in flows.values) {
      if (flow.hidden) continue;
      _walk(
        flow,
        flows: flows,
        callParams: const {},
        depth: 0,
        stack: {flow.id},
        definedVars: <String>{},
        called: called,
        knownFlowIds: knownFlowIds,
        issues: issues,
      );
    }

    for (final flow in flows.values) {
      if (flow.hidden &&
          !called.contains(flow.id) &&
          !knownFlowIds.contains(flow.id)) {
        issues.add(
          FlowLintIssue(
            rule: 'unused-fragment',
            severity: FlowLintSeverity.warning,
            message:
                'Hidden flow "${flow.id}" is never called with '
                '$fannyRunFlowAction, and hidden flows are not in the list, '
                'so nothing can run it.',
            path: flow.path,
            flowId: flow.id,
          ),
        );
      }
    }

    return _dedupe(issues);
  }

  // --- structure -----------------------------------------------------

  static void _readCatalog(
    String path,
    Object? raw,
    Map<String, _Flow> flows,
    List<FlowLintIssue> issues,
  ) {
    void err(String rule, String message, {String? flowId}) {
      issues.add(
        FlowLintIssue(
          rule: rule,
          severity: FlowLintSeverity.error,
          message: message,
          path: path,
          flowId: flowId,
        ),
      );
    }

    if (raw is! Map) {
      err('catalog-shape', 'Catalog must be an object with a flows array.');
      return;
    }
    final rawFlows = raw['flows'];
    if (rawFlows is! List) {
      err('catalog-shape', 'Catalog must include a flows array.');
      return;
    }

    for (var i = 0; i < rawFlows.length; i++) {
      final rawFlow = rawFlows[i];
      if (rawFlow is! Map) {
        err('flow-shape', 'Flow at index $i is not an object.');
        continue;
      }
      final id = rawFlow['id'];
      if (id is! String || id.isEmpty) {
        err('flow-shape', 'Flow at index $i has no id.');
        continue;
      }
      if (rawFlow['name'] is! String || (rawFlow['name'] as String).isEmpty) {
        err('flow-shape', 'Flow "$id" has no name.', flowId: id);
      }
      final existing = flows[id];
      if (existing != null) {
        err(
          'duplicate-flow-id',
          'Flow id "$id" is already defined in ${existing.path}. '
              'FlowCatalog.byId resolves one of them, so $fannyRunFlowAction '
              'and Run All may use the wrong flow.',
          flowId: id,
        );
        continue;
      }
      final rawSteps = rawFlow['steps'];
      if (rawSteps is! List) {
        err('flow-shape', 'Flow "$id" has no steps array.', flowId: id);
        continue;
      }

      final steps = <_Step>[];
      final seenStepIds = <String>{};
      for (var s = 0; s < rawSteps.length; s++) {
        final rawStep = rawSteps[s];
        if (rawStep is! Map) {
          err(
            'step-shape',
            'Step at index $s of "$id" is not an object.',
            flowId: id,
          );
          continue;
        }
        final stepId = rawStep['id'];
        if (stepId is! String || stepId.isEmpty) {
          err('step-shape', 'Step at index $s of "$id" has no id.', flowId: id);
          continue;
        }
        if (!seenStepIds.add(stepId)) {
          err(
            'duplicate-step-id',
            'Step id "$stepId" appears twice in "$id".',
            flowId: id,
          );
        }
        steps.add(_Step(rawStep, stepId));
      }

      flows[id] = _Flow(
        id: id,
        path: path,
        hidden: rawFlow['hidden'] == true,
        steps: steps,
      );
    }
  }

  // --- per-definition checks -----------------------------------------

  static void _checkDefinition(
    _Flow flow,
    Set<String> hostActions,
    Map<String, FannyActionSpec> hostSpecs,
    List<FlowLintIssue> issues,
  ) {
    void add(
      String rule,
      FlowLintSeverity severity,
      String message,
      String stepId,
    ) {
      issues.add(
        FlowLintIssue(
          rule: rule,
          severity: severity,
          message: message,
          path: flow.path,
          flowId: flow.id,
          stepId: stepId,
        ),
      );
    }

    for (var i = 0; i < flow.steps.length; i++) {
      final step = flow.steps[i];
      final action = step.action;

      if (step.raw['name'] is! String || (step.raw['name'] as String).isEmpty) {
        add('step-shape', FlowLintSeverity.error, 'Step has no name.', step.id);
      }

      if (action == null || action.isEmpty) {
        add(
          'step-shape',
          FlowLintSeverity.error,
          'Step has no action.',
          step.id,
        );
        continue;
      }

      // Unknown action.
      if (action.startsWith('app.')) {
        if (hostActions.isNotEmpty && !hostActions.contains(action)) {
          add(
            'unknown-action',
            FlowLintSeverity.error,
            'No host handler "$action" is registered. Register it with '
                "FlowHandlerRegistry.instance.register('$action', …).",
            step.id,
          );
        }
      } else if (action != fannyRunFlowAction &&
          !fannyUiActions.contains(action)) {
        add(
          'unknown-action',
          FlowLintSeverity.error,
          'Unknown action "$action". Use a ui.* action or an app.* handler '
              'you registered.',
          step.id,
        );
      }

      // Required params.
      final required =
          fannyRequiredParams[action] ??
          hostSpecs[action]?.requiredParams ??
          const <String>{};
      final emptyOk = fannyEmptyAllowedParams[action] ?? const <String>{};
      for (final name in required) {
        final value = step.params[name];
        final missing =
            value == null ||
            (value is String && value.isEmpty && !emptyOk.contains(name));
        if (missing) {
          add(
            'missing-param',
            FlowLintSeverity.error,
            value == null
                ? '$action requires "$name".'
                : '$action requires a non-empty "$name".',
            step.id,
          );
        }
      }

      // Params that must differ.
      for (final pair
          in fannyDistinctParams[action] ?? const <List<String>>[]) {
        final a = step.params[pair[0]];
        final b = step.params[pair[1]];
        if (a != null && a == b) {
          add(
            'same-param',
            FlowLintSeverity.error,
            '$action needs "${pair[0]}" and "${pair[1]}" to differ, '
                'both are "$a".',
            step.id,
          );
        }
      }

      // Finder.
      if (fannyUiActions.contains(action) &&
          !fannyFinderlessActions.contains(action) &&
          !fannyFinderParams.any((p) => step.params[p] != null)) {
        add(
          'missing-finder',
          FlowLintSeverity.error,
          '$action names no widget. Add key, text or label.',
          step.id,
        );
      }

      // Params with a fixed set of values.
      fannyEnumParams.forEach((name, allowed) {
        final value = step.params[name];
        if (value == null || allowed.contains(value)) return;
        final fallback = fannyEnumParamFallbacks[name];
        add(
          'bad-enum-param',
          FlowLintSeverity.error,
          '$name "$value" is not one of ${allowed.join(', ')}'
              '${fallback == null ? '.' : ', $fallback.'}',
          step.id,
        );
      });

      // ui.swipe without a direction still swipes, just downwards.
      if (action == 'ui.swipe' && step.params['direction'] == null) {
        add(
          'missing-direction',
          FlowLintSeverity.warning,
          'ui.swipe has no direction, so it swipes down.',
          step.id,
        );
      }

      // repeat on ui.runFlow.
      if (action == fannyRunFlowAction && step.raw['repeat'] != null) {
        add(
          'repeat-on-runflow',
          FlowLintSeverity.error,
          '$fannyRunFlowAction does not support repeat.',
          step.id,
        );
      }

      // Tapping the text just typed re-focuses the field instead.
      if (action == 'ui.enterText' && i + 1 < flow.steps.length) {
        final next = flow.steps[i + 1];
        final typed = step.params['text'];
        if (next.action == 'ui.tap' &&
            typed is String &&
            typed.isNotEmpty &&
            next.params['text'] == typed) {
          add(
            'tap-after-enter-text',
            FlowLintSeverity.warning,
            'Tapping "$typed" right after typing it hits the field, not a '
                'button.',
            next.id,
          );
        }
      }
    }
  }

  // --- reachability pass ----------------------------------------------

  static void _walk(
    _Flow flow, {
    required Map<String, _Flow> flows,
    required Map<String, Object?> callParams,
    required int depth,
    required Set<String> stack,
    required Set<String> definedVars,
    required Set<String> called,
    required Set<String> knownFlowIds,
    required List<FlowLintIssue> issues,
  }) {
    void add(
      String rule,
      FlowLintSeverity severity,
      String message,
      String? stepId,
    ) {
      issues.add(
        FlowLintIssue(
          rule: rule,
          severity: severity,
          message: message,
          path: flow.path,
          flowId: flow.id,
          stepId: stepId,
        ),
      );
    }

    for (final step in flow.steps) {
      // $params comes from the caller and is substituted at expansion.
      for (final name in _referencesIn(
        step.substitutable,
        FlowTokenKind.params,
      )) {
        if (!callParams.containsKey(name)) {
          add(
            'unknown-param',
            FlowLintSeverity.error,
            '\$params.$name is not passed by the caller. Add "$name" to the '
                '$fannyRunFlowAction step that runs "${flow.id}".',
            step.id,
          );
        }
      }

      // A require path is one token and nothing else. Anything else
      // resolves to null, so the rule fails on a value it never read — and
      // before Fanny 1.6 it was compared as its own text, which is worse:
      // `{"path": "status", "contains": "s"}` passed because the word
      // "status" contains an "s".
      for (final path in step.requirePaths) {
        if (FlowTokenResolver.isWholeToken(path)) continue;
        add(
          'require-path-token',
          FlowLintSeverity.error,
          '"require" takes one token and nothing else, so "$path" resolves '
              'to nothing and the rule fails on a value it never read. Write '
              '"\$vars.$path" when an earlier step extracts it — "expect" is '
              'the one that takes a plain path into this step\'s result.',
          step.id,
        );
      }

      // A "matches" Dart cannot parse fails the rule at run time with a
      // sentence instead of a verdict, so it is worth catching here.
      for (final rule in step.assertions) {
        final pattern = rule['matches'];
        if (pattern is! String) continue;
        try {
          RegExp(pattern);
        } on FormatException catch (e) {
          add(
            'invalid-regex',
            FlowLintSeverity.error,
            '"matches": "$pattern" is not a regular expression Dart can '
                'read (${e.message}), so the rule can never pass.',
            step.id,
          );
        }
      }

      // $vars must already be extracted by an earlier step.
      for (final name in _referencesIn(step.interpolated, FlowTokenKind.vars)) {
        if (!definedVars.contains(name)) {
          add(
            'unknown-var',
            FlowLintSeverity.error,
            '\$vars.$name is not extracted by any earlier step. Add '
                '"extract": {"$name": "<result path>"} to the step that '
                'produces it.',
            step.id,
          );
        }
      }

      if (step.action == fannyRunFlowAction) {
        final flowId = step.params['flowId'];
        if (flowId is! String || flowId.isEmpty) {
          continue; // already reported as a missing param
        }
        called.add(flowId);
        final child = flows[flowId];
        if (child == null) {
          if (knownFlowIds.contains(flowId)) continue;
          add(
            'unknown-flow-id',
            FlowLintSeverity.error,
            'No flow with id "$flowId" to run.',
            step.id,
          );
          continue;
        }
        if (stack.contains(flowId)) {
          add(
            'runflow-cycle',
            FlowLintSeverity.error,
            'Cycle: "$flowId" is already running in this chain.',
            step.id,
          );
          continue;
        }
        if (depth >= fannyMaxRunFlowDepth) {
          add(
            'runflow-depth',
            FlowLintSeverity.error,
            'Nesting deeper than $fannyMaxRunFlowDepth at "$flowId".',
            step.id,
          );
          continue;
        }
        final childParams = Map<String, Object?>.from(step.params)
          ..remove('flowId');
        _walk(
          child,
          flows: flows,
          callParams: childParams,
          depth: depth + 1,
          stack: {...stack, flowId},
          definedVars: definedVars,
          called: called,
          knownFlowIds: knownFlowIds,
          issues: issues,
        );
        continue;
      }

      definedVars.addAll(step.extractKeys);
    }
  }

  /// Names of [kind] referenced anywhere in [values].
  ///
  /// Reads the runtime's own grammar ([FlowTokenResolver.pattern]), so a
  /// token inside a longer string counts — `"user-$vars.id@example.com"`
  /// reads `id` — and only the first segment of a path is a name: in
  /// `$vars.user.name` the step reads the extract key `user` and walks
  /// `.name` inside it.
  static Set<String> _referencesIn(List<Object?> values, FlowTokenKind kind) {
    final names = <String>{};
    void visit(Object? value) {
      if (value is Map) {
        value.values.forEach(visit);
      } else if (value is List) {
        value.forEach(visit);
      } else if (value is String) {
        for (final token in FlowTokenResolver.tokensIn(value)) {
          if (token.kind == kind) names.add(token.name);
        }
      }
    }

    values.forEach(visit);
    return names;
  }

  static List<FlowLintIssue> _dedupe(List<FlowLintIssue> issues) {
    final seen = <String>{};
    final out = <FlowLintIssue>[];
    for (final issue in issues) {
      final key =
          '${issue.path}|${issue.flowId}|${issue.stepId}'
          '|${issue.rule}|${issue.message}';
      if (seen.add(key)) out.add(issue);
    }
    out.sort((a, b) {
      if (a.isError != b.isError) return a.isError ? -1 : 1;
      return a.format().compareTo(b.format());
    });
    return out;
  }
}

final class _Flow {
  _Flow({
    required this.id,
    required this.path,
    required this.hidden,
    required this.steps,
  });

  final String id;
  final String path;
  final bool hidden;
  final List<_Step> steps;
}

final class _Step {
  _Step(this.raw, this.id);

  final Map<Object?, Object?> raw;
  final String id;

  String? get action =>
      raw['action'] is String ? raw['action'] as String : null;

  Map<Object?, Object?> get params =>
      raw['params'] is Map ? raw['params'] as Map<Object?, Object?> : const {};

  Iterable<String> get extractKeys {
    final extract = raw['extract'];
    if (extract is! Map) return const [];
    return extract.keys.whereType<String>();
  }

  /// Values the interpolator resolves `$vars` in: params, the `when`
  /// finders, and `repeat.whileVisible` (flow_runner_cubit.dart:360, :548,
  /// :630).
  List<Object?> get interpolated {
    final when = raw['when'];
    final repeat = raw['repeat'];
    return [
      params,
      if (when is Map) when['visible'],
      if (when is Map) when['notVisible'],
      if (repeat is Map) repeat['whileVisible'],
    ];
  }

  /// Non-empty `require[].path` values, which the evaluator resolves as
  /// tokens (flow_precondition_evaluator.dart:_resolveFromContext).
  Iterable<String> get requirePaths {
    final rules = raw['require'];
    if (rules is! List) return const [];
    return [
      for (final rule in rules)
        if (rule is Map &&
            rule['path'] is String &&
            (rule['path'] as String).isNotEmpty)
          rule['path'] as String,
    ];
  }

  /// Every `require` and `expect` rule, as written.
  Iterable<Map<Object?, Object?>> get assertions sync* {
    for (final key in const ['require', 'expect']) {
      final rules = raw[key];
      if (rules is! List) continue;
      for (final rule in rules) {
        if (rule is Map<Object?, Object?>) yield rule;
      }
    }
  }

  /// Values the expander substitutes `$params` in — params plus require and
  /// expect (flow_step_expander.dart:_substituteParams).
  List<Object?> get substitutable => [
    ...interpolated,
    raw['require'],
    raw['expect'],
  ];
}
