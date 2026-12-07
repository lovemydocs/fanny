import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  static Color titleColor(StepPresentationStatus status) {
    return switch (status) {
      StepPresentationStatus.error => FannyPalette.warm,
      StepPresentationStatus.flaky => FannyPalette.warning,
      StepPresentationStatus.blocked => FannyPalette.ink,
      StepPresentationStatus.skipped => FannyPalette.info,
      _ => FannyPalette.ink,
    };
  }

  static Color borderColor(StepPresentationStatus status) {
    return switch (status) {
      StepPresentationStatus.running => FannyPalette.blue,
      StepPresentationStatus.completed => FannyPalette.green,
      StepPresentationStatus.flaky => FannyPalette.warning,
      StepPresentationStatus.error => FannyPalette.warm,
      StepPresentationStatus.blocked => FannyPalette.ink,
      StepPresentationStatus.skipped => FannyPalette.info,
      StepPresentationStatus.pending => FannyPalette.mutedStrong,
    };
  }

  static Color backgroundColor(StepPresentationStatus status) {
    return switch (status) {
      StepPresentationStatus.running => FannyPalette.blue.withValues(
        alpha: 0.08,
      ),
      StepPresentationStatus.completed => FannyPalette.green.withValues(
        alpha: 0.08,
      ),
      StepPresentationStatus.flaky => FannyPalette.warning.withValues(
        alpha: 0.12,
      ),
      StepPresentationStatus.error => FannyPalette.warmSoft,
      StepPresentationStatus.blocked => FannyPalette.lemon,
      StepPresentationStatus.skipped => FannyPalette.infoSoft,
      StepPresentationStatus.pending => FannyPalette.paper,
    };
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
}

class StepStatusIcon extends StatelessWidget {
  final StepPresentationStatus status;

  const StepStatusIcon({super.key, required this.status});

  @override
  Widget build(BuildContext context) {
    return switch (status) {
      StepPresentationStatus.pending => Icon(
        Icons.circle_outlined,
        color: FannyPalette.muted,
        size: 20,
      ),
      StepPresentationStatus.running => SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: FannyPalette.blue,
        ),
      ),
      StepPresentationStatus.completed => Icon(
        Icons.check_circle,
        color: FannyPalette.green,
        size: 20,
      ),
      StepPresentationStatus.blocked => Icon(
        Icons.block,
        color: FannyPalette.ink,
        size: 20,
      ),
      StepPresentationStatus.skipped => Icon(
        Icons.skip_next,
        color: FannyPalette.info,
        size: 20,
      ),
      StepPresentationStatus.flaky => Icon(
        Icons.warning_amber_rounded,
        color: FannyPalette.warning,
        size: 20,
      ),
      StepPresentationStatus.error => Icon(
        Icons.cancel,
        color: FannyPalette.warm,
        size: 20,
      ),
    };
  }
}

class StepParamsSection extends StatelessWidget {
  final Map<String, dynamic> templateParams;
  final Map<String, dynamic>? resolvedParams;

  const StepParamsSection({
    super.key,
    required this.templateParams,
    required this.resolvedParams,
  });

  @override
  Widget build(BuildContext context) {
    if (templateParams.isEmpty) return const SizedBox.shrink();
    final displayParams = resolvedParams ?? templateParams;
    final json = const JsonEncoder.withIndent('  ').convert(displayParams);
    return StepScrollableCodeBlock(
      title: 'Params',
      content: json,
      textColor: FannyPalette.ink,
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
    final (label, accent, background) = switch (outcome) {
      StepOutcome.failed => ('Error', FannyPalette.warm, FannyPalette.warmSoft),
      StepOutcome.blocked => (
        'Blocked',
        FannyPalette.ink,
        FannyPalette.lemon,
      ),
      StepOutcome.skipped => (
        'Skipped reason',
        FannyPalette.info,
        FannyPalette.infoSoft,
      ),
      StepOutcome.flaky => (
        'Flaky',
        FannyPalette.warning,
        FannyPalette.warning.withValues(alpha: 0.12),
      ),
      StepOutcome.success => (
        'Info',
        FannyPalette.ink,
        FannyPalette.paper,
      ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: accent.withValues(alpha: 0.35)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: FannyStyles.title.copyWith(color: accent),
            ),
            const SizedBox(height: 4),
            SelectableText(
              message,
              style: FannyStyles.bodySmall.copyWith(color: accent),
            ),
          ],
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

  const StepFailContextSection({super.key, required this.result});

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

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'UI context',
            style: FannyStyles.title.copyWith(
              color: FannyPalette.ink,
            ),
          ),
          if (hasBefore) ...[
            const SizedBox(height: 8),
            Text(
              'Before',
              style: FannyStyles.caption.copyWith(
                color: FannyPalette.ink.withValues(alpha: 0.72),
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
                  color: FannyPalette.ink.withValues(alpha: 0.72),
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
            Text(
              'Match candidates (${candidates.length})',
              style: FannyStyles.bodySmall.copyWith(color: FannyPalette.muted),
            ),
            const SizedBox(height: 6),
            for (final candidate in candidates)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '· ${_formatCandidate(candidate)}',
                  style: FannyStyles.bodySmall.copyWith(
                    color: FannyPalette.ink,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
          if (keys.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Visible keys',
              style: FannyStyles.bodySmall.copyWith(color: FannyPalette.muted),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final key in keys)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: FannyPalette.paper,
                      borderRadius: BorderRadius.circular(999),
                      border: Border.all(
                        color: FannyPalette.ink.withValues(
                          alpha: 0.25,
                        ),
                      ),
                    ),
                    child: Text(
                      key,
                      style: FannyStyles.bodySmall.copyWith(
                        color: FannyPalette.ink,
                        fontSize: 11,
                      ),
                    ),
                  ),
              ],
            ),
          ],
          if (texts.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              'Visible texts',
              style: FannyStyles.bodySmall.copyWith(color: FannyPalette.muted),
            ),
            const SizedBox(height: 6),
            for (final text in texts)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text(
                  '· $text',
                  style: FannyStyles.bodySmall.copyWith(
                    color: FannyPalette.ink,
                    fontSize: 12,
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  static String _formatCandidate(Map<String, dynamic> candidate) {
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
      borderRadius: BorderRadius.circular(8),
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
                  child: CustomPaint(painter: _TargetRectPainter(targetRect!)),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TargetRectPainter extends CustomPainter {
  _TargetRectPainter(this.rect);

  final Map<String, double> rect;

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
      ..color = FannyPalette.blue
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
      oldDelegate.rect != rect;
}

Future<void> showStepScreenshotViewer(
  BuildContext context, {
  required Uint8List screenshot,
  Map<String, double>? targetRect,
  String title = 'Step frame',
}) {
  return showDialog<void>(
    context: context,
    barrierColor: FannyPalette.ink.withValues(alpha: 0.72),
    builder: (dialogContext) {
      return Dialog(
        backgroundColor: FannyPalette.paper,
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
                          color: FannyPalette.ink,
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

  const StepScrollableCodeBlock({
    super.key,
    required this.title,
    required this.content,
    this.textColor,
    this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  title,
                  style: FannyStyles.title.copyWith(
                    color: FannyPalette.ink,
                  ),
                ),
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
                color: FannyPalette.line.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(8),
              ),
              child: SingleChildScrollView(
                child: SelectableText(
                  content,
                  style: FannyStyles.bodySmall.copyWith(
                    fontFamily: 'monospace',
                    fontSize: 11,
                    color: textColor ?? FannyPalette.ink,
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
    final color = FannyPalette.blue;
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
