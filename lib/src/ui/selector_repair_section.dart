import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:fanny/src/engine/selector_repair_apply.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/ui/flow_run_report.dart';
import 'package:fanny/src/ui/step_presentation.dart';

/// Failure-inspector card for a deterministic [SelectorRepair] suggestion.
class SelectorRepairSection extends StatelessWidget {
  const SelectorRepairSection({
    super.key,
    required this.flow,
    required this.step,
    required this.stepIndex,
    required this.result,
    this.onApply,
    this.onApplyAndRerun,
  });

  final FlowDefinition flow;
  final FlowStep step;
  final int stepIndex;
  final StepResult result;

  /// Apply the repair to the session flow only.
  final Future<void> Function()? onApply;

  /// Apply the repair and rerun from [stepIndex].
  final Future<void> Function()? onApplyAndRerun;

  @override
  Widget build(BuildContext context) {
    final repair = result.selectorRepair;
    if (repair == null) return const SizedBox.shrink();

    final colors = FannyPalette.of(context);
    final payload = FlowRunReport.repairPayload(flow, step, result);
    final patch = payload?['patch'];
    final canAct = onApply != null || onApplyAndRerun != null;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.inset,
          borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
          border: Border.all(color: colors.line),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Suggested repair',
                style: FannyStyles.title.copyWith(color: colors.ink),
              ),
              const SizedBox(height: 6),
              Text(
                SelectorRepairApply.summary(repair),
                style: FannyStyles.proseSmall.copyWith(
                  color: colors.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                SelectorRepairApply.detail(repair),
                style: FannyStyles.caption.copyWith(color: colors.muted),
              ),
              if (canAct) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    if (onApplyAndRerun != null)
                      FannyAction(
                        text: 'Apply & rerun',
                        icon: Icons.replay,
                        onPressed: () => onApplyAndRerun!(),
                      ),
                    if (onApply != null)
                      FannyAction(
                        text: 'Apply only',
                        icon: Icons.build_circle_outlined,
                        filled: onApplyAndRerun == null,
                        onPressed: () => onApply!(),
                      ),
                    if (patch is List)
                      FlowCopyLink(
                        text: 'Copy patch',
                        iconData: Icons.copy_outlined,
                        onTap: () => _copyPatch(context, payload!),
                      ),
                  ],
                ),
              ] else if (patch is List) ...[
                const SizedBox(height: 8),
                FlowCopyLink(
                  text: 'Copy patch',
                  iconData: Icons.copy_outlined,
                  onTap: () => _copyPatch(context, payload!),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _copyPatch(
    BuildContext context,
    Map<String, Object?> payload,
  ) async {
    final text = const JsonEncoder.withIndent('  ').convert(payload);
    await Clipboard.setData(ClipboardData(text: text));
    if (!context.mounted) return;
    showFannyNotice(context, title: 'Repair patch copied');
  }
}
