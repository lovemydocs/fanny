import 'package:flutter/material.dart';

import 'app_card.dart';

/// Dashboard number tile. The value carries the `ValueKey` flows read.
class AppMetricTile extends StatelessWidget {
  const AppMetricTile({
    super.key,
    required this.valueKey,
    required this.label,
    required this.value,
    this.caption,
    this.accented = false,
  });

  final String valueKey;
  final String label;
  final String value;
  final String? caption;
  final bool accented;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AppCard(
      accented: accented,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.labelSmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              letterSpacing: 0.6,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            key: ValueKey(valueKey),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontWeight: FontWeight.w700,
              height: 1.1,
            ),
          ),
          if (caption != null)
            Text(
              caption!,
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
        ],
      ),
    );
  }
}
