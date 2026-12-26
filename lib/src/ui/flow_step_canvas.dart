import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:fanny/src/ui/fanny_palette.dart';
import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';
import 'package:fanny/src/ui/step_presentation.dart';

class FlowStepCanvas extends StatefulWidget {
  final FlowDefinition flow;
  final FlowRunnerState state;
  final int? selectedStepIndex;
  final ValueChanged<int> onStepSelected;
  final bool compact;

  const FlowStepCanvas({
    super.key,
    required this.flow,
    required this.state,
    required this.selectedStepIndex,
    required this.onStepSelected,
    this.compact = false,
  });

  @override
  State<FlowStepCanvas> createState() => _FlowStepCanvasState();
}

class _FlowStepCanvasState extends State<FlowStepCanvas> {
  final TransformationController _transform = TransformationController();
  final GlobalKey _viewportKey = GlobalKey();
  final GlobalKey _contentKey = GlobalKey();
  late List<GlobalKey> _nodeKeys;
  int? _trackedFocus;
  Size? _contentSize;
  List<Rect> _nodeRects = const [];

  @override
  void initState() {
    super.initState();
    _nodeKeys = _keysFor(widget.flow);
    _trackedFocus = _attentionIndex(widget.state);
    _scheduleLayoutCapture(focus: _trackedFocus, fitAll: _trackedFocus == null);
  }

  @override
  void didUpdateWidget(covariant FlowStepCanvas oldWidget) {
    super.didUpdateWidget(oldWidget);
    final flowChanged =
        oldWidget.flow.id != widget.flow.id ||
        oldWidget.flow.steps.length != widget.flow.steps.length;
    if (flowChanged) {
      _nodeKeys = _keysFor(widget.flow);
      _trackedFocus = null;
      _contentSize = null;
      _nodeRects = const [];
      _transform.value = Matrix4.identity();
    }

    final next = _attentionIndex(widget.state);
    final focus = next != null && next != _trackedFocus ? next : null;
    if (focus != null) _trackedFocus = focus;
    _scheduleLayoutCapture(focus: focus, fitAll: flowChanged && focus == null);
  }

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  List<GlobalKey> _keysFor(FlowDefinition flow) =>
      List<GlobalKey>.generate(flow.steps.length, (_) => GlobalKey());

  void _scheduleLayoutCapture({int? focus, bool fitAll = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _captureLayout();
      if (focus != null && _trackedFocus == focus) {
        _reveal(focus);
        return;
      }
      if (!fitAll) return;
      _fitAll();
      // Step nodes may finish layout one frame later; re-fit once.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _captureLayout();
        _fitAll();
      });
    });
  }

  int? _attentionIndex(FlowRunnerState state) {
    return switch (state) {
      FlowRunnerStateRunning(:final currentStepIndex) => currentStepIndex,
      FlowRunnerStateError(:final failedStepIndex) => failedStepIndex,
      FlowRunnerStateStepCompleted(
        :final completedStepIndex,
        :final completedSteps,
      ) =>
        _needsAttention(completedSteps, completedStepIndex)
            ? completedStepIndex
            : null,
      FlowRunnerStateFlowCompleted(:final completedSteps) => _lastAttention(
        completedSteps,
      ),
      FlowRunnerStateIdle() => null,
    };
  }

  bool _needsAttention(List<StepResult> steps, int index) {
    if (index < 0 || index >= steps.length) return false;
    final outcome = steps[index].outcome;
    return outcome == StepOutcome.failed || outcome == StepOutcome.blocked;
  }

  int? _lastAttention(List<StepResult> steps) {
    for (var i = steps.length - 1; i >= 0; i--) {
      if (_needsAttention(steps, i)) return i;
    }
    return null;
  }

  void _captureLayout() {
    final content =
        _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (content == null || !content.hasSize || !content.attached) return;

    final rects = <Rect>[];
    for (final key in _nodeKeys) {
      final rect = _rectInContent(content, key);
      if (rect == null) return;
      rects.add(rect);
    }

    final size = content.size;
    if (_sameLayout(size, rects)) return;
    setState(() {
      _contentSize = size;
      _nodeRects = rects;
    });
  }

  bool _sameLayout(Size size, List<Rect> rects) {
    final current = _contentSize;
    if (current == null || rects.length != _nodeRects.length) return false;
    if ((current.width - size.width).abs() > 0.5) return false;
    if ((current.height - size.height).abs() > 0.5) return false;
    for (var i = 0; i < rects.length; i++) {
      if ((rects[i].top - _nodeRects[i].top).abs() > 0.5) return false;
      if ((rects[i].height - _nodeRects[i].height).abs() > 0.5) return false;
      if ((rects[i].left - _nodeRects[i].left).abs() > 0.5) return false;
    }
    return true;
  }

  Rect? _rectInContent(RenderBox content, GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || !box.attached) return null;
    final origin = content.globalToLocal(box.localToGlobal(Offset.zero));
    return origin & box.size;
  }

  void _reveal(int index, {bool force = false, bool allowRetry = true}) {
    final viewport =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final content =
        _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewport == null ||
        content == null ||
        !viewport.hasSize ||
        index < 0 ||
        index >= _nodeKeys.length) {
      return;
    }

    final rect = _rectInContent(content, _nodeKeys[index]);
    if (rect == null) {
      if (!allowRetry) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _reveal(index, force: force, allowRetry: false);
      });
      return;
    }

    final view = viewport.size;
    if (!force && _isComfortablyVisible(rect, view)) return;

    final scale = _transform.value.getMaxScaleOnAxis().clamp(0.12, 1.6);
    final dx = view.width / 2 - rect.center.dx * scale;
    final dy = view.height / 2 - rect.center.dy * scale;
    _transform.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
  }

  bool _isComfortablyVisible(Rect rect, Size view) {
    final topLeft = MatrixUtils.transformPoint(_transform.value, rect.topLeft);
    final bottomRight = MatrixUtils.transformPoint(
      _transform.value,
      rect.bottomRight,
    );
    final mapped = Rect.fromPoints(topLeft, bottomRight);
    if (mapped.height >= view.height * 0.9) {
      return mapped.top >= -8 && mapped.top < view.height * 0.35;
    }
    const margin = 12.0;
    return mapped.top >= margin &&
        mapped.bottom <= view.height - margin &&
        mapped.left < view.width &&
        mapped.right > 0;
  }

  void _fitAll() {
    final viewport =
        _viewportKey.currentContext?.findRenderObject() as RenderBox?;
    final content =
        _contentKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewport == null ||
        content == null ||
        !viewport.hasSize ||
        !content.hasSize) {
      return;
    }

    final view = viewport.size;
    final size = content.size;
    if (view.width < 48 ||
        view.height < 48 ||
        size.width <= 0 ||
        size.height <= 0) {
      return;
    }

    const inset = 24.0;
    final scale = math
        .min(
          (view.width - inset) / size.width,
          (view.height - inset) / size.height,
        )
        .clamp(0.12, 1.0);
    final dx = (view.width - size.width * scale) / 2;
    final dy = (view.height - size.height * scale) / 2;
    _transform.value = Matrix4.identity()
      ..translateByDouble(dx, dy, 0, 1)
      ..scaleByDouble(scale, scale, scale, 1);
  }

  @override
  Widget build(BuildContext context) {
    final statuses = [
      for (var i = 0; i < widget.flow.steps.length; i++)
        StepPresentation.resolveStatus(
          stepIndex: i,
          state: widget.state,
          result: StepPresentation.resolveResult(
            stepIndex: i,
            state: widget.state,
          ),
        ),
    ];

    final colors = FannyPalette.of(context);
    return ColoredBox(
      color: colors.line.withValues(alpha: 0.35),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final viewport = Size(constraints.maxWidth, constraints.maxHeight);
          final canvasWidth = math.max(constraints.maxWidth, 384.0);
          final showMap =
              !widget.compact &&
              _contentSize != null &&
              _nodeRects.length == widget.flow.steps.length &&
              widget.flow.steps.isNotEmpty;

          return Stack(
            key: _viewportKey,
            children: [
              Positioned.fill(
                child: InteractiveViewer(
                  transformationController: _transform,
                  constrained: false,
                  boundaryMargin: const EdgeInsets.all(240),
                  minScale: 0.12,
                  maxScale: 1.8,
                  child: SizedBox(
                    key: _contentKey,
                    width: canvasWidth,
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        32,
                        widget.compact ? 64 : 52,
                        32,
                        24,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (
                            var i = 0;
                            i < widget.flow.steps.length;
                            i++
                          ) ...[
                            if (i > 0) const _StepConnector(),
                            _StepNode(
                              key: _nodeKeys[i],
                              step: widget.flow.steps[i],
                              stepIndex: i,
                              state: widget.state,
                              selected: widget.selectedStepIndex == i,
                              onTap: () => widget.onStepSelected(i),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                top: 12,
                left: 12,
                right: 12,
                child: Row(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: _StatusLegend(
                          statuses: statuses,
                          scrollable: widget.compact,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _FitAllButton(onPressed: _fitAll),
                  ],
                ),
              ),
              if (showMap)
                Positioned(
                  right: 12,
                  bottom: 12,
                  child: _FlowMinimap(
                    colors: colors,
                    statuses: statuses,
                    nodeRects: _nodeRects,
                    contentSize: _contentSize!,
                    viewportSize: viewport,
                    transform: _transform,
                    selectedIndex: widget.selectedStepIndex,
                    onJump: (index) => _reveal(index, force: true),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _StatusLegend extends StatelessWidget {
  final List<StepPresentationStatus> statuses;
  final bool scrollable;

  const _StatusLegend({required this.statuses, this.scrollable = false});

  static const _items = [
    (StepPresentationStatus.running, 'Running'),
    (StepPresentationStatus.completed, 'Passed'),
    (StepPresentationStatus.blocked, 'Blocked'),
    (StepPresentationStatus.error, 'Failed'),
    (StepPresentationStatus.skipped, 'Skipped'),
  ];

  int _count(StepPresentationStatus status) =>
      statuses.where((s) => s == status).length;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final content = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < _items.length; i++) ...[
          if (i > 0) const SizedBox(width: 10),
          _LegendItem(
            status: _items[i].$1,
            label: '${_items[i].$2} ${_count(_items[i].$1)}',
            colors: colors,
          ),
        ],
      ],
    );

    return Material(
      color: colors.paper,
      elevation: FannyPalette.useElevation ? 1 : 0,
      borderRadius: BorderRadius.circular(FannyPalette.radius),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: scrollable
            ? SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: content,
              )
            : content,
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  final StepPresentationStatus status;
  final String label;
  final FannyColors colors;

  const _LegendItem({
    required this.status,
    required this.label,
    required this.colors,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: StepPresentation.borderColor(status, colors: colors),
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: FannyStyles.bodySmall.copyWith(
            color: colors.ink,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}

class _FitAllButton extends StatelessWidget {
  final VoidCallback onPressed;

  const _FitAllButton({required this.onPressed});

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Material(
      color: colors.paper,
      elevation: FannyPalette.useElevation ? 1 : 0,
      borderRadius: BorderRadius.circular(FannyPalette.radius),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(FannyPalette.radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.fit_screen, size: 16, color: colors.blue),
              const SizedBox(width: 6),
              Text(
                'Fit all',
                style: FannyStyles.bodySmall.copyWith(
                  color: colors.blue,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FlowMinimap extends StatelessWidget {
  final FannyColors colors;
  final List<StepPresentationStatus> statuses;
  final List<Rect> nodeRects;
  final Size contentSize;
  final Size viewportSize;
  final TransformationController transform;
  final int? selectedIndex;
  final ValueChanged<int> onJump;

  const _FlowMinimap({
    required this.colors,
    required this.statuses,
    required this.nodeRects,
    required this.contentSize,
    required this.viewportSize,
    required this.transform,
    required this.selectedIndex,
    required this.onJump,
  });

  static const double width = 92;
  static const double height = 156;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: 'Jump to step',
      child: Material(
        color: colors.paper.withValues(alpha: 0.94),
        elevation: FannyPalette.useElevation ? 2 : 0,
        borderRadius: BorderRadius.circular(FannyPalette.radius),
        clipBehavior: Clip.antiAlias,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapUp: (details) {
            final index = _indexAt(details.localPosition);
            if (index != null) onJump(index);
          },
          child: SizedBox(
            width: width,
            height: height,
            child: CustomPaint(
              painter: _MinimapPainter(
                colors: colors,
                statuses: statuses,
                nodeRects: nodeRects,
                contentSize: contentSize,
                viewportSize: viewportSize,
                transform: transform,
                selectedIndex: selectedIndex,
              ),
            ),
          ),
        ),
      ),
    );
  }

  int? _indexAt(Offset local) {
    if (nodeRects.isEmpty) return null;
    final layout = _MinimapLayout.of(
      content: contentSize,
      nodeRects: nodeRects,
      canvas: const Size(width, height),
    );
    var best = 0;
    var bestDistance = double.infinity;
    for (var i = 0; i < nodeRects.length; i++) {
      final centerY = layout.map(nodeRects[i]).center.dy;
      final distance = (centerY - local.dy).abs();
      if (distance < bestDistance) {
        best = i;
        bestDistance = distance;
      }
    }
    return best;
  }
}

class _MinimapLayout {
  const _MinimapLayout({
    required this.scale,
    required this.origin,
    required this.contentArea,
  });

  final double scale;
  final Offset origin;
  final Rect contentArea;

  static const double _pad = 8;
  static const double _boundsMargin = 12;

  factory _MinimapLayout.of({
    required Size content,
    required List<Rect> nodeRects,
    required Size canvas,
  }) {
    final bounds = _contentBounds(content: content, nodeRects: nodeRects);
    final innerWidth = math.max(canvas.width - _pad * 2, 1.0);
    final innerHeight = math.max(canvas.height - _pad * 2, 1.0);
    final boundsWidth = math.max(bounds.width, 1.0);
    final boundsHeight = math.max(bounds.height, 1.0);
    final scale = math.min(
      innerWidth / boundsWidth,
      innerHeight / boundsHeight,
    );
    final drawnWidth = boundsWidth * scale;
    final drawnHeight = boundsHeight * scale;
    final offset = Offset(
      _pad + (innerWidth - drawnWidth) / 2,
      _pad + (innerHeight - drawnHeight) / 2,
    );
    return _MinimapLayout(
      scale: scale,
      origin: Offset(
        offset.dx - bounds.left * scale,
        offset.dy - bounds.top * scale,
      ),
      contentArea: Rect.fromLTWH(offset.dx, offset.dy, drawnWidth, drawnHeight),
    );
  }

  static Rect _contentBounds({
    required Size content,
    required List<Rect> nodeRects,
  }) {
    if (nodeRects.isEmpty) {
      return Offset.zero & content;
    }
    var bounds = nodeRects.first;
    for (var i = 1; i < nodeRects.length; i++) {
      bounds = bounds.expandToInclude(nodeRects[i]);
    }
    return bounds.inflate(_boundsMargin).intersect(Offset.zero & content);
  }

  Rect map(Rect rect) => Rect.fromLTRB(
    origin.dx + rect.left * scale,
    origin.dy + rect.top * scale,
    origin.dx + rect.right * scale,
    origin.dy + rect.bottom * scale,
  );
}

class _MinimapPainter extends CustomPainter {
  final FannyColors colors;
  final List<StepPresentationStatus> statuses;
  final List<Rect> nodeRects;
  final Size contentSize;
  final Size viewportSize;
  final TransformationController transform;
  final int? selectedIndex;

  _MinimapPainter({
    required this.colors,
    required this.statuses,
    required this.nodeRects,
    required this.contentSize,
    required this.viewportSize,
    required this.transform,
    required this.selectedIndex,
  }) : super(repaint: transform);

  @override
  void paint(Canvas canvas, Size size) {
    final layout = _MinimapLayout.of(
      content: contentSize,
      nodeRects: nodeRects,
      canvas: size,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(layout.contentArea, const Radius.circular(4)),
      Paint()..color = colors.line.withValues(alpha: 0.55),
    );

    for (var i = 0; i < nodeRects.length && i < statuses.length; i++) {
      final mapped = layout.map(nodeRects[i]);
      final bar = Rect.fromCenter(
        center: mapped.center,
        width: math.max(mapped.width, 4),
        height: math.max(mapped.height, 4),
      );
      final color = StepPresentation.borderColor(statuses[i], colors: colors);
      canvas.drawRRect(
        RRect.fromRectAndRadius(bar, const Radius.circular(2)),
        Paint()..color = color.withValues(alpha: 0.85),
      );
      if (selectedIndex == i) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(bar.inflate(1.5), const Radius.circular(3)),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.4
            ..color = colors.blue,
        );
      }
    }

    final visible = _visibleContentRect();
    if (visible == null) return;
    final mapped = layout.map(visible).intersect(layout.contentArea);
    if (mapped.isEmpty) return;
    canvas.drawRRect(
      RRect.fromRectAndRadius(mapped, const Radius.circular(3)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5
        ..color = colors.ink.withValues(alpha: 0.85),
    );
  }

  Rect? _visibleContentRect() {
    final matrix = transform.value;
    final determinant = matrix.determinant();
    if (determinant == 0) return null;
    final inverted = Matrix4.inverted(matrix);
    final topLeft = MatrixUtils.transformPoint(inverted, Offset.zero);
    final bottomRight = MatrixUtils.transformPoint(
      inverted,
      Offset(viewportSize.width, viewportSize.height),
    );
    return Rect.fromPoints(topLeft, bottomRight);
  }

  @override
  bool shouldRepaint(covariant _MinimapPainter oldDelegate) {
    return oldDelegate.selectedIndex != selectedIndex ||
        oldDelegate.contentSize != contentSize ||
        oldDelegate.viewportSize != viewportSize ||
        oldDelegate.statuses != statuses ||
        oldDelegate.nodeRects != nodeRects;
  }
}

class _StepConnector extends StatelessWidget {
  const _StepConnector();

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return SizedBox(
      height: 12,
      child: Center(
        child: Container(width: 2, height: 12, color: colors.mutedStrong),
      ),
    );
  }
}

class _StepNode extends StatelessWidget {
  final FlowStep step;
  final int stepIndex;
  final FlowRunnerState state;
  final bool selected;
  final VoidCallback onTap;

  const _StepNode({
    super.key,
    required this.step,
    required this.stepIndex,
    required this.state,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final result = StepPresentation.resolveResult(
      stepIndex: stepIndex,
      state: state,
    );
    final status = StepPresentation.resolveStatus(
      stepIndex: stepIndex,
      state: state,
      result: result,
    );
    final colors = FannyPalette.of(context);
    final titleColor = StepPresentation.titleColor(status, colors: colors);
    final borderColor = selected
        ? colors.blue
        : StepPresentation.borderColor(status, colors: colors);
    final background = StepPresentation.backgroundColor(status, colors: colors);
    final reason = result?.errorMessage?.trim();
    final showReason =
        reason != null &&
        reason.isNotEmpty &&
        (status == StepPresentationStatus.blocked ||
            status == StepPresentationStatus.skipped ||
            status == StepPresentationStatus.error);
    final policy = StepPresentation.policyShortLabel(step);
    final actionLabel = StepPresentation.subtitle(
      status: status,
      action: step.action,
    );
    final durationLabel = result?.duration == null
        ? null
        : StepPresentation.formatDuration(result!.duration!);

    return Material(
      color: background,
      elevation: selected && FannyPalette.useElevation ? 1 : 0,
      borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
        child: Container(
          width: 300,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
            border: Border.all(color: borderColor, width: selected ? 2 : 1),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  StepStatusIcon(status: status),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      step.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: FannyStyles.bodySmall.copyWith(
                        color: titleColor,
                        fontWeight: status == StepPresentationStatus.running
                            ? FontWeight.w700
                            : FontWeight.w600,
                      ),
                    ),
                  ),
                  if (durationLabel != null) ...[
                    const SizedBox(width: 6),
                    Text(
                      durationLabel,
                      style: FannyStyles.caption.copyWith(
                        color: colors.muted,
                      ),
                    ),
                  ],
                  const SizedBox(width: 8),
                  Text(
                    '${stepIndex + 1}',
                    style: FannyStyles.caption.copyWith(
                      color: colors.muted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(left: 28, top: 2),
                child: Text(
                  policy == null ? actionLabel : '$actionLabel · $policy',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FannyStyles.caption.copyWith(
                    color: titleColor.withValues(alpha: 0.75),
                  ),
                ),
              ),
              if (showReason)
                Padding(
                  padding: const EdgeInsets.only(left: 28, top: 4),
                  child: Text(
                    reason,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: FannyStyles.caption.copyWith(color: titleColor),
                  ),
                ),
              if (result?.screenshot != null &&
                  result!.screenshot!.isNotEmpty) ...[
                const SizedBox(height: 6),
                Padding(
                  padding: const EdgeInsets.only(left: 28),
                  child: StepFailScreenshotThumb(
                    screenshot: result.screenshot!,
                    targetRect: result.targetRect,
                    title: step.name,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
