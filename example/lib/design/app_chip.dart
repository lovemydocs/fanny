import 'package:flutter/material.dart';

import 'app_tokens.dart';

enum AppChipTone { neutral, positive, warning, info }

/// Status pill. Flows read it with `ui.readText` or wait for it to appear.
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
    final color = switch (tone) {
      AppChipTone.neutral => scheme.onSurfaceVariant,
      AppChipTone.positive => const Color(0xFF15803D),
      AppChipTone.warning => scheme.error,
      AppChipTone.info => scheme.primary,
    };
    final icon = iconName == null ? null : AppIcons.byName(iconName!);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 13, color: color),
            const SizedBox(width: 5),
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
