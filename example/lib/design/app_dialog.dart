import 'package:flutter/material.dart';

import 'app_button.dart';
import 'app_tokens.dart';

/// Brand dialog used by the app *and* by Fanny.
///
/// `main.dart` passes a builder to `FannyTheme.apply(dialogBuilder: …)`, so
/// `ui.confirm` / `ui.ask` and the app's own confirmations look the same.
/// Flows target it with `dialogType: "AppDialog"` plus
/// `primaryType: "AppPrimaryButton"`.
class AppDialog extends StatelessWidget {
  const AppDialog({
    super.key,
    required this.title,
    required this.primaryLabel,
    this.message,
    this.body,
    this.secondaryLabel,
    this.onPrimary,
    this.onSecondary,
    this.maxWidth = 420,
  });

  final String title;
  final String primaryLabel;
  final String? message;
  final Widget? body;
  final String? secondaryLabel;
  final VoidCallback? onPrimary;
  final VoidCallback? onSecondary;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = secondaryLabel;
    return Dialog(
      backgroundColor: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: AppTokens.border,
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppTokens.gapSmall),
              if (body != null)
                body!
              else if (message != null)
                Text(message!, style: theme.textTheme.bodyMedium),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (secondary != null) ...[
                    AppButton(
                      label: secondary,
                      variant: AppButtonVariant.secondary,
                      compact: true,
                      onPressed: onSecondary,
                    ),
                    const SizedBox(width: AppTokens.gapSmall),
                  ],
                  AppButton(
                    label: primaryLabel,
                    compact: true,
                    onPressed: onPrimary,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
