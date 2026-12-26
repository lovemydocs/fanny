import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

import '../../app/app_navigator.dart';
import '../../app/app_theme.dart';
import '../../design/design.dart';
import '../../l10n/app_strings.dart';
import 'break_the_app.dart';
import 'demo_launch_feedback.dart';

/// In-memory, once-per-session gate for the Field desk demo starter.
///
/// Lives only for the process: dismissing or launching the demo never nags
/// again until the app is cold-started. Widget tests call [reset] / [consume]
/// so the card does not sit on top of login finders during gated flows.
abstract final class DemoStartSession {
  static final ValueNotifier<bool> available = ValueNotifier<bool>(true);

  /// True until the user dismisses or starts the demo in this process.
  static bool get isAvailable => available.value;

  /// Hides the starter for the rest of the session.
  static void consume() {
    if (!available.value) return;
    available.value = false;
  }

  /// Restores the starter. Tests only.
  @visibleForTesting
  static void reset() {
    available.value = true;
  }
}

/// Compact floating card that offers a one-tap Run all Follow demo.
///
/// Anchored to the bottom of the [MaterialApp] builder stack so it never
/// steals hits outside its own bounds — login fields, Automations, and shell
/// chrome stay tappable underneath.
class DemoStartBanner extends StatelessWidget {
  const DemoStartBanner({super.key});

  static const watchKey = ValueKey<String>('demoStartWatch');
  static const breakKey = ValueKey<String>('demoStartBreak');
  static const dismissKey = ValueKey<String>('demoStartDismiss');
  static const cardKey = ValueKey<String>('demoStartCard');

  /// Space the login form leaves clear so fields can scroll above the card.
  static const clearance = 168.0;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: DemoStartSession.available,
      builder: (context, isAvailable, _) {
        if (!isAvailable) return const SizedBox.shrink();
        // Gate harnesses force Fast; keep the card off their tree so login
        // finders stay clear without each host wiring DemoStartSession.
        return ValueListenableBuilder<UiFlowPace>(
          valueListenable: UiFlowConfig.pace,
          builder: (context, pace, _) {
            if (pace == UiFlowPace.fast) return const SizedBox.shrink();
            return const _DemoStartCard();
          },
        );
      },
    );
  }
}

class _DemoStartCard extends StatefulWidget {
  const _DemoStartCard();

  @override
  State<_DemoStartCard> createState() => _DemoStartCardState();
}

class _DemoStartCardState extends State<_DemoStartCard> {
  bool _launching = false;

  Future<void> _onWatch() async {
    if (_launching) return;
    setState(() => _launching = true);
    await launchWatchFannyWork();
    if (mounted) setState(() => _launching = false);
  }

  void _onBreak() {
    if (_launching) return;
    DemoStartSession.consume();
    showBreakTheAppPicker(context);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = AppPalette.of(context);

    return SafeArea(
      child: Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: Material(
              key: DemoStartBanner.cardKey,
              color: palette.elevated,
              elevation: 6,
              shadowColor: Colors.black.withValues(alpha: 0.35),
              shape: RoundedRectangleBorder(
                borderRadius: AppTokens.border,
                side: BorderSide(
                  color: scheme.outlineVariant.withValues(alpha: 0.7),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                t('demo.watchTitle'),
                                style: theme.textTheme.titleSmall,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                t('demo.watchSubtitle'),
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: scheme.onSurfaceVariant,
                                  height: 1.35,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          key: DemoStartBanner.dismissKey,
                          tooltip: t('demo.notNow'),
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(
                            minWidth: 36,
                            minHeight: 36,
                          ),
                          onPressed: _launching
                              ? null
                              : DemoStartSession.consume,
                          icon: Icon(
                            Icons.close,
                            size: 18,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final stackActions = constraints.maxWidth < 300;
                        final watchButton = AppButton(
                          key: DemoStartBanner.watchKey,
                          label: t('demo.watchAction'),
                          iconName: 'flows',
                          expand: true,
                          compact: true,
                          loading: _launching,
                          onPressed: _launching ? null : _onWatch,
                        );
                        final breakButton = AppButton(
                          key: DemoStartBanner.breakKey,
                          label: t('action.breakApp'),
                          iconName: 'warning',
                          variant: AppButtonVariant.secondary,
                          expand: true,
                          compact: true,
                          onPressed: _launching ? null : _onBreak,
                        );
                        if (stackActions) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              watchButton,
                              const SizedBox(height: 8),
                              breakButton,
                            ],
                          );
                        }
                        return Row(
                          children: [
                            Expanded(child: watchButton),
                            const SizedBox(width: 8),
                            Expanded(child: breakButton),
                          ],
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Demo flows that the Automations **Run all** button would start.
List<FlowDefinition> demoRunAllFlows() {
  return [
    for (final flow in FlowCatalog.all)
      if (!flow.hidden && !flow.excludeFromRunAll) flow,
  ];
}

/// Dismisses the starter and launches the Run all batch in Follow pace with
/// the live HUD (ghost finger + step captions). Flows that need a session
/// sign in themselves, so the user never hunts for credentials or opens
/// Automations.
@visibleForTesting
Future<void> launchWatchFannyWork() async {
  // Show feedback before the card goes away — catalog warm + leave/reset
  // waits used to leave a blank gap that looked like a freeze.
  DemoLaunchFeedback.show();
  DemoStartSession.consume();

  UiFlowConfig.pace.value = UiFlowPace.follow;
  UiFlowConfig.showGhostFinger.value = true;

  try {
    if (FlowCatalog.all.isEmpty) {
      await FlowCatalogLoader.load();
    }
  } catch (error) {
    debugPrint('Demo start: catalog load failed: $error');
    DemoLaunchFeedback.hide();
    return;
  }

  final flows = demoRunAllFlows();
  if (flows.isEmpty) {
    debugPrint('Demo start: no Run all flows in the catalog');
    DemoLaunchFeedback.hide();
    return;
  }

  // The banner lives in [MaterialApp.builder], above the Navigator Overlay.
  // Launch from the navigator's own Overlay so leaveRunnerShell / HUD share
  // the same tree as Automations → Run all.
  final overlay = appNavigatorKey.currentState?.overlay;
  final launchContext = overlay?.context;
  if (overlay == null ||
      !overlay.mounted ||
      launchContext == null ||
      !launchContext.mounted) {
    debugPrint('Demo start: no Overlay context to launch from');
    DemoLaunchFeedback.hide();
    return;
  }

  try {
    final running = UiFlowLauncher.launchBatch(
      context: launchContext,
      flows: flows,
    );
    // launchBatch sets isActive and mounts the HUD synchronously before its
    // first await — clear the pill so it does not sit on top of the HUD.
    if (UiFlowLauncher.isActive) {
      DemoLaunchFeedback.hide();
    }
    await running;
  } catch (error, stack) {
    debugPrint('Demo start: launch failed: $error\n$stack');
  } finally {
    DemoLaunchFeedback.hide();
  }
}
