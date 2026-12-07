import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/models/flow_definition.dart';

/// Replaces `ui.runFlow` steps with the child flow's steps.
abstract final class FlowStepExpander {
  static const maxDepth = 5;
  static const runFlowAction = 'ui.runFlow';
  static final _paramsPattern = RegExp(r'^\$params\.(.+)$');

  /// Returns [flow] with every `ui.runFlow` inlined.
  ///
  /// Throws [StateError] for unknown ids, cycles, or depth > [maxDepth].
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
    return step.copyWith(
      params: _resolveMap(step.params, callParams, parentStepId: parentStepId),
      require: step.require
          .map(
            (rule) => rule.copyWith(
              path: _resolveString(
                rule.path,
                callParams,
                parentStepId: parentStepId,
              ),
              equals: _resolveValue(
                rule.equals,
                callParams,
                parentStepId: parentStepId,
              ),
              contains: rule.contains == null
                  ? null
                  : _resolveString(
                      rule.contains!,
                      callParams,
                      parentStepId: parentStepId,
                    ),
              message: rule.message == null
                  ? null
                  : _resolveString(
                      rule.message!,
                      callParams,
                      parentStepId: parentStepId,
                    ),
            ),
          )
          .toList(),
      expect: step.expect
          .map(
            (rule) => rule.copyWith(
              path: _resolveString(
                rule.path,
                callParams,
                parentStepId: parentStepId,
              ),
              equals: _resolveValue(
                rule.equals,
                callParams,
                parentStepId: parentStepId,
              ),
              contains: rule.contains == null
                  ? null
                  : _resolveString(
                      rule.contains!,
                      callParams,
                      parentStepId: parentStepId,
                    ),
              message: rule.message == null
                  ? null
                  : _resolveString(
                      rule.message!,
                      callParams,
                      parentStepId: parentStepId,
                    ),
            ),
          )
          .toList(),
      when: step.when == null
          ? null
          : step.when!.copyWith(
              visible: step.when!.visible == null
                  ? null
                  : _resolveMap(
                      step.when!.visible!,
                      callParams,
                      parentStepId: parentStepId,
                    ),
              notVisible: step.when!.notVisible == null
                  ? null
                  : _resolveMap(
                      step.when!.notVisible!,
                      callParams,
                      parentStepId: parentStepId,
                    ),
            ),
      repeat: step.repeat == null
          ? null
          : step.repeat!.copyWith(
              whileVisible: step.repeat!.whileVisible == null
                  ? null
                  : _resolveMap(
                      step.repeat!.whileVisible!,
                      callParams,
                      parentStepId: parentStepId,
                    ),
            ),
    );
  }

  static Map<String, dynamic> _resolveMap(
    Map<String, dynamic> map,
    Map<String, dynamic> callParams, {
    required String parentStepId,
  }) {
    return map.map(
      (key, value) => MapEntry(
        key,
        _resolveValue(value, callParams, parentStepId: parentStepId),
      ),
    );
  }

  static dynamic _resolveValue(
    dynamic value,
    Map<String, dynamic> callParams, {
    required String parentStepId,
  }) {
    if (value is String) {
      return _resolveString(value, callParams, parentStepId: parentStepId);
    }
    if (value is Map) {
      return _resolveMap(
        Map<String, dynamic>.from(value),
        callParams,
        parentStepId: parentStepId,
      );
    }
    if (value is List) {
      return value
          .map(
            (item) =>
                _resolveValue(item, callParams, parentStepId: parentStepId),
          )
          .toList();
    }
    return value;
  }

  static String _resolveString(
    String value,
    Map<String, dynamic> callParams, {
    required String parentStepId,
  }) {
    final match = _paramsPattern.firstMatch(value);
    if (match == null) return value;
    final key = match.group(1)!;
    if (!callParams.containsKey(key)) {
      throw StateError(
        'ui.runFlow "$parentStepId" missing params.$key '
        '(available: ${callParams.keys.join(', ')})',
      );
    }
    return '${callParams[key]}';
  }
}
