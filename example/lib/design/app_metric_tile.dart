import 'package:flutter/material.dart';

import 'app_card.dart';
import 'app_tokens.dart';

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

  /// Optional supporting line. Skipped when it only repeats [label].
  final String? caption;
  final bool accented;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final showCaption =
        caption != null &&
        caption!.trim().isNotEmpty &&
        caption!.toLowerCase() != label.toLowerCase();
    return AppCard(
      accented: accented,
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: theme.textTheme.bodySmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            key: ValueKey(valueKey),
            style: theme.textTheme.headlineSmall?.copyWith(
              fontFeatures: AppTokens.tabular,
              height: 1.1,
            ),
          ),
          if (showCaption)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                caption!,
                style: theme.textTheme.bodySmall,
              ),
            ),
        ],
      ),
    );
  }
}
