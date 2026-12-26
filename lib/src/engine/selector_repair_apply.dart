import 'package:flutter/foundation.dart';

import 'package:fanny/src/engine/flow_source_location.dart';
import 'package:fanny/src/engine/json_patch.dart';
import 'package:fanny/src/engine/selector_repair.dart';
import 'package:fanny/src/models/flow_definition.dart';

/// Result of applying a [SelectorRepair] to an in-memory flow copy.
sealed class SelectorRepairApplyResult {
  const SelectorRepairApplyResult();
}

/// The repair applied cleanly. [flow] is a new instance; the input is untouched.
final class SelectorRepairApplyOk extends SelectorRepairApplyResult {
  const SelectorRepairApplyOk(this.flow, {this.alreadyApplied = false});

  final FlowDefinition flow;

  /// True when the step already held [SelectorRepair.replacement].
  final bool alreadyApplied;
}

/// The repair could not be applied. [message] is safe to show in the HUD.
final class SelectorRepairApplyError extends SelectorRepairApplyResult {
  const SelectorRepairApplyError(this.message);

  final String message;
}

/// Applies a deterministic [SelectorRepair] to an in-memory flow copy.
///
/// Never writes asset JSON. Prefer an RFC 6902 [patch] when the report
/// included one; otherwise replace the finder field on the failed step when
/// it still matches [SelectorRepair.previousValue].
abstract final class SelectorRepairApply {
  /// Plain, scannable line for the failure inspector.
  static String summary(SelectorRepair repair) =>
      'Use ${repair.replacement} instead of ${repair.previousValue}';

  /// Finder-qualified summary, e.g. `key: doneBtn → doneButton`.
  static String detail(SelectorRepair repair) =>
      '${repair.finder}: ${repair.previousValue} → ${repair.replacement}';

  /// Applies [repair] to [flow] at [stepIndex].
  ///
  /// The original [flow] is never mutated. When [patch] is provided it is
  /// validated with `test` ops before the `replace` runs.
  static SelectorRepairApplyResult applyToFlow({
    required FlowDefinition flow,
    required int stepIndex,
    required SelectorRepair repair,
    List<dynamic>? patch,
  }) {
    if (stepIndex < 0 || stepIndex >= flow.steps.length) {
      return const SelectorRepairApplyError(
        'Repair step is out of range for this flow',
      );
    }
    final step = flow.steps[stepIndex];
    final finder = repair.finder;
    if (finder != 'key' && finder != 'text' && finder != 'label') {
      return SelectorRepairApplyError(
        'Unsupported finder for repair: $finder',
      );
    }

    final current = step.params[finder];
    if (current == repair.replacement) {
      return SelectorRepairApplyOk(flow, alreadyApplied: true);
    }
    if (current != repair.previousValue) {
      return SelectorRepairApplyError(
        'Finder no longer matches: expected '
        '${repair.previousValue}, found ${current ?? '(missing)'}',
      );
    }

    if (patch != null) {
      return _applyWithPatch(
        flow: flow,
        stepIndex: stepIndex,
        repair: repair,
        patch: patch,
      );
    }

    return SelectorRepairApplyOk(
      _replaceFinder(flow, stepIndex, finder, repair.replacement),
    );
  }

  /// Applies an RFC 6902 patch to a deep copy of [catalog] and returns it.
  ///
  /// Throws [JsonPatchException] when the patch does not apply cleanly.
  static Map<String, dynamic> applyPatchToCatalog(
    Map<String, dynamic> catalog,
    List<dynamic> patch,
  ) {
    final copy = JsonPatch.deepCopy(catalog) as Map<String, dynamic>;
    JsonPatch.apply(copy, patch);
    return copy;
  }

  static SelectorRepairApplyResult _applyWithPatch({
    required FlowDefinition flow,
    required int stepIndex,
    required SelectorRepair repair,
    required List<dynamic> patch,
  }) {
    final location = FlowSourceLocation.of(flow.steps[stepIndex]);
    final document = _documentForPatch(flow, location);
    try {
      JsonPatch.apply(document, patch);
    } on JsonPatchException catch (e) {
      return SelectorRepairApplyError(e.message);
    }

    final flowIndex = location == null ? 0 : _flowIndex(location.flowPointer);
    final flows = document['flows'];
    if (flows is! List || flowIndex < 0 || flowIndex >= flows.length) {
      return const SelectorRepairApplyError(
        'Repair patch did not resolve a flow',
      );
    }
    final patchedFlow = flows[flowIndex];
    if (patchedFlow is! Map) {
      return const SelectorRepairApplyError(
        'Repair patch did not resolve a flow object',
      );
    }
    final stepsRaw = patchedFlow['steps'];
    if (stepsRaw is! List || stepsRaw.length != flow.steps.length) {
      return const SelectorRepairApplyError(
        'Repair patch changed the step list unexpectedly',
      );
    }

    final finder = repair.finder;
    final nextSteps = <FlowStep>[];
    for (var i = 0; i < flow.steps.length; i++) {
      final original = flow.steps[i];
      final raw = stepsRaw[i];
      if (raw is! Map) {
        return const SelectorRepairApplyError(
          'Repair patch produced a malformed step',
        );
      }
      final paramsRaw = raw['params'];
      if (paramsRaw is! Map) {
        nextSteps.add(original);
        continue;
      }
      final params = <String, dynamic>{
        for (final entry in paramsRaw.entries)
          entry.key.toString(): entry.value,
      };
      if (i == stepIndex && params[finder] != repair.replacement) {
        return const SelectorRepairApplyError(
          'Repair patch did not replace the finder',
        );
      }
      nextSteps.add(
        mapEquals(params, original.params)
            ? original
            : original.copyWith(params: params),
      );
    }
    return SelectorRepairApplyOk(flow.copyWith(steps: nextSteps));
  }

  static Map<String, dynamic> _documentForPatch(
    FlowDefinition flow,
    FlowSourceLocation? location,
  ) {
    final flowJson = _flowToPatchableJson(flow);
    if (location == null) {
      return {
        'flows': [flowJson],
      };
    }
    final index = _flowIndex(location.flowPointer);
    final flows = List<dynamic>.filled(index + 1, null);
    flows[index] = flowJson;
    return {'flows': flows};
  }

  static int _flowIndex(String flowPointer) {
    final parts = flowPointer.split('/');
    if (parts.length < 3 || parts[1] != 'flows') {
      throw JsonPatchException('Invalid flow pointer: $flowPointer');
    }
    final index = int.tryParse(parts[2]);
    if (index == null || index < 0) {
      throw JsonPatchException('Invalid flow pointer: $flowPointer');
    }
    return index;
  }

  static Map<String, dynamic> _flowToPatchableJson(FlowDefinition flow) {
    return {
      'id': flow.id,
      'name': flow.name,
      'layer': flow.layer,
      'domain': flow.domain,
      'steps': [
        for (final step in flow.steps)
          {
            'id': step.id,
            'name': step.name,
            'action': step.action,
            'params': Map<String, dynamic>.from(step.params),
          },
      ],
    };
  }

  static FlowDefinition _replaceFinder(
    FlowDefinition flow,
    int stepIndex,
    String finder,
    String replacement,
  ) {
    final steps = [
      for (var i = 0; i < flow.steps.length; i++)
        if (i == stepIndex)
          flow.steps[i].copyWith(
            params: {
              ...flow.steps[i].params,
              finder: replacement,
            },
          )
        else
          flow.steps[i],
    ];
    return flow.copyWith(steps: steps);
  }
}
