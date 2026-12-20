import 'package:fanny/src/engine/fanny_actions.dart';
import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/engine/flow_token_resolver.dart';
import 'package:fanny/src/models/flow_definition.dart';

/// Replaces `ui.runFlow` steps with the child flow's steps.
abstract final class FlowStepExpander {
  static const maxDepth = fannyMaxRunFlowDepth;
  static const runFlowAction = 'ui.runFlow';

  /// Returns [flow] with every `ui.runFlow` inlined.
  ///
  /// Throws [StateError] for unknown ids, cycles, or depth > [maxDepth], and
  /// [InterpolationException] for a `$params` the caller never passed.
  static FlowDefinition expand(FlowDefinition flow) {
    final steps = _expandSteps(flow.steps, depth: 0, stack: {flow.id});
    return flow.copyWith(steps: steps);
  }

  /// Like [expand], but returns the original flow when expansion fails.
  static FlowDefinition tryExpand(FlowDefinition flow) {
    try {
      return expand(flow);
    } catch (_) {
      return flow;
    }
  }

  static List<FlowStep> _expandSteps(
    List<FlowStep> steps, {
    required int depth,
    required Set<String> stack,
  }) {
    final out = <FlowStep>[];
    for (final step in steps) {
      if (step.action != runFlowAction) {
        out.add(step);
        continue;
      }

      if (step.repeat != null) {
        throw StateError(
          'ui.runFlow does not support repeat on step "${step.id}"',
        );
      }

      final flowId = step.params['flowId'] as String?;
      if (flowId == null || flowId.isEmpty) {
        throw StateError('ui.runFlow missing flowId on step "${step.id}"');
      }
      if (depth >= maxDepth) {
        throw StateError('ui.runFlow depth exceeded ($maxDepth) at "$flowId"');
      }
      if (stack.contains(flowId)) {
        throw StateError('ui.runFlow cycle involving "$flowId"');
      }
      final child = FlowCatalog.byId(flowId);
      if (child == null) {
        throw StateError('Unknown flowId "$flowId" for ui.runFlow');
      }

      final callParams = Map<String, dynamic>.from(step.params)
        ..remove('flowId');
      final substituted = child.steps
          .map((s) => _substituteParams(s, callParams, parentStepId: step.id))
          .toList();

      final nested = _expandSteps(
        substituted,
        depth: depth + 1,
        stack: {...stack, flowId},
      );
      for (var i = 0; i < nested.length; i++) {
        final nestedStep = nested[i];
        final group = _mergeGroup(step.name, nestedStep.group);
        var copy = nestedStep.copyWith(
          id: '${step.id}__${nestedStep.id}',
          group: group,
        );
        // Gate the whole inlined subflow from the caller's when.
        if (i == 0 && step.when != null) {
          copy = copy.copyWith(when: step.when!.copyWith(skipGroup: true));
        }
        out.add(copy);
      }
    }
    return out;
  }

  static String _mergeGroup(String parentName, String? childGroup) {
    if (childGroup == null || childGroup.isEmpty) return parentName;
    return '$parentName / $childGroup';
  }

  static FlowStep _substituteParams(
    FlowStep step,
    Map<String, dynamic> callParams, {
    required String parentStepId,
  }) {
    final scope = FlowTokenScope.params(
      callParams,
      where: 'ui.runFlow "$parentStepId"',
    );
    FlowStepRequire resolveRule(FlowStepRequire rule) => rule.copyWith(
      path: FlowTokenResolver.resolveText(rule.path, scope),
      equals: FlowTokenResolver.resolve(rule.equals, scope),
      notEquals: FlowTokenResolver.resolve(rule.notEquals, scope),
      contains: rule.contains == null
          ? null
          : FlowTokenResolver.resolveText(rule.contains!, scope),
      oneOf: rule.oneOf == null
          ? null
          : FlowTokenResolver.resolve(rule.oneOf, scope) as List<Object?>,
      matches: rule.matches == null
          ? null
          : FlowTokenResolver.resolveText(rule.matches!, scope),
      message: rule.message == null
          ? null
          : FlowTokenResolver.resolveText(rule.message!, scope),
    );

    return step.copyWith(
      params: _resolveMap(step.params, scope),
      require: step.require.map(resolveRule).toList(),
      expect: step.expect.map(resolveRule).toList(),
      when: step.when?.copyWith(
        visible: step.when!.visible == null
            ? null
            : _resolveMap(step.when!.visible!, scope),
        notVisible: step.when!.notVisible == null
            ? null
            : _resolveMap(step.when!.notVisible!, scope),
      ),
      repeat: step.repeat?.copyWith(
        whileVisible: step.repeat!.whileVisible == null
            ? null
            : _resolveMap(step.repeat!.whileVisible!, scope),
      ),
    );
  }

  static Map<String, dynamic> _resolveMap(
    Map<String, dynamic> map,
    FlowTokenScope scope,
  ) => map.map(
    (key, value) => MapEntry(key, FlowTokenResolver.resolve(value, scope)),
  );
}
