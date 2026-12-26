import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/ui/fanny_palette.dart';

/// Full-screen ignore layer: ghost finger, ripples, trail, and caption.
///
/// Pure Flutter painting — no [debugLayer] — so it works in
/// `flutter build web --release`.
class UiFlowGhostOverlay extends StatefulWidget {
  const UiFlowGhostOverlay({
    super.key,
    required this.cue,
    required this.caption,
    required this.dismissing,
    this.bottomInset = 88,
  });

  /// Active cue; null hides the finger until the next one arrives.
  final ValueNotifier<UiGhostCue?> cue;

  /// Live plain-language caption (`Step 4/12 · …`), or null to hide.
  final ValueNotifier<String?> caption;

  /// When true, fades the layer out so the entry can be removed.
  final ValueNotifier<bool> dismissing;

  /// Extra bottom padding so the caption clears a bottom-docked HUD.
  final double bottomInset;

  @override
  State<UiFlowGhostOverlay> createState() => _UiFlowGhostOverlayState();
}

class _UiFlowGhostOverlayState extends State<UiFlowGhostOverlay>
    with TickerProviderStateMixin {
  static const _glideMs = 220;
  static const _rippleMs = 420;
  static const _pathMs = 360;

  late final AnimationController _glide;
  late final AnimationController _ripple;
  late final AnimationController _path;
  late final AnimationController _hold;

  Offset? _finger;
  Offset? _glideFrom;
  Offset? _glideTo;
  Offset? _pathFrom;
  Offset? _pathTo;
  var _rippleCount = 1;
  var _showTrail = false;
  var _followScheduled = false;

  @override
  void initState() {
    super.initState();
    _glide = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _glideMs),
    );
    _ripple = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _rippleMs),
    );
    _path = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: _pathMs),
    );
    _hold = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    widget.cue.addListener(_onCue);
    widget.dismissing.addListener(_onDismissing);
    _applyCue(widget.cue.value, animate: false);
    _scheduleFollow();
  }

  @override
  void didUpdateWidget(covariant UiFlowGhostOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cue != widget.cue) {
      oldWidget.cue.removeListener(_onCue);
      widget.cue.addListener(_onCue);
      _applyCue(widget.cue.value, animate: false);
    }
    if (oldWidget.dismissing != widget.dismissing) {
      oldWidget.dismissing.removeListener(_onDismissing);
      widget.dismissing.addListener(_onDismissing);
    }
  }

  @override
  void dispose() {
    widget.cue.removeListener(_onCue);
    widget.dismissing.removeListener(_onDismissing);
    _followScheduled = false;
    _glide.dispose();
    _ripple.dispose();
    _path.dispose();
    _hold.dispose();
    super.dispose();
  }

  void _onDismissing() {
    if (!widget.dismissing.value || !mounted) return;
    _hold.stop();
    _ripple.stop();
    _path.stop();
  }

  void _onCue() => _applyCue(widget.cue.value, animate: true);

  void _applyCue(UiGhostCue? cue, {required bool animate}) {
    if (!mounted) return;
    if (cue == null) {
      setState(() {
        _showTrail = false;
        _pathFrom = null;
        _pathTo = null;
      });
      return;
    }

    if (cue.isPath && cue.pathStart != null && cue.pathEnd != null) {
      _playPath(cue.pathStart!, cue.pathEnd!, animate: animate);
      return;
    }

    final rect = cue.targetRect?.call();
    final target = rect?.center;
    if (target != null) {
      _glideToPoint(target, animate: animate);
    }

    switch (cue.kind) {
      case UiGhostKind.approach:
        _ripple.stop();
        _ripple.reset();
        _hold.stop();
        _hold.reset();
        _showTrail = false;
      case UiGhostKind.tap:
      case UiGhostKind.enterText:
        _rippleCount = 1;
        _playRipple();
      case UiGhostKind.doubleTap:
        _rippleCount = 2;
        _playRipple();
      case UiGhostKind.longPress:
        _playHold(cue.hold ?? const Duration(milliseconds: 500));
      case UiGhostKind.drag:
      case UiGhostKind.swipe:
      case UiGhostKind.scroll:
        break;
    }
  }

  void _glideToPoint(Offset target, {required bool animate}) {
    final from = _finger ?? target;
    _glideFrom = from;
    _glideTo = target;
    _finger = target;
    _showTrail = false;
    _pathFrom = null;
    _pathTo = null;
    if (!animate || from == target) {
      _glide.value = 1;
      setState(() {});
      return;
    }
    _glide
      ..duration = const Duration(milliseconds: _glideMs)
      ..forward(from: 0);
    setState(() {});
  }

  void _playPath(Offset start, Offset end, {required bool animate}) {
    _pathFrom = start;
    _pathTo = end;
    _finger = end;
    _glideFrom = start;
    _glideTo = end;
    _showTrail = true;
    _ripple.stop();
    _ripple.reset();
    _hold.stop();
    _hold.reset();
    if (!animate) {
      _path.value = 1;
      setState(() {});
      return;
    }
    _path
      ..duration = const Duration(milliseconds: _pathMs)
      ..forward(from: 0);
    setState(() {});
  }

  void _playRipple() {
    _hold.stop();
    _hold.reset();
    _ripple
      ..duration = Duration(milliseconds: _rippleMs * _rippleCount)
      ..forward(from: 0);
  }

  void _playHold(Duration hold) {
    _ripple.stop();
    _ripple.reset();
    final ms = hold.inMilliseconds.clamp(300, 1600);
    _hold
      ..duration = Duration(milliseconds: ms)
      ..repeat(reverse: true);
  }

  void _scheduleFollow() {
    if (_followScheduled) return;
    _followScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback(_onFollowFrame);
  }

  void _onFollowFrame(Duration _) {
    if (!mounted) {
      _followScheduled = false;
      return;
    }
    final cue = widget.cue.value;
    if (cue != null && !cue.isPath && cue.targetRect != null) {
      final rect = cue.targetRect!();
      final center = rect?.center;
      if (center != null && _glideTo != center && !_glide.isAnimating) {
        _glideToPoint(center, animate: true);
      }
    }
    if (widget.dismissing.value &&
        !_glide.isAnimating &&
        !_ripple.isAnimating &&
        !_path.isAnimating) {
      _followScheduled = false;
      setState(() {});
      return;
    }
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback(_onFollowFrame);
  }

  Offset? _localOf(Offset? global) {
    if (global == null) return null;
    final box = context.findRenderObject();
    if (box is! RenderBox || !box.hasSize) return global;
    return box.globalToLocal(global);
  }

  Offset? _fingerLocal() {
    if (_showTrail && _pathFrom != null && _pathTo != null) {
      final t = Curves.easeInOut.transform(_path.value);
      final global = Offset.lerp(_pathFrom!, _pathTo!, t)!;
      return _localOf(global);
    }
    if (_glideFrom != null && _glideTo != null && _glide.isAnimating) {
      final t = Curves.easeOutCubic.transform(_glide.value);
      final global = Offset.lerp(_glideFrom!, _glideTo!, t)!;
      return _localOf(global);
    }
    return _localOf(_finger ?? _glideTo);
  }

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final finger = _fingerLocal();
    final trailStart = _showTrail ? _localOf(_pathFrom) : null;
    final trailEnd = _showTrail ? _localOf(_pathTo) : null;
    final opacity = widget.dismissing.value ? 0.0 : 1.0;

    return IgnorePointer(
      child: AnimatedOpacity(
        opacity: opacity,
        duration: UiFlowConfig.highlightFadeOut,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (finger != null || trailStart != null)
              CustomPaint(
                painter: _GhostFingerPainter(
                  finger: finger,
                  trailStart: trailStart,
                  trailEnd: trailEnd,
                  trailProgress: _path.value,
                  ripple: _ripple.value,
                  rippleCount: _rippleCount,
                  hold: _hold.isAnimating ? _hold.value : null,
                  color: colors.highlight,
                  ink: colors.paper,
                ),
              ),
            Positioned(
              left: 16,
              right: 16,
              bottom: widget.bottomInset,
              child: SafeArea(
                top: false,
                child: ValueListenableBuilder<String?>(
                  valueListenable: widget.caption,
                  builder: (context, text, _) {
                    if (text == null || text.isEmpty) {
                      return const SizedBox.shrink();
                    }
                    return _StepCaptionPill(text: text);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StepCaptionPill extends StatelessWidget {
  const _StepCaptionPill({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 360),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.overlaySurface.withValues(alpha: 0.88),
            borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
            border: Border.all(
              color: colors.overlayForeground.withValues(alpha: 0.12),
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Text(
              text,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.center,
              style: FannyStyles.captionStrong.copyWith(
                color: colors.overlayForeground,
                height: 1.25,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GhostFingerPainter extends CustomPainter {
  _GhostFingerPainter({
    required this.finger,
    required this.trailStart,
    required this.trailEnd,
    required this.trailProgress,
    required this.ripple,
    required this.rippleCount,
    required this.hold,
    required this.color,
    required this.ink,
  });

  final Offset? finger;
  final Offset? trailStart;
  final Offset? trailEnd;
  final double trailProgress;
  final double ripple;
  final int rippleCount;
  final double? hold;
  final Color color;
  final Color ink;

  @override
  void paint(Canvas canvas, Size size) {
    if (trailStart != null && trailEnd != null && trailProgress > 0) {
      final end = Offset.lerp(trailStart!, trailEnd!, trailProgress)!;
      final paint = Paint()
        ..color = color.withValues(alpha: 0.28)
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(trailStart!, end, paint);
    }

    final tip = finger;
    if (tip == null) return;

    if (hold != null) {
      final pulse = 0.55 + (hold! * 0.45);
      final ring = Paint()
        ..color = color.withValues(alpha: 0.22 + hold! * 0.18)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5;
      canvas.drawCircle(tip, 18 * pulse, ring);
    }

    if (ripple > 0) {
      for (var i = 0; i < rippleCount; i++) {
        final local = ((ripple * rippleCount) - i).clamp(0.0, 1.0);
        if (local <= 0) continue;
        final eased = Curves.easeOut.transform(local);
        final ring = Paint()
          ..color = color.withValues(alpha: (1 - eased) * 0.45)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawCircle(tip, 10 + eased * 28, ring);
      }
    }

    final outer = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2;
    canvas.drawCircle(tip, 14, outer);

    final fill = Paint()..color = color.withValues(alpha: 0.55);
    canvas.drawCircle(tip, 8, fill);

    final core = Paint()..color = ink.withValues(alpha: 0.92);
    canvas.drawCircle(tip, 3.5, core);
  }

  @override
  bool shouldRepaint(covariant _GhostFingerPainter oldDelegate) {
    return oldDelegate.finger != finger ||
        oldDelegate.trailStart != trailStart ||
        oldDelegate.trailEnd != trailEnd ||
        oldDelegate.trailProgress != trailProgress ||
        oldDelegate.ripple != ripple ||
        oldDelegate.rippleCount != rippleCount ||
        oldDelegate.hold != hold ||
        oldDelegate.color != color ||
        oldDelegate.ink != ink;
  }

  @override
  bool? hitTest(Offset position) => false;
}

/// Resolves a caption bottom inset that clears a bottom-docked HUD.
double ghostCaptionBottomInset({
  required Size stage,
  required EdgeInsets padding,
  Offset? hudOrigin,
}) {
  const barClearance = 88.0;
  final safe = padding.bottom + 12;
  if (hudOrigin == null) return math.max(safe, barClearance);
  final hudNearBottom = hudOrigin.dy > stage.height * 0.55;
  if (!hudNearBottom) return safe;
  return math.max(safe, barClearance);
}
