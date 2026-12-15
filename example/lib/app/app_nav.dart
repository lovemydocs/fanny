import 'package:flutter/material.dart';

import '../design/design.dart';
import '../l10n/app_strings.dart';

/// One shell destination. The same list feeds the rail and the bottom bar, so
/// flows find `navBoard` at any window size.
class AppNavItem {
  const AppNavItem({
    required this.navKey,
    required this.labelKey,
    required this.iconName,
  });

  final String navKey;
  final String labelKey;
  final String iconName;

  String get label => t(labelKey);
}

const appNavItems = <AppNavItem>[
  AppNavItem(
    navKey: 'navDashboard',
    labelKey: 'nav.dashboard',
    iconName: 'dashboard',
  ),
  AppNavItem(navKey: 'navBoard', labelKey: 'nav.board', iconName: 'board'),
  AppNavItem(
    navKey: 'navSchedule',
    labelKey: 'nav.schedule',
    iconName: 'schedule',
  ),
  AppNavItem(navKey: 'navInbox', labelKey: 'nav.inbox', iconName: 'inbox'),
  AppNavItem(
    navKey: 'navSettings',
    labelKey: 'nav.settings',
    iconName: 'settings',
  ),
];

/// Destination button shared by both nav layouts.
class AppNavButton extends StatelessWidget {
  const AppNavButton({
    super.key,
    required this.item,
    required this.selected,
    required this.onTap,
    required this.compact,
    this.badge,
  });

  final AppNavItem item;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;
  final String? badge;

  /// Read by `UiDriver.buttonTapResolver`, like [AppButton.tapAction].
  VoidCallback? get tapAction => onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected ? scheme.primary : scheme.onSurfaceVariant;
    final icon = AppIcons.byName(item.iconName) ?? Icons.circle_outlined;
    final label = Text(
      item.label,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        color: color,
        fontSize: compact ? 11 : 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
      ),
    );

    return Semantics(
      button: true,
      selected: selected,
      label: item.label,
      child: Material(
        color: selected
            ? scheme.primary.withValues(alpha: 0.10)
            : Colors.transparent,
        borderRadius: AppTokens.borderSmall,
        child: InkWell(
          key: ValueKey(item.navKey),
          onTap: onTap,
          borderRadius: AppTokens.borderSmall,
          child: Padding(
            padding: compact
                ? const EdgeInsets.symmetric(horizontal: 10, vertical: 6)
                : const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: compact
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _icon(icon, color, scheme.primary),
                      const SizedBox(height: 2),
                      label,
                    ],
                  )
                : Row(
                    children: [
                      _icon(icon, color, scheme.primary),
                      const SizedBox(width: 10),
                      Expanded(child: label),
                    ],
                  ),
          ),
        ),
      ),
    );
  }

  Widget _icon(IconData icon, Color color, Color badgeColor) {
    final count = badge;
    final glyph = Icon(icon, size: compact ? 20 : 18, color: color);
    if (count == null) return glyph;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        glyph,
        Positioned(
          right: -6,
          top: -4,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              count,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
