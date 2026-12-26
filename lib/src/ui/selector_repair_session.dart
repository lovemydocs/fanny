import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/engine/flow_session_overrides.dart';
import 'package:fanny/src/engine/flow_step_expander.dart';
import 'package:fanny/src/engine/selector_repair.dart';
import 'package:fanny/src/engine/selector_repair_apply.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/flow_run_report.dart';

/// Outcome of applying a repair into the current session catalog + display flow.
final class SelectorRepairSessionResult {
  const SelectorRepairSessionResult._({
    required this.ok,
    this.displayFlow,
    this.rerunIndex,
    this.alreadyApplied = false,
    this.message,
  });

  factory SelectorRepairSessionResult.success({
    required FlowDefinition displayFlow,
    required int rerunIndex,
    bool alreadyApplied = false,
    String? message,
  }) =>
      SelectorRepairSessionResult._(
        ok: true,
        displayFlow: displayFlow,
        rerunIndex: rerunIndex,
        alreadyApplied: alreadyApplied,
        message: message,
      );

  factory SelectorRepairSessionResult.failure(String message) =>
      SelectorRepairSessionResult._(ok: false, message: message);

  final bool ok;
  final FlowDefinition? displayFlow;
  final int? rerunIndex;
  final bool alreadyApplied;
  final String? message;
}

/// Applies a [SelectorRepair] as a session override and prepares a rerun flow.
///
/// Asset JSON is never written. The patched definition is published through
/// [FlowSessionOverrides] (same badge path as Paste).
abstract final class SelectorRepairSession {
  /// Applies the repair for [stepIndex] on [displayFlow].
  ///
  /// When the report carries an RFC 6902 patch, it is validated against the
  /// catalog source flow. The HUD display flow always gets a finder replace so
  /// **Rerun from here** picks up the new selector immediately.
  static SelectorRepairSessionResult apply({
    required FlowDefinition displayFlow,
    required int stepIndex,
    required StepResult result,
    bool publishOverride = true,
  }) {
    final repair = result.selectorRepair;
    if (repair == null) {
      return SelectorRepairSessionResult.failure('No selector repair on this step');
    }
    if (stepIndex < 0 || stepIndex >= displayFlow.steps.length) {
      return SelectorRepairSessionResult.failure(
        'Repair step is out of range for this flow',
      );
    }

    final failedStep = displayFlow.steps[stepIndex];
    final patch = _patchOps(displayFlow, failedStep, result);
    final catalog = FlowCatalog.byId(displayFlow.id);
    FlowDefinition? published;

    if (catalog != null) {
      final sourceIndex = _sourceStepIndex(catalog, failedStep, repair);
      if (sourceIndex != null) {
        final sourceResult = SelectorRepairApply.applyToFlow(
          flow: catalog,
          stepIndex: sourceIndex,
          repair: repair,
          patch: patch,
        );
        switch (sourceResult) {
          case SelectorRepairApplyOk(:final flow, :final alreadyApplied):
            published = flow;
            if (alreadyApplied && identical(flow, catalog)) {
              // Still refresh the display flow below.
            }
          case SelectorRepairApplyError(:final message):
            // Fall back to a direct display replace when the asset patch
            // cannot be replayed (expanded index / stale catalog).
            if (patch != null) {
              final fallback = SelectorRepairApply.applyToFlow(
                flow: catalog,
                stepIndex: sourceIndex,
                repair: repair,
              );
              if (fallback is SelectorRepairApplyOk) {
                published = fallback.flow;
              } else {
                return SelectorRepairSessionResult.failure(message);
              }
            } else {
              return SelectorRepairSessionResult.failure(message);
            }
        }
      }
    }

    final displayResult = SelectorRepairApply.applyToFlow(
      flow: displayFlow,
      stepIndex: stepIndex,
      repair: repair,
    );
    switch (displayResult) {
      case SelectorRepairApplyError(:final message):
        return SelectorRepairSessionResult.failure(message);
      case SelectorRepairApplyOk(
        :final flow,
        :final alreadyApplied,
      ):
        final toPublish = published ?? flow;
        if (publishOverride && !alreadyApplied) {
          FlowSessionOverrides.put(
            [toPublish],
            label: FlowSessionOverrides.repairedLabel,
          );
        } else if (publishOverride &&
            published != null &&
            !identical(published, catalog)) {
          FlowSessionOverrides.put(
            [published],
            label: FlowSessionOverrides.repairedLabel,
          );
        }

        final rerunFlow = _rerunFlow(
          published: published,
          displayPatched: flow,
          failedStepId: failedStep.id,
        );
        final rerunIndex = _rerunIndex(
          rerunFlow,
          failedStepId: failedStep.id,
          fallback: stepIndex,
        );
        return SelectorRepairSessionResult.success(
          displayFlow: rerunFlow,
          rerunIndex: rerunIndex,
          alreadyApplied: alreadyApplied,
          message: alreadyApplied
              ? 'Repair already applied'
              : 'Repair applied for this session',
        );
    }
  }

  static List<dynamic>? _patchOps(
    FlowDefinition flow,
    FlowStep step,
    StepResult result,
  ) {
    final payload = FlowRunReport.repairPayload(flow, step, result);
    final patch = payload?['patch'];
    return patch is List ? List<dynamic>.from(patch) : null;
  }

  static int? _sourceStepIndex(
    FlowDefinition catalog,
    FlowStep failedStep,
    SelectorRepair repair,
  ) {
    for (var i = 0; i < catalog.steps.length; i++) {
      final step = catalog.steps[i];
      if (step.id != failedStep.id) continue;
      final value = step.params[repair.finder];
      if (value == repair.previousValue || value == repair.replacement) {
        return i;
      }
    }
    // Direct (non-inlined) steps keep object identity through expand.
    for (var i = 0; i < catalog.steps.length; i++) {
      if (identical(catalog.steps[i], failedStep)) return i;
    }
    return null;
  }

  static FlowDefinition _rerunFlow({
    required FlowDefinition? published,
    required FlowDefinition displayPatched,
    required String failedStepId,
  }) {
    if (published == null) return displayPatched;
    try {
      final expanded = FlowStepExpander.expand(published);
      if (expanded.steps.any((step) => step.id == failedStepId) ||
          published.steps.any((step) => step.id == failedStepId)) {
        return expanded;
      }
    } catch (_) {
      // Keep the display patch if expansion fails.
    }
    return displayPatched;
  }

  static int _rerunIndex(
    FlowDefinition flow, {
    required String failedStepId,
    required int fallback,
  }) {
    final index = flow.steps.indexWhere((step) => step.id == failedStepId);
    if (index >= 0) return index;
    if (fallback >= 0 && fallback < flow.steps.length) return fallback;
    return 0;
  }
}
