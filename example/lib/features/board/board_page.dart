import 'package:flutter/material.dart';

import '../../app/app_navigator.dart';
import '../../app/app_state.dart';
import '../../data/job.dart';
import '../../design/design.dart';
import '../../l10n/app_strings.dart';

/// Open / Done job board.
///
/// Drives `finish_job`, `find_job` and `add_job`: `searchField`, `laneOpen`,
/// `laneDone`, `job<Id>` rows, `siteField`, `noteField`, `doneButton` and
/// `doneLabel` all keep the keys those flows were written against.
class BoardPage extends StatefulWidget {
  const BoardPage({super.key});

  @override
  State<BoardPage> createState() => _BoardPageState();
}

class _BoardPageState extends State<BoardPage> {
  final _noteController = TextEditingController();
  final _searchController = TextEditingController();
  String _site = sites.first;
  String? _doneLine;

  @override
  void initState() {
    super.initState();
    AppState.resetTick.addListener(_onReset);
    // Fanny's ui.enterText writes the controller, so listen to refilter.
    _searchController.addListener(_onSearchText);
  }

  @override
  void dispose() {
    AppState.resetTick.removeListener(_onReset);
    _searchController.removeListener(_onSearchText);
    _noteController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchText() {
    if (mounted) setState(() {});
  }

  void _onReset() {
    if (!mounted) return;
    setState(() {
      _site = sites.first;
      _doneLine = null;
      _noteController.clear();
      _searchController.clear();
    });
  }

  List<Job> _visibleOpen(List<Job> open) {
    final query = _searchController.text.trim().toLowerCase();
    if (query.isEmpty) return open;
    return open.where((job) {
      return job.id.toLowerCase().contains(query) ||
          job.title.toLowerCase().contains(query) ||
          job.subtitle.toLowerCase().contains(query);
    }).toList();
  }

  Future<void> _onMarkDone() async {
    final done = AppState.done.value;
    if (done.isEmpty) return;
    final note = _noteController.text.trim();
    final headline = note.isEmpty ? done.first.title : note;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AppDialog(
        title: t('board.confirmTitle'),
        message:
            'Finish “$headline” at $_site with ${done.length} '
            'job${done.length == 1 ? '' : 's'}?',
        primaryLabel: t('action.confirm'),
        secondaryLabel: t('action.cancel'),
        onPrimary: () => Navigator.of(dialogContext).pop(true),
        onSecondary: () => Navigator.of(dialogContext).pop(false),
      ),
    );

    if (confirmed == true && mounted) {
      setState(() => _doneLine = 'Done: $headline · $_site');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ValueListenableBuilder<List<Job>>(
      valueListenable: AppState.catalog,
      builder: (context, open, _) {
        return ValueListenableBuilder<List<Job>>(
          valueListenable: AppState.done,
          builder: (context, done, _) {
            final visibleOpen = _visibleOpen(open);
            return SingleChildScrollView(
              padding: AppTokens.pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: AppField(
                          fieldKey: 'searchField',
                          label: t('field.search'),
                          hint: t('field.searchHint'),
                          controller: _searchController,
                          textInputAction: TextInputAction.search,
                          suffix: const Icon(Icons.search, size: 18),
                        ),
                      ),
                      const SizedBox(width: AppTokens.gapSmall),
                      AppButton(
                        key: const ValueKey('siteButton'),
                        label: t('action.site'),
                        iconName: 'site',
                        variant: AppButtonVariant.secondary,
                        onPressed: openSitePage,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.gap),
                  SizedBox(
                    height: 320,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: _Lane(
                            title: t('board.open'),
                            count: visibleOpen.length,
                            emptyHint: t('board.empty'),
                            jobs: visibleOpen,
                            listKey: const ValueKey('laneOpen'),
                            onAccept: null,
                          ),
                        ),
                        const SizedBox(width: AppTokens.gap),
                        Expanded(
                          child: _Lane(
                            title: t('board.done'),
                            count: done.length,
                            emptyHint: t('board.doneEmpty'),
                            jobs: done,
                            accented: true,
                            dropKey: const ValueKey('laneDone'),
                            onAccept: AppState.markDone,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppTokens.gap),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppSelect(
                          fieldKey: 'siteField',
                          label: t('field.site'),
                          value: _site,
                          options: sites,
                          onChanged: (value) => setState(() => _site = value),
                        ),
                        const SizedBox(height: AppTokens.gapSmall),
                        AppField(
                          fieldKey: 'noteField',
                          label: t('field.note'),
                          controller: _noteController,
                          textInputAction: TextInputAction.done,
                        ),
                        const SizedBox(height: AppTokens.gap),
                        AppButton(
                          key: const ValueKey('doneButton'),
                          label: t('action.markDone'),
                          iconName: 'done',
                          expand: true,
                          onPressed: done.isEmpty ? null : _onMarkDone,
                        ),
                        const SizedBox(height: AppTokens.gap),
                        if (_doneLine != null)
                          Container(
                            key: const ValueKey('doneLabel'),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: theme.colorScheme.primary.withValues(
                                alpha: 0.08,
                              ),
                              borderRadius: AppTokens.borderSmall,
                              border: Border.all(
                                color: theme.colorScheme.primary.withValues(
                                  alpha: 0.35,
                                ),
                              ),
                            ),
                            child: Text(
                              _doneLine!,
                              style: TextStyle(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          )
                        else
                          Text(
                            t('board.nothingDone'),
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

class _Lane extends StatelessWidget {
  const _Lane({
    required this.title,
    required this.count,
    required this.emptyHint,
    required this.jobs,
    required this.onAccept,
    this.dropKey,
    this.listKey,
    this.accented = false,
  });

  final String title;
  final int count;
  final String emptyHint;
  final List<Job> jobs;
  final ValueChanged<Job>? onAccept;
  final Key? dropKey;
  final Key? listKey;
  final bool accented;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final lane = AppCard(
      accented: accented,
      padding: EdgeInsets.zero,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 10),
            child: Row(
              children: [
                Text(
                  title.toUpperCase(),
                  style: TextStyle(
                    color: accented ? scheme.primary : scheme.onSurfaceVariant,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                    letterSpacing: 0.8,
                  ),
                ),
                const SizedBox(width: 8),
                AppChip(
                  label: '$count',
                  tone: accented ? AppChipTone.info : AppChipTone.neutral,
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: jobs.isEmpty
                ? Center(
                    child: Text(
                      emptyHint,
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 12,
                      ),
                    ),
                  )
                : KeyedSubtree(
                    key: listKey,
                    child: ListView.separated(
                      primary: false,
                      itemCount: jobs.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 14, endIndent: 14),
                      itemBuilder: (context, index) =>
                          JobRow(job: jobs[index], draggable: true),
                    ),
                  ),
          ),
        ],
      ),
    );

    if (onAccept == null) return lane;

    // Opaque hit target so an empty Done lane still accepts drops.
    return DragTarget<Job>(
      key: dropKey,
      hitTestBehavior: HitTestBehavior.opaque,
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onAccept!(details.data),
      builder: (context, candidate, rejected) {
        final hovering = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            borderRadius: AppTokens.border,
            border: Border.all(
              color: hovering ? scheme.primary : Colors.transparent,
              width: hovering ? 1.6 : 1,
            ),
          ),
          child: lane,
        );
      },
    );
  }
}

/// Job row shared by the board lanes and the dashboard list.
class JobRow extends StatelessWidget {
  const JobRow({
    super.key,
    required this.job,
    this.draggable = false,
    this.onDoubleTap,
    this.rowKeyPrefix,
  });

  final Job job;
  final bool draggable;
  final VoidCallback? onDoubleTap;

  /// Dashboard rows use a different prefix so board keys stay unique.
  final String? rowKeyPrefix;

  @override
  Widget build(BuildContext context) {
    final content = _RowBody(job: job, onDoubleTap: onDoubleTap);
    final key = rowKeyPrefix == null
        ? ValueKey(job.rowKey)
        : ValueKey('$rowKeyPrefix${job.id}');
    if (!draggable) return KeyedSubtree(key: key, child: content);

    // Material gives the row an opaque hit box: bare Text children only hit
    // glyphs, so ui.drag's center press could miss the LongPress recognizer.
    return LongPressDraggable<Job>(
      key: key,
      data: job,
      delay: const Duration(milliseconds: 250),
      hitTestBehavior: HitTestBehavior.opaque,
      feedback: Material(
        color: Theme.of(context).colorScheme.surface,
        elevation: 4,
        borderRadius: AppTokens.borderSmall,
        child: SizedBox(width: 220, child: content),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: content),
      child: content,
    );
  }
}

class _RowBody extends StatelessWidget {
  const _RowBody({required this.job, this.onDoubleTap});

  final Job job;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: AppState.starred,
      builder: (context, starred, _) {
        return Material(
          color: scheme.surface,
          child: InkWell(
            onTap: () => openJobDetail(job),
            onDoubleTap: onDoubleTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 50,
                    child: Text(
                      job.id.toUpperCase(),
                      style: TextStyle(
                        color: scheme.onSurfaceVariant,
                        fontSize: 10.5,
                        fontFamily: 'monospace',
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                job.title,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (starred.contains(job.id))
                              Padding(
                                padding: const EdgeInsets.only(left: 6),
                                child: Icon(
                                  AppIcons.byName('starFilled'),
                                  size: 14,
                                  color: scheme.primary,
                                ),
                              ),
                          ],
                        ),
                        Text(
                          job.subtitle,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (job.isOverdue)
                    AppChip(
                      label: t('dashboard.overdue'),
                      tone: AppChipTone.warning,
                      iconName: 'warning',
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
