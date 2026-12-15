import 'package:flutter/material.dart';

import 'app_tokens.dart';

/// Centered placeholder with an icon, used by Inbox and the lanes.
class AppEmptyState extends StatelessWidget {
  const AppEmptyState({
    super.key,
    required this.title,
    this.message,
    this.iconName = 'done',
  });

  final String title;
  final String? message;
  final String iconName;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icon = AppIcons.byName(iconName) ?? Icons.inbox_outlined;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 28, color: theme.colorScheme.onSurfaceVariant),
            const SizedBox(height: AppTokens.gapSmall),
            Text(title, style: theme.textTheme.titleSmall),
            if (message != null) ...[
              const SizedBox(height: 4),
              Text(
                message!,
                textAlign: TextAlign.center,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
