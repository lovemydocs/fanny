import 'package:flutter/material.dart';

/// Fanny's own look — the only one it has.
///
/// Fanny is a tool a tester opens *over* someone else's app, so it looks the
/// same in every app it is dropped into: one light chrome, fixed. Until 1.6.0
/// there was a `FannyTheme` beside this: fifteen colors a host could
/// override, a dark `terminal` preset switchable at run time, and a hook for
/// the host's own dialog. All of it is gone. A panel that looked different in
/// every app was harder to recognise in a screenshot, harder to document and
/// harder to answer a question about than one that always looks like itself —
/// and two names for one palette (`FannyTheme` and `FannyPalette`) meant
/// every widget had to pick one.
///
/// The host still owns everything that matters to a *flow*: finders,
/// handlers, localisation, navigation and the catalog. See `doc/host-hooks.md`.
abstract final class FannyPalette {
  /// Text and icons.
  static const ink = Color(0xFF1A1A1A);

  /// The page behind everything.
  static const paper = Color(0xFFFFFFFF);

  /// Primary actions and the selected state.
  static const blue = Color(0xFF334155);

  /// Failure.
  static const warm = Color(0xFFB91C1C);

  /// The tint behind a failure.
  static const warmSoft = Color(0xFFF5F5F5);

  /// Success.
  static const green = Color(0xFF15803D);

  /// Soft fill behind a success status badge.
  static const successSoft = Color(0xFFEAF5EE);

  /// Soft fill behind a failure status badge.
  static const dangerSoft = Color(0xFFFBEAEA);

  /// Soft fill for write / mutating flow tags.
  static const warningSoft = Color(0xFFF8F1E7);

  /// High-contrast live target ring (reads on dark and light hosts).
  static const highlight = Color(0xFF2563EB);

  /// The tint behind a highlight.
  static const lemon = Color(0xFFF5F5F5);

  /// Borders and dividers.
  static const line = Color(0xFFE5E5E5);

  /// Secondary text.
  static const muted = Color(0xFF737373);

  /// Secondary text that still has to be read.
  static const mutedStrong = Color(0xFF525252);

  /// Something worth saying, short of a failure.
  static const warning = Color(0xFF737373);

  /// Information, and the origin chip.
  static const info = Color(0xFF737373);

  /// The tint behind information.
  static const infoSoft = Color(0xFFF5F5F5);

  /// Panels and cards.
  static const surface = Color(0xFFFFFFFF);

  /// Recessed rows: params, curl, logs.
  static const inset = Color(0xFFF5F5F5);

  /// The HUD bar, which sits over the app rather than in a page of its own.
  static const overlaySurface = ink;

  /// Text on [overlaySurface].
  static const overlayForeground = paper;

  /// Panel and card corner radius.
  static const double radius = 6.0;

  /// Compact control radius: badges, buttons, chips.
  static const double radiusCompact = 4.0;

  /// Same as [radiusCompact]; kept for callers that used pill chips.
  static const double radiusPill = radiusCompact;

  static const double borderWidth = 1.0;

  /// Elevation is off. The HUD may use a short shadow locally.
  static const bool useElevation = false;

  static const String monoFontFamily = 'monospace';

  /// Always light: there is no dark Fanny.
  static const brightness = Brightness.light;

  /// Fanny's own Material chrome — used by [FlowRunnerPage] and the floating
  /// HUD / recorder so host [ThemeData] never leaks into Fanny widgets.
  static ThemeData get chrome => ThemeData(
        useMaterial3: true,
        brightness: brightness,
        scaffoldBackgroundColor: paper,
        colorScheme: const ColorScheme(
          brightness: brightness,
          primary: blue,
          onPrimary: paper,
          secondary: blue,
          onSecondary: paper,
          error: warm,
          onError: paper,
          surface: paper,
          onSurface: ink,
        ),
        dividerColor: line,
        appBarTheme: const AppBarTheme(
          backgroundColor: paper,
          foregroundColor: ink,
          elevation: 0,
        ),
      );
}

abstract final class FannyStyles {
  static const bodySmall = TextStyle(fontSize: 12, height: 1.35);
  static const bodyMedium = TextStyle(
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w500,
  );
  static const title = TextStyle(
    fontSize: 16,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );
  static const headline = TextStyle(
    fontSize: 16,
    height: 1.25,
    fontWeight: FontWeight.w600,
  );
  static const caption = TextStyle(fontSize: 12, height: 1.3);
  static const captionStrong = TextStyle(
    fontSize: 12,
    height: 1.3,
    fontWeight: FontWeight.w600,
  );

  /// Row labels and short prose.
  static const proseSmall = TextStyle(fontSize: 13, height: 1.35);

  /// Ids, params, curl, and logs.
  static const mono = TextStyle(
    fontSize: 12,
    height: 1.4,
    fontFamily: 'monospace',
  );
}

void showFannyNotice(
  BuildContext context, {
  required String title,
  Duration duration = const Duration(seconds: 2),
}) {
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      content: Text(
        title,
        style: FannyStyles.proseSmall.copyWith(color: FannyPalette.paper),
      ),
      duration: duration,
      behavior: SnackBarBehavior.floating,
      backgroundColor: FannyPalette.ink,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
      ),
    ),
  );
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
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(FannyPalette.radius),
      ),
    ),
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
    this.maxWidth = 420,
  });

  final String titleText;
  final String? bodyText;
  final Widget? body;
  final String primaryButtonText;
  final String? secondaryButtonText;
  final VoidCallback? onTapPrimaryButton;
  final VoidCallback? onTapSecondaryButton;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final base = Theme.of(context);
    final radius = BorderRadius.circular(FannyPalette.radius);
    final shape = RoundedRectangleBorder(
      borderRadius: radius,
      side: const BorderSide(color: FannyPalette.line),
    );
    return Theme(
      data: base.copyWith(
        colorScheme: base.colorScheme.copyWith(primary: FannyPalette.blue),
      ),
      child: AlertDialog(
        backgroundColor: FannyPalette.paper,
        shape: shape,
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
                style: FannyStyles.proseSmall.copyWith(color: FannyPalette.ink),
              ),
        ),
        actions: [
          if (secondaryButtonText != null)
            TextButton(
              onPressed: onTapSecondaryButton,
              style: TextButton.styleFrom(foregroundColor: FannyPalette.muted),
              child: Text(secondaryButtonText!),
            ),
          FilledButton(
            onPressed: onTapPrimaryButton,
            style: FilledButton.styleFrom(
              backgroundColor: FannyPalette.blue,
              foregroundColor: FannyPalette.paper,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
              ),
              elevation: 0,
            ),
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
    final label = Text(text);
    final child = icon == null
        ? label
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 16),
                const SizedBox(width: 6),
              ],
              Flexible(child: label),
            ],
          );

    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(FannyPalette.radiusCompact),
    );

    if (filled) {
      return FilledButton(
        onPressed: onPressed,
        style: FilledButton.styleFrom(
          backgroundColor: FannyPalette.blue,
          foregroundColor: FannyPalette.paper,
          disabledBackgroundColor: FannyPalette.line,
          shape: shape,
          elevation: 0,
        ),
        child: child,
      );
    }
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        foregroundColor: FannyPalette.ink,
        side: const BorderSide(color: FannyPalette.line),
        shape: shape,
      ),
      child: child,
    );
  }
}
