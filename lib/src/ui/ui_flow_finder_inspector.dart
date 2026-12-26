import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fanny/src/engine/finder_inspector.dart';
import 'package:fanny/src/engine/ui_flow_config.dart';
import 'package:fanny/src/ui/fanny_palette.dart';

/// Full-screen inspect chrome: tap capture, highlight, candidate panel.
class UiFlowFinderInspectorOverlay extends StatelessWidget {
  const UiFlowFinderInspectorOverlay({
    super.key,
    required this.inspection,
    required this.onInspectAt,
    required this.onSelectCandidate,
    required this.onExit,
    required this.stage,
    required this.padding,
    this.panelBottomInset = 8,
  });

  static const panelKey = ValueKey<String>('uiFlowFinderInspectorPanel');
  static const exitKey = ValueKey<String>('uiFlowFinderInspectorExit');
  static const highlightKey = ValueKey<String>(
    'uiFlowFinderInspectorHighlight',
  );

  final FinderInspection? inspection;
  final ValueChanged<Offset> onInspectAt;
  final ValueChanged<int> onSelectCandidate;
  final VoidCallback onExit;
  final Size stage;
  final EdgeInsets padding;

  /// Clears the live HUD chip so the candidate panel sits above it.
  final double panelBottomInset;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final narrow = stage.width < 480;
    final panelWidth = narrow
        ? (stage.width - padding.horizontal - 16).clamp(280.0, stage.width)
        : 360.0;

    return MetaData(
      metaData: UiFlowConfig.hudHitTestToken,
      behavior: HitTestBehavior.deferToChild,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) => onInspectAt(details.globalPosition),
              child: ColoredBox(
                color: colors.ink.withValues(alpha: 0.08),
              ),
            ),
          ),
          if (inspection != null)
            Positioned.fill(
              child: _InspectHighlight(
                key: highlightKey,
                rect: inspection!.rect,
                color: colors.highlight,
              ),
            ),
          Positioned(
            left: padding.left + 8,
            right: padding.right + 8,
            bottom: padding.bottom + panelBottomInset,
            child: Align(
              alignment: Alignment.bottomCenter,
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: panelWidth),
                child: _InspectorPanel(
                  key: panelKey,
                  inspection: inspection,
                  onSelect: onSelectCandidate,
                  onExit: onExit,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InspectHighlight extends StatelessWidget {
  const _InspectHighlight({
    super.key,
    required this.rect,
    required this.color,
  });

  final Rect rect;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final box = context.findRenderObject();
    Offset topLeft = rect.topLeft;
    Offset bottomRight = rect.bottomRight;
    if (box is RenderBox && box.hasSize) {
      topLeft = box.globalToLocal(rect.topLeft);
      bottomRight = box.globalToLocal(rect.bottomRight);
    }
    final local = Rect.fromPoints(topLeft, bottomRight);
    return IgnorePointer(
      child: Stack(
        children: [
          Positioned(
            left: local.left - 3,
            top: local.top - 3,
            width: local.width + 6,
            height: local.height + 6,
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(
                  FannyPalette.radiusCompact,
                ),
                border: Border.all(color: color, width: 2.5),
                color: color.withValues(alpha: 0.12),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InspectorPanel extends StatelessWidget {
  const _InspectorPanel({
    super.key,
    required this.inspection,
    required this.onSelect,
    required this.onExit,
  });

  final FinderInspection? inspection;
  final ValueChanged<int> onSelect;
  final VoidCallback onExit;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final candidates = inspection?.candidates ?? const <FinderCandidate>[];
    final selected = inspection?.selected;

    return Material(
      color: colors.overlaySurface.withValues(alpha: 0.96),
      elevation: 8,
      borderRadius: BorderRadius.circular(FannyPalette.radius),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 320),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
              child: Row(
                children: [
                  Icon(
                    Icons.filter_center_focus,
                    size: 16,
                    color: colors.overlayForeground,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      inspection == null
                          ? 'Tap a widget to inspect'
                          : candidates.isEmpty
                          ? 'No finder for this widget'
                          : 'Finder candidates',
                      style: FannyStyles.captionStrong.copyWith(
                        color: colors.overlayForeground,
                      ),
                    ),
                  ),
                  IconButton(
                    key: UiFlowFinderInspectorOverlay.exitKey,
                    tooltip: 'Exit Inspect',
                    padding: EdgeInsets.zero,
                    visualDensity: VisualDensity.compact,
                    constraints: const BoxConstraints.tightFor(
                      width: 32,
                      height: 32,
                    ),
                    onPressed: onExit,
                    icon: Icon(
                      Icons.close,
                      size: 16,
                      color: colors.overlayForeground,
                    ),
                  ),
                ],
              ),
            ),
            if (candidates.isNotEmpty) ...[
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: const EdgeInsets.fromLTRB(8, 0, 8, 4),
                  itemCount: candidates.length,
                  itemBuilder: (context, index) {
                    final candidate = candidates[index];
                    final isSelected =
                        index == (inspection?.selectedIndex ?? 0);
                    return _CandidateTile(
                      candidate: candidate,
                      selected: isSelected,
                      onTap: () => onSelect(index),
                    );
                  },
                ),
              ),
              if (selected != null)
                _CopyActions(candidate: selected),
            ] else
              Padding(
                padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
                child: Text(
                  'Tap any control in the app. Fanny lists key, text, '
                  'label, type, and l10n finders with live uniqueness.',
                  style: FannyStyles.caption.copyWith(
                    color: colors.overlayForeground.withValues(alpha: 0.78),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _CandidateTile extends StatelessWidget {
  const _CandidateTile({
    required this.candidate,
    required this.selected,
    required this.onTap,
  });

  final FinderCandidate candidate;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final fg = colors.overlayForeground;
    final unique = candidate.isUnique;
    return Material(
      color: selected
          ? colors.highlight.withValues(alpha: 0.22)
          : Colors.transparent,
      borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 6,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: fg.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  candidate.kindLabel,
                  style: FannyStyles.caption.copyWith(
                    color: fg,
                    fontWeight: FontWeight.w600,
                    fontSize: 10,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  candidate.valueLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: FannyStyles.caption.copyWith(color: fg),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                candidate.uniquenessLabel,
                style: FannyStyles.caption.copyWith(
                  color: unique ? colors.green : colors.warm,
                  fontWeight: FontWeight.w600,
                  fontSize: 10,
                ),
              ),
              if (candidate.params['index'] is int) ...[
                const SizedBox(width: 4),
                Text(
                  '#${candidate.params['index']}',
                  style: FannyStyles.caption.copyWith(
                    color: fg.withValues(alpha: 0.65),
                    fontSize: 10,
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

class _CopyActions extends StatefulWidget {
  const _CopyActions({required this.candidate});

  final FinderCandidate candidate;

  @override
  State<_CopyActions> createState() => _CopyActionsState();
}

class _CopyActionsState extends State<_CopyActions> {
  String? _copiedAction;
  Timer? _copiedTimer;

  Future<void> _copy(String action) async {
    final json = FinderInspector.stepJson(
      action: action,
      params: widget.candidate.stepParams,
    );
    await Clipboard.setData(ClipboardData(text: json));
    if (!mounted) return;
    _copiedTimer?.cancel();
    setState(() => _copiedAction = action);
    _copiedTimer = Timer(const Duration(milliseconds: 1200), () {
      if (!mounted) return;
      setState(() => _copiedAction = null);
    });
  }

  @override
  void dispose() {
    _copiedTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final fg = colors.overlayForeground;
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 0, 8, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(height: 1, color: fg.withValues(alpha: 0.16)),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final action in const [
                'ui.tap',
                'ui.waitFor',
                'ui.readText',
              ])
                _CopyChip(
                  label: _copiedAction == action
                      ? 'Copied'
                      : action.replaceFirst('ui.', ''),
                  emphasized: _copiedAction == action,
                  onPressed: () => _copy(action),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

class _CopyChip extends StatelessWidget {
  const _CopyChip({
    required this.label,
    required this.onPressed,
    this.emphasized = false,
  });

  final String label;
  final VoidCallback onPressed;
  final bool emphasized;

  @override
  Widget build(BuildContext context) {
    final colors = FannyPalette.of(context);
    final fg = colors.overlayForeground;
    return Material(
      color: emphasized
          ? colors.green.withValues(alpha: 0.28)
          : fg.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                emphasized ? Icons.check : Icons.copy,
                size: 12,
                color: fg,
              ),
              const SizedBox(width: 6),
              Text(
                label,
                style: FannyStyles.caption.copyWith(
                  color: fg,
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
