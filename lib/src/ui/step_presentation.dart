import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';

enum StepPresentationStatus {
  pending,
  running,
  completed,
  flaky,
  blocked,
  skipped,
  error,
}

class StepPresentation {
  StepPresentation._();

  static StepPresentationStatus resolveStatus({
    required int stepIndex,
    required FlowRunnerState state,
    required StepResult? result,
  }) {
    if (result != null) {
      return switch (result.outcome) {
        StepOutcome.success => StepPresentationStatus.completed,
        StepOutcome.flaky => StepPresentationStatus.flaky,
        StepOutcome.failed => StepPresentationStatus.error,
        StepOutcome.blocked => StepPresentationStatus.blocked,
        StepOutcome.skipped => StepPresentationStatus.skipped,
      };
    }

    return switch (state) {
      FlowRunnerStateIdle() => StepPresentationStatus.pending,
      FlowRunnerStateRunning(currentStepIndex: final idx) =>
        stepIndex == idx
            ? StepPresentationStatus.running
            : StepPresentationStatus.pending,
      FlowRunnerStateStepCompleted(completedStepIndex: final idx) =>
        stepIndex <= idx
            ? StepPresentationStatus.completed
            : StepPresentationStatus.pending,
      FlowRunnerStateFlowCompleted() => StepPresentationStatus.pending,
      FlowRunnerStateError(failedStepIndex: final idx) =>
        stepIndex == idx
            ? StepPresentationStatus.error
            : StepPresentationStatus.pending,
    };
  }

  static StepResult? resolveResult({
    required int stepIndex,
    required FlowRunnerState state,
  }) {
    final steps = switch (state) {
      FlowRunnerStateRunning(completedSteps: final s) => s,
      FlowRunnerStateStepCompleted(completedSteps: final s) => s,
      FlowRunnerStateFlowCompleted(completedSteps: final s) => s,
      FlowRunnerStateError(completedSteps: final s) => s,
      FlowRunnerStateIdle() => <StepResult>[],
    };
    if (stepIndex < steps.length) return steps[stepIndex];
    return null;
  }

  static Color titleColor(
    StepPresentationStatus status, {
    FannyColors colors = FannyColors.light,
  }) {
    return switch (status) {
      StepPresentationStatus.error => colors.warm,
      StepPresentationStatus.blocked => colors.warm,
      StepPresentationStatus.skipped => colors.muted,
      StepPresentationStatus.flaky => colors.mutedStrong,
      _ => colors.ink,
    };
  }

  static Color statusColor(
    StepPresentationStatus status, {
    FannyColors colors = FannyColors.light,
  }) {
    return switch (status) {
      StepPresentationStatus.completed => colors.green,
      StepPresentationStatus.error ||
      StepPresentationStatus.blocked => colors.warm,
      StepPresentationStatus.running => colors.ink,
      _ => colors.muted,
    };
  }

  static Color borderColor(
    StepPresentationStatus status, {
    FannyColors colors = FannyColors.light,
  }) {
    return statusColor(status, colors: colors);
  }

  static Color backgroundColor(
    StepPresentationStatus status, {
    FannyColors colors = FannyColors.light,
  }) {
    return colors.paper;
  }

  static String? policyLabel(FlowStep step) {
    final parts = <String>[
      if (step.alwaysRun) 'Runs even if you stop the flow',
      if (step.continueOnFail) 'The flow continues if this step fails',
      if (step.retry > 0) 'Retries up to ${step.retry} time(s) on fail',
    ];
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  static String? policyShortLabel(FlowStep step) {
    final parts = <String>[
      if (step.alwaysRun) 'Always run',
      if (step.continueOnFail) 'Continue on fail',
      if (step.retry > 0) 'Retry ${step.retry}',
    ];
    if (parts.isEmpty) return null;
    return parts.join(' · ');
  }

  static String statusLabel(StepPresentationStatus status) {
    return switch (status) {
      StepPresentationStatus.pending => 'Pending',
      StepPresentationStatus.running => 'Running',
      StepPresentationStatus.completed => 'Passed',
      StepPresentationStatus.flaky => 'Flaky',
      StepPresentationStatus.blocked => 'Blocked',
      StepPresentationStatus.skipped => 'Skipped',
      StepPresentationStatus.error => 'Failed',
    };
  }

  static String subtitle({
    required StepPresentationStatus status,
    required String action,
  }) {
    return switch (status) {
      StepPresentationStatus.blocked => 'Blocked (precondition) · $action',
      StepPresentationStatus.skipped => 'Skipped (not an error) · $action',
      StepPresentationStatus.flaky => 'Flaky (passed on retry) · $action',
      StepPresentationStatus.error => 'Failed · $action',
      _ => action,
    };
  }

  static String formatDuration(Duration duration) {
    if (duration.inMilliseconds < 1000) {
      return '${duration.inMilliseconds} ms';
    }
    final seconds = duration.inMilliseconds / 1000;
    return '${seconds.toStringAsFixed(1)} s';
  }

  /// Plain-language caption for the live Follow overlay.
  ///
  /// Uses the step's human [FlowStep.name] when present, otherwise the
  /// raw action id. [stepIndex] is zero-based.
  static String liveCaption({
    required FlowStep step,
    required int stepIndex,
    required int stepTotal,
  }) {
    final label = step.name.trim().isEmpty ? step.action : step.name.trim();
    final current = stepIndex + 1;
    final total = stepTotal < 1 ? 1 : stepTotal;
    return 'Step $current/$total · $label';
  }
}

class StepStatusIcon extends StatelessWidget {
  final StepPresentationStatus status;
  final double size;

  const StepStatusIcon({super.key, required this.status, this.size = 8});

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final color = StepPresentation.statusColor(status, colors: colors);
    if (status == StepPresentationStatus.running) {
      return SizedBox(
        width: size + 4,
        height: size + 4,
        child: CircularProgressIndicator(
          strokeWidth: 1.5,
          color: colors.ink,
        ),
      );
    }
    if (status == StepPresentationStatus.completed) {
      return Icon(Icons.check, size: size + 4, color: color);
    }
    if (status == StepPresentationStatus.error ||
        status == StepPresentationStatus.blocked) {
      return Icon(Icons.close, size: size + 4, color: color);
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        color: status == StepPresentationStatus.pending
            ? Colors.transparent
            : color,
        shape: BoxShape.circle,
        border: Border.all(color: color, width: 1.25),
      ),
      child: SizedBox.square(dimension: size),
    );
  }
}

class StepParamsSection extends StatelessWidget {
  final Map<String, dynamic> templateParams;
  final Map<String, dynamic>? resolvedParams;
  final bool collapsible;

  const StepParamsSection({
    super.key,
    required this.templateParams,
    required this.resolvedParams,
    this.collapsible = false,
  });

  @override
  Widget build(BuildContext context) {
    if (templateParams.isEmpty) return const SizedBox.shrink();
    final colors = FannyPalette.of(context);
    final displayParams = resolvedParams ?? templateParams;
    final json = const JsonEncoder.withIndent('  ').convert(displayParams);
    if (!collapsible) {
      return StepScrollableCodeBlock(
        title: 'Params',
        content: json,
        textColor: colors.ink,
      );
    }
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: StepCollapsibleSection(
        title: 'Params',
        child: StepScrollableCodeBlock(
          title: '',
          content: json,
          textColor: colors.ink,
          padTitle: false,
        ),
      ),
    );
  }
}

class StepMessageSection extends StatelessWidget {
  final String message;
  final StepOutcome outcome;

  const StepMessageSection({
    super.key,
    required this.message,
    required this.outcome,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final (label, accent) = switch (outcome) {
      StepOutcome.failed => ('Error', colors.warm),
      StepOutcome.blocked => ('Blocked', colors.warm),
      StepOutcome.skipped => ('Skipped reason', colors.muted),
      StepOutcome.flaky => ('Flaky', colors.mutedStrong),
      StepOutcome.success => ('Info', colors.ink),
    };
    final emphasize =
        outcome == StepOutcome.failed || outcome == StepOutcome.blocked;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: emphasize ? colors.dangerSoft : colors.inset,
            border: Border.all(
              color: emphasize ? colors.dangerSoft : colors.line,
            ),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (emphasize)
                  ColoredBox(
                    color: colors.warm,
                    child: const SizedBox(width: 3),
                  ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: FannyStyles.captionStrong.copyWith(
                            color: accent,
                          ),
                        ),
                        const SizedBox(height: 4),
                        SelectableText(
                          message,
                          style: FannyStyles.bodySmall.copyWith(
                            color: colors.ink,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class StepCurlSection extends StatelessWidget {
  final List<String> curlCommands;

  const StepCurlSection({super.key, required this.curlCommands});

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (index, curl) in curlCommands.indexed)
          StepScrollableCodeBlock(
            title: curlCommands.length > 1 ? 'cURL ($index)' : 'cURL',
            content: curl,
            onCopy: () => copyStepClipboard(context, curl, 'cURL copied'),
          ),
      ],
    );
  }
}

class StepResultSection extends StatelessWidget {
  final StepResult result;

  const StepResultSection({super.key, required this.result});

  @override
  Widget build(BuildContext context) {
    final json = const JsonEncoder.withIndent('  ').convert(result.rawResult);
    return StepScrollableCodeBlock(
      title: 'Result',
      content: json,
      onCopy: () => copyStepClipboard(context, json, 'Result copied'),
    );
  }
}

class StepFailContextSection extends StatelessWidget {
  final StepResult result;

  /// When true, screenshots stay open and match/keys/texts collapse.
  final bool collapseDetails;

  const StepFailContextSection({
    super.key,
    required this.result,
    this.collapseDetails = false,
  });

  @override
  Widget build(BuildContext context) {
    final hasShot = result.screenshot != null && result.screenshot!.isNotEmpty;
    final hasBefore =
        result.beforeScreenshot != null && result.beforeScreenshot!.isNotEmpty;
    final keys = result.visibleKeys;
    final texts = result.visibleTexts;
    final candidates = result.matchCandidates;
    if (!hasShot &&
        !hasBefore &&
        keys.isEmpty &&
        texts.isEmpty &&
        candidates.isEmpty) {
      return const SizedBox.shrink();
    }

    final colors = FannyPalette.of(context);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasBefore || hasShot)
            Text(
              'Screenshots',
              style: FannyStyles.title.copyWith(color: colors.ink),
            ),
          if (hasBefore) ...[
            const SizedBox(height: 8),
            Text(
              'Before',
              style: FannyStyles.caption.copyWith(
                color: colors.ink.withValues(alpha: 0.72),
              ),
            ),
            const SizedBox(height: 4),
            StepFailScreenshotThumb(
              screenshot: result.beforeScreenshot!,
              targetRect: result.targetRect,
              title: 'Before action',
              maxWidth: double.infinity,
            ),
          ],
          if (hasShot) ...[
            const SizedBox(height: 8),
            if (hasBefore)
              Text(
                'After',
                style: FannyStyles.caption.copyWith(
                  color: colors.ink.withValues(alpha: 0.72),
                ),
              ),
            if (hasBefore) const SizedBox(height: 4),
            GestureDetector(
              onTap: () => showStepScreenshotViewer(
                context,
                screenshot: result.screenshot!,
                targetRect: result.targetRect,
                title: hasBefore ? 'After action' : 'Step frame',
              ),
              child: StepScreenshotFrame(
                screenshot: result.screenshot!,
                targetRect: result.targetRect,
              ),
            ),
          ],
          if (candidates.isNotEmpty) ...[
            const SizedBox(height: 8),
            if (collapseDetails)
              StepCollapsibleSection(
                title: 'Match candidates (${candidates.length})',
                child: _CandidateList(candidates: candidates),
              )
            else ...[
              Text(
                'Match candidates (${candidates.length})',
                style: FannyStyles.bodySmall.copyWith(
                  color: colors.muted,
                ),
              ),
              const SizedBox(height: 6),
              _CandidateList(candidates: candidates),
            ],
          ],
          if (keys.isNotEmpty) ...[
            const SizedBox(height: 8),
            if (collapseDetails)
              StepCollapsibleSection(
                title: 'Visible keys',
                child: _VisibleKeysWrap(keys: keys),
              )
            else ...[
              Text(
                'Visible keys',
                style: FannyStyles.bodySmall.copyWith(
                  color: colors.muted,
                ),
              ),
              const SizedBox(height: 6),
              _VisibleKeysWrap(keys: keys),
            ],
          ],
          if (texts.isNotEmpty) ...[
            const SizedBox(height: 8),
            if (collapseDetails)
              StepCollapsibleSection(
                title: 'Visible texts',
                child: _VisibleTextsList(texts: texts),
              )
            else ...[
              Text(
                'Visible texts',
                style: FannyStyles.bodySmall.copyWith(
                  color: colors.muted,
                ),
              ),
              const SizedBox(height: 6),
              _VisibleTextsList(texts: texts),
            ],
          ],
        ],
      ),
    );
  }

  static String formatCandidate(Map<String, dynamic> candidate) {
    final bits = <String>[
      if (candidate['key'] != null) 'key=${candidate['key']}',
      if (candidate['text'] != null) 'text=${candidate['text']}',
      if (candidate['type'] != null) 'type=${candidate['type']}',
      if (candidate['left'] != null && candidate['top'] != null)
        '@(${candidate['left']},${candidate['top']})',
      if (candidate['ancestors'] != null) 'via ${candidate['ancestors']}',
    ];
    return bits.isEmpty ? candidate.toString() : bits.join(' ');
  }
}

class _CandidateList extends StatelessWidget {
  const _CandidateList({required this.candidates});

  final List<Map<String, dynamic>> candidates;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final candidate in candidates)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              '· ${StepFailContextSection.formatCandidate(candidate)}',
              style: FannyStyles.bodySmall.copyWith(
                color: colors.ink,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}

class _VisibleKeysWrap extends StatelessWidget {
  const _VisibleKeysWrap({required this.keys});

  final List<String> keys;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final key in keys)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: colors.inset,
              borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
              border: Border.all(color: colors.line),
            ),
            child: Text(
              key,
              style: FannyStyles.mono.copyWith(
                color: colors.ink,
                fontSize: 11,
              ),
            ),
          ),
      ],
    );
  }
}

class _VisibleTextsList extends StatelessWidget {
  const _VisibleTextsList({required this.texts});

  final List<String> texts;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final text in texts)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: Text(
              '· $text',
              style: FannyStyles.bodySmall.copyWith(
                color: colors.ink,
                fontSize: 12,
              ),
            ),
          ),
      ],
    );
  }
}

/// Compact disclosure row used by the failure inspector.
class StepCollapsibleSection extends StatefulWidget {
  const StepCollapsibleSection({
    super.key,
    required this.title,
    required this.child,
    this.initiallyExpanded = false,
  });

  final String title;
  final Widget child;
  final bool initiallyExpanded;

  @override
  State<StepCollapsibleSection> createState() => _StepCollapsibleSectionState();
}

class _StepCollapsibleSectionState extends State<StepCollapsibleSection> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        InkWell(
          onTap: () => setState(() => _expanded = !_expanded),
          borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Row(
              children: [
                Icon(
                  _expanded
                      ? Icons.expand_more
                      : Icons.chevron_right,
                  size: 18,
                  color: colors.mutedStrong,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    widget.title,
                    style: FannyStyles.captionStrong.copyWith(
                      color: colors.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (_expanded) widget.child,
      ],
    );
  }
}

class StepFailScreenshotThumb extends StatelessWidget {
  final Uint8List screenshot;
  final Map<String, double>? targetRect;
  final double maxWidth;
  final String? title;

  const StepFailScreenshotThumb({
    super.key,
    required this.screenshot,
    this.targetRect,
    this.maxWidth = 160,
    this.title,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => showStepScreenshotViewer(
        context,
        screenshot: screenshot,
        targetRect: targetRect,
        title: title ?? 'Step frame',
      ),
      child: SizedBox(
        width: maxWidth,
        child: StepScreenshotFrame(
          screenshot: screenshot,
          targetRect: targetRect,
        ),
      ),
    );
  }
}

class StepScreenshotFrame extends StatelessWidget {
  const StepScreenshotFrame({
    super.key,
    required this.screenshot,
    this.targetRect,
  });

  final Uint8List screenshot;
  final Map<String, double>? targetRect;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
      child: LayoutBuilder(
        builder: (context, constraints) {
          return Stack(
            children: [
              Image.memory(
                screenshot,
                width: constraints.maxWidth.isFinite
                    ? constraints.maxWidth
                    : null,
                fit: BoxFit.contain,
              ),
              if (targetRect != null)
                Positioned.fill(
                  child: CustomPaint(
                    painter: _TargetRectPainter(
                      targetRect!,
                      strokeColor: FannyPalette.of(context).blue,
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TargetRectPainter extends CustomPainter {
  _TargetRectPainter(this.rect, {required this.strokeColor});

  final Map<String, double> rect;
  final Color strokeColor;

  @override
  void paint(Canvas canvas, Size size) {
    final left = rect['left'];
    final top = rect['top'];
    final width = rect['width'];
    final height = rect['height'];
    if (left == null || top == null || width == null || height == null) {
      return;
    }
    final screenW = rect['screenWidth'] ?? size.width;
    final screenH = rect['screenHeight'] ?? size.height;
    if (screenW <= 0 || screenH <= 0) return;
    final sx = size.width / screenW;
    final sy = size.height / screenH;
    final paint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    final r = Rect.fromLTWH(left * sx, top * sy, width * sx, height * sy);
    canvas.drawRRect(
      RRect.fromRectAndRadius(r.inflate(2), const Radius.circular(6)),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _TargetRectPainter oldDelegate) =>
      oldDelegate.rect != rect || oldDelegate.strokeColor != strokeColor;
}

Future<void> showStepScreenshotViewer(
  BuildContext context, {
  required Uint8List screenshot,
  Map<String, double>? targetRect,
  String title = 'Step frame',
}) {
  final colors = FannyPalette.of(context);
  return showDialog<void>(
    context: context,
    barrierColor: colors.ink.withValues(alpha: 0.72),
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: colors.paper,
        insetPadding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720, maxHeight: 640),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: FannyStyles.title.copyWith(
                          color: colors.ink,
                        ),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Flexible(
                  child: InteractiveViewer(
                    minScale: 0.5,
                    maxScale: 4,
                    child: StepScreenshotFrame(
                      screenshot: screenshot,
                      targetRect: targetRect,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

class StepScrollableCodeBlock extends StatelessWidget {
  final String title;
  final String content;
  final Color? textColor;
  final VoidCallback? onCopy;
  final bool padTitle;

  const StepScrollableCodeBlock({
    super.key,
    required this.title,
    required this.content,
    this.textColor,
    this.onCopy,
    this.padTitle = true,
  });

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final showTitle = title.isNotEmpty;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: padTitle ? 16 : 0,
        vertical: padTitle ? 4 : 0,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showTitle || onCopy != null)
            Row(
              children: [
                Expanded(
                  child: showTitle
                      ? Text(
                          title,
                          style: FannyStyles.title.copyWith(
                            color: colors.ink,
                          ),
                        )
                      : const SizedBox.shrink(),
                ),
                if (onCopy != null)
                  FlowCopyLink(
                    text: 'Copy',
                    iconData: Icons.copy,
                    onTap: onCopy!,
                  ),
              ],
            ),
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 220),
            child: Container(
              width: double.infinity,
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: colors.inset,
                borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
                border: Border.all(color: colors.line),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  content,
                  style: FannyStyles.mono.copyWith(
                    fontSize: 11,
                    color: textColor ?? colors.ink,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class FlowCopyLink extends StatelessWidget {
  final String text;
  final IconData iconData;
  final VoidCallback onTap;

  const FlowCopyLink({
    super.key,
    required this.text,
    required this.iconData,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final color = FannyPalette.of(context).blue;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(iconData, size: 14, color: color),
            const SizedBox(width: 4),
            Text(
              text,
              style: FannyStyles.bodySmall.copyWith(
                color: color,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 1.2,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Hands a built report to [UiFlowConfig.exportRunFile] and reports back.
///
/// The hook owns where the file goes, so a throw from it is the host's
/// problem to see, not something to swallow.
Future<void> exportRunFileToHost(
  BuildContext context, {
  required String fileName,
  required String contents,
  String successMessage = 'Cucumber report exported',
  String failureMessage = 'Cucumber export failed',
}) async {
  final export = UiFlowConfig.exportRunFile;
  if (export == null) return;
  var failed = false;
  try {
    await export(fileName, Uint8List.fromList(utf8.encode(contents)));
  } catch (_) {
    failed = true;
  }
  if (!context.mounted) return;
  showFannyNotice(
    context,
    title: failed ? failureMessage : successMessage,
    duration: Duration(seconds: failed ? 3 : 2),
  );
}

Future<void> copyStepClipboard(
  BuildContext context,
  String text,
  String message,
) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  showFannyNotice(
    context,
    title: message,
    duration: const Duration(seconds: 2),
  );
}
