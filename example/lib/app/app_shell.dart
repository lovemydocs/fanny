import 'package:flutter/material.dart';

import '../data/job.dart';
import '../design/design.dart';
import '../features/board/board_page.dart';
import '../features/dashboard/dashboard_page.dart';
import '../features/demo/break_the_app.dart';
import '../features/inbox/inbox_page.dart';
import '../features/schedule/schedule_page.dart';
import '../features/settings/settings_page.dart';
import '../l10n/app_strings.dart';
import 'app_navigator.dart';
import 'app_nav.dart';
import 'app_state.dart';

/// Responsive shell: navigation rail on wide windows, bottom bar on phones.
/// Both render the same [AppNavButton]s, so a flow can tap `navBoard`
/// whatever the size.
class AppShell extends StatelessWidget {
  const AppShell({super.key});

  static const _pages = <Widget>[
    DashboardPage(),
    BoardPage(),
    SchedulePage(),
    InboxPage(),
    SettingsPage(),
  ];

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<int>(
      valueListenable: AppState.tab,
      builder: (context, tab, _) {
        return ValueListenableBuilder<List<InboxMessage>>(
          valueListenable: AppState.inbox,
          builder: (context, inbox, _) {
            final badge = inbox.isEmpty ? null : '${inbox.length}';
            return LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= 900;
                final content = IndexedStack(index: tab, children: _pages);
                return Scaffold(
                  appBar: _appBar(context, wide: wide),
                  body: wide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _Rail(tab: tab, badge: badge),
                            const VerticalDivider(width: 1),
                            Expanded(child: content),
                          ],
                        )
                      : content,
                  bottomNavigationBar: wide
                      ? null
                      : _BottomBar(tab: tab, badge: badge),
                );
              },
            );
          },
        );
      },
    );
  }

  PreferredSizeWidget _appBar(BuildContext context, {required bool wide}) {
    final scheme = Theme.of(context).colorScheme;
    return AppBar(
      title: Row(
        children: [
          Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              color: scheme.primary,
              borderRadius: AppTokens.borderSmall,
            ),
            alignment: Alignment.center,
            child: Text(
              'Fd',
              style: TextStyle(
                color: scheme.onPrimary,
                fontWeight: FontWeight.w800,
                fontSize: 11,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            child: Text(
              t('app.title'),
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          if (wide) ...[
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                t('app.subtitle'),
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: scheme.onSurfaceVariant,
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ),
          ],
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: 4),
          child: BreakTheAppButton(compactLabel: !wide),
        ),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: AppButton(
            key: const ValueKey('flowsButton'),
            label: wide
                ? t('action.runAutomations')
                : t('action.runAutomationsShort'),
            iconName: 'flows',
            variant: AppButtonVariant.ghost,
            compact: true,
            onPressed: openFlowRunner,
          ),
        ),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(1),
        child: Divider(height: 1, color: scheme.outlineVariant),
      ),
    );
  }
}

class _Rail extends StatelessWidget {
  const _Rail({required this.tab, required this.badge});

  final int tab;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 184,
      child: Container(
        color: Theme.of(context).colorScheme.surface,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < appNavItems.length; i++) ...[
              AppNavButton(
                item: appNavItems[i],
                selected: tab == i,
                compact: false,
                badge: appNavItems[i].navKey == 'navInbox' ? badge : null,
                onTap: () => AppState.tab.value = i,
              ),
              const SizedBox(height: 4),
            ],
            const Spacer(),
            Text(
              '${t('common.signedInAs')} ada@field.test',
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                color: Theme.of(context).colorScheme.onSurfaceVariant,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.tab, required this.badge});

  final int tab;
  final String? badge;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              for (var i = 0; i < appNavItems.length; i++)
                Expanded(
                  child: AppNavButton(
                    item: appNavItems[i],
                    selected: tab == i,
                    compact: true,
                    badge: appNavItems[i].navKey == 'navInbox' ? badge : null,
                    onTap: () => AppState.tab.value = i,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
