import 'package:flutter/material.dart';

import '../../app/app_theme.dart';
import '../../design/design.dart';
import '../../l10n/app_strings.dart';

/// Immediate "Starting demo…" feedback while Fanny mounts after a first tap.
///
/// The starter card and Break sheet dismiss before the HUD finishes leave /
/// reset waits, so without this pill the app looks frozen for a beat.
abstract final class DemoLaunchFeedback {
  static final ValueNotifier<bool> active = ValueNotifier<bool>(false);

  static void show() {
    if (active.value) return;
    active.value = true;
  }

  static void hide() {
    if (!active.value) return;
    active.value = false;
  }

  /// Restores the idle state. Tests only.
  @visibleForTesting
  static void reset() => active.value = false;
}

/// Compact status chip shown above the login / shell while Fanny starts.
class DemoLaunchBusyBanner extends StatelessWidget {
  const DemoLaunchBusyBanner({super.key});

  static const bannerKey = ValueKey<String>('demoLaunchBusy');

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DemoLaunchFeedback.active,
      builder: (context, isActive, _) {
        if (!isActive) return const SizedBox.shrink();
        final theme = Theme.of(context);
        final scheme = theme.colorScheme;
        final palette = AppPalette.of(context);
        return SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
              child: Material(
                key: bannerKey,
                color: palette.elevated,
                elevation: 4,
                shadowColor: Colors.black.withValues(alpha: 0.28),
                shape: RoundedRectangleBorder(
                  borderRadius: AppTokens.border,
                  side: BorderSide(
                    color: scheme.outlineVariant.withValues(alpha: 0.7),
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // Static icon on purpose: a CircularProgressIndicator
                      // keeps pumpAndSettle alive in widget tests.
                      Icon(
                        Icons.auto_awesome,
                        size: 16,
                        color: scheme.primary,
                      ),
                      const SizedBox(width: 10),
                      Text(
                        t('demo.starting'),
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
