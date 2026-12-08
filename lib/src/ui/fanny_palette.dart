import 'package:flutter/material.dart';

/// Host-overridable colors and dialog chrome for Fanny's own UI.
///
/// Defaults keep Fanny Zurich-agnostic. Call [apply] (or set fields) from the
/// host before opening [FlowRunnerPage].
abstract final class FannyTheme {
  static Color ink = const Color(0xFF1C2430);
  static Color paper = const Color(0xFFFFFFFF);
  static Color primary = const Color(0xFF1F6FEB);
  static Color warm = const Color(0xFFC2410C);
  static Color warmSoft = const Color(0xFFFFEDD5);
  static Color green = const Color(0xFF15803D);
  static Color lemon = const Color(0xFFFEF3C7);
  static Color line = const Color(0xFFE7E5E4);
  static Color muted = const Color(0xFF78716C);
  static Color mutedStrong = const Color(0xFF57534E);
  static Color warning = const Color(0xFFB45309);
  static Color info = const Color(0xFF0369A1);
  static Color infoSoft = const Color(0xFFE0F2FE);

  /// When set, Fanny confirmation dialogs use this widget instead of Material
  /// [AlertDialog]. Map to the host design-system dialog (e.g. OZPrimaryDialog).
  static FannyDialogBuilder? dialogBuilder;

  /// Applies a color set (and optionally a dialog builder) in one call.
  static void apply({
    Color? ink,
    Color? paper,
    Color? primary,
    Color? warm,
    Color? warmSoft,
    Color? green,
    Color? lemon,
    Color? line,
    Color? muted,
    Color? mutedStrong,
    Color? warning,
    Color? info,
    Color? infoSoft,
    FannyDialogBuilder? dialogBuilder,
    bool clearDialogBuilder = false,
  }) {
    if (ink != null) FannyTheme.ink = ink;
    if (paper != null) FannyTheme.paper = paper;
    if (primary != null) FannyTheme.primary = primary;
    if (warm != null) FannyTheme.warm = warm;
    if (warmSoft != null) FannyTheme.warmSoft = warmSoft;
    if (green != null) FannyTheme.green = green;
    if (lemon != null) FannyTheme.lemon = lemon;
    if (line != null) FannyTheme.line = line;
    if (muted != null) FannyTheme.muted = muted;
    if (mutedStrong != null) FannyTheme.mutedStrong = mutedStrong;
    if (warning != null) FannyTheme.warning = warning;
    if (info != null) FannyTheme.info = info;
    if (infoSoft != null) FannyTheme.infoSoft = infoSoft;
    if (clearDialogBuilder) {
      FannyTheme.dialogBuilder = null;
    } else if (dialogBuilder != null) {
      FannyTheme.dialogBuilder = dialogBuilder;
    }
  }
}

/// Spec passed to [FannyTheme.dialogBuilder].
final class FannyDialogSpec {
  const FannyDialogSpec({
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
}

typedef FannyDialogBuilder = Widget Function(FannyDialogSpec spec);

/// Live palette used across Fanny UI. Values come from [FannyTheme].
abstract final class FannyPalette {
  static Color get ink => FannyTheme.ink;
  static Color get paper => FannyTheme.paper;
  static Color get blue => FannyTheme.primary;
  static Color get warm => FannyTheme.warm;
  static Color get warmSoft => FannyTheme.warmSoft;
  static Color get green => FannyTheme.green;
  static Color get lemon => FannyTheme.lemon;
  static Color get line => FannyTheme.line;
  static Color get muted => FannyTheme.muted;
  static Color get mutedStrong => FannyTheme.mutedStrong;
  static Color get warning => FannyTheme.warning;
  static Color get info => FannyTheme.info;
  static Color get infoSoft => FannyTheme.infoSoft;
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

  FannyDialogSpec get _spec => FannyDialogSpec(
    titleText: titleText,
    bodyText: bodyText,
    body: body,
    primaryButtonText: primaryButtonText,
    secondaryButtonText: secondaryButtonText,
    onTapPrimaryButton: onTapPrimaryButton,
    onTapSecondaryButton: onTapSecondaryButton,
    cancelableDialog: cancelableDialog,
    maxWidth: maxWidth,
  );

  @override
  Widget build(BuildContext context) {
    final builder = FannyTheme.dialogBuilder;
    // Host builders are for text confirmations (Reset, etc.). Rich bodies
    // such as the Run All summary keep the Material dialog so layout works.
    if (builder != null && body == null) {
      return builder(_spec);
    }

    final base = Theme.of(context);
    return Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(primary: FannyTheme.primary),
      ),
      child: AlertDialog(
        backgroundColor: FannyPalette.paper,
        title: Text(
          titleText,
          style: FannyStyles.title.copyWith(color: FannyPalette.ink),
        ),
        content: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child:
              body ??
              Text(
                bodyText ?? '',
                style: FannyStyles.bodySmall.copyWith(color: FannyPalette.ink),
              ),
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
      ),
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
