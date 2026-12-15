import 'dart:async';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../design/design.dart';
import '../../l10n/app_strings.dart';

/// Settings plus the automation lab.
///
/// The lab switches are what `audit_overflow`, `flaky_sync`,
/// `offline_recovery` and `host_smoke` flip before they run, and the
/// language / theme rows are what `i18n_switch` and `theme_tour` drive.
class SettingsPage extends StatelessWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SingleChildScrollView(
      padding: AppTokens.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionTitle(t('settings.language')),
          AppCard(
            child: Row(
              children: [
                AppButton(
                  key: const ValueKey('localeEnglish'),
                  label: 'English',
                  compact: true,
                  variant: AppStrings.locale.value == 'en'
                      ? AppButtonVariant.primary
                      : AppButtonVariant.secondary,
                  onPressed: () => AppStrings.locale.value = 'en',
                ),
                const SizedBox(width: AppTokens.gapSmall),
                AppButton(
                  key: const ValueKey('localeSpanish'),
                  label: 'Español',
                  compact: true,
                  variant: AppStrings.locale.value == 'es'
                      ? AppButtonVariant.primary
                      : AppButtonVariant.secondary,
                  onPressed: () => AppStrings.locale.value = 'es',
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.gap),
          AppSectionTitle(t('settings.appearance')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: AppState.darkMode,
                  builder: (context, isDark, _) => SwitchListTile(
                    key: const ValueKey('darkModeSwitch'),
                    value: isDark,
                    title: Text(t('settings.darkMode')),
                    onChanged: (value) => AppState.darkMode.value = value,
                  ),
                ),
                const Divider(height: 1),
                ValueListenableBuilder<FannyThemePreset>(
                  valueListenable: FannyTheme.presetNotifier,
                  builder: (context, preset, _) => ListTile(
                    title: Text(t('settings.fannyPreset')),
                    subtitle: Text(preset.name),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppButton(
                          key: const ValueKey('presetPaper'),
                          label: 'Paper',
                          compact: true,
                          variant: preset == FannyThemePreset.paper
                              ? AppButtonVariant.primary
                              : AppButtonVariant.secondary,
                          onPressed: () =>
                              FannyTheme.setPreset(FannyThemePreset.paper),
                        ),
                        const SizedBox(width: AppTokens.gapSmall),
                        AppButton(
                          key: const ValueKey('presetTerminal'),
                          label: 'Terminal',
                          compact: true,
                          variant: preset == FannyThemePreset.terminal
                              ? AppButtonVariant.primary
                              : AppButtonVariant.secondary,
                          onPressed: () =>
                              FannyTheme.setPreset(FannyThemePreset.terminal),
                        ),
                      ],
                    ),
                  ),
                ),
                const Divider(height: 1),
                ValueListenableBuilder<UiFlowPace>(
                  valueListenable: UiFlowConfig.pace,
                  builder: (context, pace, _) => ListTile(
                    title: Text(t('settings.pace')),
                    subtitle: Text(pace.name),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppButton(
                          key: const ValueKey('paceFollow'),
                          label: 'Follow',
                          compact: true,
                          variant: pace == UiFlowPace.follow
                              ? AppButtonVariant.primary
                              : AppButtonVariant.secondary,
                          onPressed: () =>
                              UiFlowConfig.pace.value = UiFlowPace.follow,
                        ),
                        const SizedBox(width: AppTokens.gapSmall),
                        AppButton(
                          key: const ValueKey('paceFast'),
                          label: 'Fast',
                          compact: true,
                          variant: pace == UiFlowPace.fast
                              ? AppButtonVariant.primary
                              : AppButtonVariant.secondary,
                          onPressed: () =>
                              UiFlowConfig.pace.value = UiFlowPace.fast,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.gap),
          AppSectionTitle(t('settings.lab')),
          AppCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                _LabSwitch(
                  switchKey: 'brokenLayoutSwitch',
                  title: t('settings.brokenLayout'),
                  hint: t('settings.brokenLayoutHint'),
                  notifier: AppState.labBrokenLayout,
                ),
                const Divider(height: 1),
                _LabSwitch(
                  switchKey: 'flakySyncSwitch',
                  title: t('settings.flakySync'),
                  hint: t('settings.flakySyncHint'),
                  notifier: AppState.labFlakySync,
                ),
                const Divider(height: 1),
                _LabSwitch(
                  switchKey: 'offlineSwitch',
                  title: t('settings.offline'),
                  hint: t('settings.offlineHint'),
                  notifier: AppState.labOffline,
                ),
                const Divider(height: 1),
                _LabSwitch(
                  switchKey: 'hostCatalogSwitch',
                  title: t('settings.hostCatalog'),
                  hint: t('settings.hostCatalogHint'),
                  notifier: AppState.labHostCatalog,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.gapSmall),
          Text(
            t('settings.labHint'),
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const _BrokenLayoutBlock(),
          const SizedBox(height: AppTokens.gap),
          AppButton(
            key: const ValueKey('signOutButton'),
            label: t('action.signOut'),
            variant: AppButtonVariant.secondary,
            onPressed: AppState.reset,
          ),
        ],
      ),
    );
  }
}

class _LabSwitch extends StatelessWidget {
  const _LabSwitch({
    required this.switchKey,
    required this.title,
    required this.hint,
    required this.notifier,
  });

  final String switchKey;
  final String title;
  final String hint;
  final ValueNotifier<bool> notifier;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: notifier,
      builder: (context, value, _) => SwitchListTile(
        key: ValueKey(switchKey),
        value: value,
        title: Text(title),
        subtitle: Text(hint, style: Theme.of(context).textTheme.bodySmall),
        onChanged: (next) => notifier.value = next,
      ),
    );
  }
}

/// Deliberately overflowing row for `ui.auditScreen`.
///
/// Flutter reports "A RenderFlex overflowed…" once per render object, so the
/// row is rebuilt under a fresh key every 700 ms while the lab switch is on.
/// That way the audit step always lands inside a reporting window instead of
/// depending on which frame first laid the row out.
class _BrokenLayoutBlock extends StatefulWidget {
  const _BrokenLayoutBlock();

  @override
  State<_BrokenLayoutBlock> createState() => _BrokenLayoutBlockState();
}

class _BrokenLayoutBlockState extends State<_BrokenLayoutBlock> {
  Timer? _timer;
  int _tick = 0;

  @override
  void initState() {
    super.initState();
    AppState.labBrokenLayout.addListener(_onToggle);
    _onToggle();
  }

  @override
  void dispose() {
    AppState.labBrokenLayout.removeListener(_onToggle);
    _timer?.cancel();
    super.dispose();
  }

  void _onToggle() {
    _timer?.cancel();
    if (AppState.labBrokenLayout.value) {
      _timer = Timer.periodic(const Duration(milliseconds: 700), (_) {
        if (mounted) setState(() => _tick++);
      });
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    if (!AppState.labBrokenLayout.value) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: AppTokens.gap),
      child: Row(
        key: ValueKey('brokenRow_$_tick'),
        children: [
          for (var i = 0; i < 5; i++)
            Container(
              width: 260,
              height: 44,
              margin: const EdgeInsets.only(right: 8),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: scheme.error.withValues(alpha: 0.08),
                borderRadius: AppTokens.borderSmall,
                border: Border.all(color: scheme.error.withValues(alpha: 0.4)),
              ),
              child: Text(
                'Overflowing card ${i + 1}',
                style: TextStyle(color: scheme.error, fontSize: 12),
              ),
            ),
        ],
      ),
    );
  }
}
