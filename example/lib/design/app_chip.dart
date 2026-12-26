import 'package:flutter/material.dart';

import '../app/app_theme.dart';
import 'app_tokens.dart';

enum AppChipTone { neutral, positive, warning, info }

/// Compact status label. Soft fill, no decorative border ring.
class AppChip extends StatelessWidget {
  const AppChip({
    super.key,
    required this.label,
    this.tone = AppChipTone.neutral,
    this.iconName,
  });

  final String label;
  final AppChipTone tone;
  final String? iconName;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = AppPalette.of(context);
    final color = switch (tone) {
      AppChipTone.neutral => scheme.onSurfaceVariant,
      AppChipTone.positive => palette.success,
      AppChipTone.warning => palette.warning,
      AppChipTone.info => palette.accent,
    };
    final icon = iconName == null ? null : AppIcons.byName(iconName!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
