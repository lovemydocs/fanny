import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../data/job.dart';
import '../../design/design.dart';
import '../../l10n/app_strings.dart';

/// Notification list. Every row is dismissible and carries the shared
/// semantics label `inboxMessage`, which is how `inbox_triage` swipes
/// `index: 0` over and over with `repeat.whileVisible`.
class InboxPage extends StatelessWidget {
  const InboxPage({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<List<InboxMessage>>(
      valueListenable: AppState.inbox,
      builder: (context, messages, _) {
        return Padding(
          padding: AppTokens.pagePadding,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Text(
                          t('inbox.title'),
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: AppTokens.gapSmall),
                        Text(
                          '${messages.length}',
                          key: const ValueKey('inboxCount'),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  AppButton(
                    key: const ValueKey('archiveAllButton'),
                    label: t('action.archiveAll'),
                    iconName: 'archive',
                    variant: AppButtonVariant.secondary,
                    compact: true,
                    onPressed: messages.isEmpty
                        ? null
                        : () => AppState.inbox.value = const <InboxMessage>[],
                  ),
                ],
              ),
              const SizedBox(height: AppTokens.gap),
              Expanded(
                child: AppCard(
                  padding: EdgeInsets.zero,
                  child: messages.isEmpty
                      ? KeyedSubtree(
                          key: const ValueKey('inboxEmpty'),
                          child: AppEmptyState(
                            title: t('inbox.empty'),
                            message: t('inbox.emptyHint'),
                          ),
                        )
                      : ListView.separated(
                          itemCount: messages.length,
                          separatorBuilder: (_, __) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final message = messages[index];
                            return Dismissible(
                              key: ValueKey('inboxRow_${message.id}'),
                              background: ColoredBox(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.12,
                                ),
                              ),
                              onDismissed: (_) =>
                                  AppState.archiveMessage(message.id),
                              child: Semantics(
                                label: 'inboxMessage',
                                container: true,
                                child: Material(
                                  color: theme.colorScheme.surface,
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 12,
                                    ),
                                    child: Row(
                                      children: [
                                        Icon(
                                          AppIcons.byName('inbox'),
                                          size: 18,
                                          color:
                                              theme.colorScheme.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 12),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                message.title,
                                                style: theme
                                                    .textTheme
                                                    .bodyMedium
                                                    ?.copyWith(
                                                      fontWeight:
                                                          FontWeight.w600,
                                                    ),
                                              ),
                                              Text(
                                                message.body,
                                                style: theme.textTheme.bodySmall
                                                    ?.copyWith(
                                                      color: theme
                                                          .colorScheme
                                                          .onSurfaceVariant,
                                                    ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        AppIconButton(
                                          key: ValueKey(
                                            'archiveRow_${message.id}',
                                          ),
                                          iconName: 'archive',
                                          tooltip: 'Archive',
                                          semanticsLabel: 'archiveMessage',
                                          onPressed: () =>
                                              AppState.archiveMessage(
                                                message.id,
                                              ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
