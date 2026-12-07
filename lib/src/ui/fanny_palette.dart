import 'package:flutter/material.dart';

/// Neutral overlay colors. The HUD does not read the host design system.
abstract final class FannyPalette {
  static const ink = Color(0xFF1C2430);
  static const paper = Color(0xFFFFFFFF);
  static const blue = Color(0xFF1F6FEB);
  static const warm = Color(0xFFC2410C);
  static const warmSoft = Color(0xFFFFEDD5);
  static const green = Color(0xFF15803D);
  static const lemon = Color(0xFFFEF3C7);
  static const line = Color(0xFFE7E5E4);
  static const muted = Color(0xFF78716C);
  static const mutedStrong = Color(0xFF57534E);
  static const warning = Color(0xFFB45309);
  static const info = Color(0xFF0369A1);
  static const infoSoft = Color(0xFFE0F2FE);
}

abstract final class FannyStyles {
  static const bodySmall = TextStyle(fontSize: 12, height: 1.35);
  static const bodyMedium = TextStyle(
    fontSize: 14,
    height: 1.35,
    fontWeight: FontWeight.w500,
  );
  static const title = TextStyle(
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );
  static const headline = TextStyle(
    fontSize: 20,
    height: 1.25,
    fontWeight: FontWeight.w600,
  );
  static const caption = TextStyle(fontSize: 12, height: 1.3);
  static const captionStrong = TextStyle(
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );
}

void showFannyNotice(
  BuildContext context, {
  required String title,
  Duration duration = const Duration(seconds: 2),
}) {
  ScaffoldMessenger.of(
    context,
  ).showSnackBar(SnackBar(content: Text(title), duration: duration));
}

Future<T?> showFannySheet<T>({
  required BuildContext context,
  required Widget body,
  VoidCallback? onClose,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    backgroundColor: FannyPalette.paper,
    builder: (context) => body,
  ).whenComplete(() => onClose?.call());
}

class FannyDialog extends StatelessWidget {
  const FannyDialog({
    super.key,
    required this.titleText,
    this.bodyText,
    this.body,
    required this.primaryButtonText,
    this.secondaryButtonText,
    this.onTapPrimaryButton,
    this.onTapSecondaryButton,
    this.cancelableDialog = false,
    this.maxWidth = 420,
  });

  final String titleText;
  final String? bodyText;
  final Widget? body;
  final String primaryButtonText;
  final String? secondaryButtonText;
  final VoidCallback? onTapPrimaryButton;
  final VoidCallback? onTapSecondaryButton;
  final bool cancelableDialog;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(titleText, style: FannyStyles.title),
      content: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: body ?? Text(bodyText ?? '', style: FannyStyles.bodySmall),
      ),
      actions: [
        if (secondaryButtonText != null)
          TextButton(
            onPressed: onTapSecondaryButton,
            child: Text(secondaryButtonText!),
          ),
        FilledButton(
          onPressed: onTapPrimaryButton,
          child: Text(primaryButtonText),
        ),
      ],
    );
  }
}

class FannyAction extends StatelessWidget {
  const FannyAction({
    super.key,
    required this.text,
    required this.onPressed,
    this.icon,
    this.filled = true,
  });

  final String text;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final child = icon == null
        ? Text(text)
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 18),
              const SizedBox(width: 6),
              Text(text),
            ],
          );
    if (filled) {
      return FilledButton(onPressed: onPressed, child: child);
    }
    return OutlinedButton(onPressed: onPressed, child: child);
  }
}
