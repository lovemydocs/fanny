import 'package:flutter/material.dart';

import 'app_loader.dart';
import 'app_tokens.dart';

enum AppButtonVariant { primary, secondary, ghost }

/// Design-system button.
///
/// Deliberately *not* a Material button: the example registers it with
/// `UiDriver.registerWidgetType` (one matcher per variant) plus
/// `buttonTapResolver` and `enabledTest`, which is how a host app teaches
/// Fanny about its own components.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    this.onPressed,
    this.iconName,
    this.variant = AppButtonVariant.primary,
    this.loading = false,
    this.expand = false,
    this.compact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final String? iconName;
  final AppButtonVariant variant;
  final bool loading;
  final bool expand;
  final bool compact;

  /// Used by `UiDriver.enabledTest` so `{"enabled": true}` finders wait.
  bool get isEnabled => onPressed != null && !loading;

  /// Used by `UiDriver.buttonTapResolver` for a direct, pointer-free tap.
  VoidCallback? get tapAction => isEnabled ? onPressed : null;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final (background, foreground, border) = switch (variant) {
      AppButtonVariant.primary => (
        scheme.primary,
        scheme.onPrimary,
        scheme.primary,
      ),
      AppButtonVariant.secondary => (
        scheme.surfaceContainerHighest,
        scheme.onSurface,
        Colors.transparent,
      ),
      AppButtonVariant.ghost => (
        Colors.transparent,
        scheme.primary,
        Colors.transparent,
      ),
    };
    final disabled = !isEnabled;
    final icon = iconName == null ? null : AppIcons.byName(iconName!);

    return Semantics(
      button: true,
      enabled: isEnabled,
      label: label,
      child: Opacity(
        opacity: disabled ? 0.45 : 1,
        child: Material(
          color: background,
          borderRadius: AppTokens.borderSmall,
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: tapAction,
            child: Container(
              decoration: BoxDecoration(
                borderRadius: AppTokens.borderSmall,
                border: border == Colors.transparent
                    ? null
                    : Border.all(color: border),
              ),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 12 : 18,
                vertical: compact ? 8 : 12,
              ),
              child: Row(
                mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading) ...[
                    AppLoader(size: compact ? 12 : 14),
                    const SizedBox(width: 8),
                  ] else if (icon != null) ...[
                    Icon(icon, size: compact ? 15 : 17, color: foreground),
                    const SizedBox(width: 8),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: foreground,
                        fontSize: compact ? 12 : 13.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Square icon-only button (star, refresh, …). Same host hooks apply.
class AppIconButton extends StatelessWidget {
  const AppIconButton({
    super.key,
    required this.iconName,
    required this.tooltip,
    this.onPressed,
    this.selected = false,
    this.semanticsLabel,
  });

  final String iconName;
  final String tooltip;

  /// Stable label for `{"label": ...}` finders when [tooltip] is translated.
  final String? semanticsLabel;
  final VoidCallback? onPressed;
  final bool selected;

  bool get isEnabled => onPressed != null;

  VoidCallback? get tapAction => onPressed;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final icon = AppIcons.byName(iconName) ?? Icons.help_outline;
    return Semantics(
      button: true,
      enabled: isEnabled,
      label: semanticsLabel ?? tooltip,
      child: Tooltip(
        message: tooltip,
        child: Material(
          color: selected
              ? scheme.primary.withValues(alpha: 0.12)
              : Colors.transparent,
          borderRadius: AppTokens.borderSmall,
          child: InkWell(
            onTap: onPressed,
            borderRadius: AppTokens.borderSmall,
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Icon(
                icon,
                size: 20,
                color: selected ? scheme.primary : scheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
