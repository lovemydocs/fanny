import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import 'app_tokens.dart';

/// Soft elevated surface used for panels. Borders are reserved for accent.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.title,
    this.trailing,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
    this.accented = false,
  });

  final Widget child;
  final String? title;
  final Widget? trailing;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final bool accented;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = AppPalette.of(context);
    final heading = title;
    final content = Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (heading != null) ...[
            Row(
              children: [
                Expanded(
                  child: Text(
                    heading,
                    style: theme.textTheme.titleSmall,
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            const SizedBox(height: AppTokens.gapSmall),
          ],
          Flexible(child: child),
        ],
      ),
    );

    return Material(
      color: accented
          ? scheme.primary.withValues(alpha: 0.08)
          : palette.elevated,
      shape: RoundedRectangleBorder(
        borderRadius: AppTokens.border,
        side: accented
            ? BorderSide(color: scheme.primary.withValues(alpha: 0.35))
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

/// Section heading used above groups of content. Normal case, not ALL-CAPS.
class AppSectionTitle extends StatelessWidget {
  const AppSectionTitle(this.label, {super.key, this.trailing});

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: AppTokens.gapSmall),
      child: Row(
        children: [
          Expanded(
            child: Text(label, style: theme.textTheme.titleSmall),
          ),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}
