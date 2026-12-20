import 'package:flutter/material.dart';

import 'app_button.dart';
import 'app_tokens.dart';

/// The app's own dialog, and a target a flow has to be able to name.
///
/// `finish_job` drives it with `ui.confirmDialog`, `dialogType: "AppDialog"`
/// and `primaryType: "AppPrimaryButton"` — which is what
/// `UiDriver.registerWidgetType` and `UiDriver.dialogTypeNames` in
/// `main.dart` are for. Fanny's own prompts (`ui.confirm`, `ui.ask`) use
/// Fanny's dialog, not this one: the tool looks the same in every app.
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
