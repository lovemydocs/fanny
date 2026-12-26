import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../app/app_theme.dart';
import '../../data/job.dart';
import '../../data/jobs_repository.dart';
import '../../design/design.dart';
import '../../l10n/app_strings.dart';
import '../board/board_page.dart';

/// Overview screen: counters, sync state and the jobs for today.
///
/// `dashboard_metrics` reads `metricOpen` / `metricDone` / `metricOverdue`
/// and compares them with `app.metrics`; `guided_tour` audits the layout here.
class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});

  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  bool _syncing = false;
  String? _syncError;
  DateTime? _syncedAt;

  Future<void> _sync() async {
    setState(() {
      _syncing = true;
      _syncError = null;
    });
    try {
      await jobsRepository.sync();
      if (!mounted) return;
      setState(() {
        _syncing = false;
        _syncedAt = DateTime.now();
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _syncing = false;
        _syncError = '$error';
      });
    }
  }

  String get _syncLabel {
    if (_syncing) return t('dashboard.syncing');
    final error = _syncError;
    if (error != null) return '${t('dashboard.syncFailed')}: $error';
    final at = _syncedAt;
    if (at == null) return t('dashboard.synced');
    final time =
        '${at.hour.toString().padLeft(2, '0')}:'
        '${at.minute.toString().padLeft(2, '0')}';
    return '${t('dashboard.synced')} · $time';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateTime.now();
    return ValueListenableBuilder<List<Job>>(
      valueListenable: AppState.catalog,
      builder: (context, open, _) {
        return ValueListenableBuilder<List<Job>>(
          valueListenable: AppState.done,
          builder: (context, done, _) {
            final overdue = open.where((job) => job.isOverdue).length;
            return SingleChildScrollView(
              padding: AppTokens.pagePadding,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              t('dashboard.today'),
                              style: theme.textTheme.titleLarge,
                            ),
                            Text(
                              _isoDate(today),
                              key: const ValueKey('todayLabel'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),
                      AppButton(
                        key: const ValueKey('refreshButton'),
                        label: t('action.refresh'),
                        iconName: 'refresh',
                        variant: AppButtonVariant.secondary,
                        compact: true,
                        loading: _syncing,
                        onPressed: _syncing ? null : _sync,
                      ),
                    ],
                  ),
                  const SizedBox(height: AppTokens.gap),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final tiles = <Widget>[
                        AppMetricTile(
                          valueKey: 'metricOpen',
                          label: t('dashboard.open'),
                          value: '${open.length}',
                        ),
                        AppMetricTile(
                          valueKey: 'metricDone',
                          label: t('dashboard.done'),
                          value: '${done.length}',
                          accented: true,
                        ),
                        AppMetricTile(
                          valueKey: 'metricOverdue',
                          label: t('dashboard.overdue'),
                          value: '$overdue',
                          caption: overdue == 0
                              ? t('dashboard.onTrack')
                              : t('dashboard.needsAttention'),
                        ),
                      ];
                      if (constraints.maxWidth < 520) {
                        return Column(
                          children: [
                            for (final tile in tiles)
                              Padding(
                                padding: const EdgeInsets.only(
                                  bottom: AppTokens.gapSmall,
                                ),
                                child: tile,
                              ),
                          ],
                        );
                      }
                      // IntrinsicHeight: the page scrolls, so the Row has no
                      // bounded height and `stretch` alone would force an
                      // infinite height on the tiles.
                      return IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            for (var i = 0; i < tiles.length; i++) ...[
                              Expanded(child: tiles[i]),
                              if (i != tiles.length - 1)
                                const SizedBox(width: AppTokens.gapSmall),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: AppTokens.gap),
                  AppCard(
                    title: t('dashboard.sync'),
                    trailing: _syncing
                        ? const AppLoader(size: 14)
                        : AppChip(
                            label: _syncError == null
                                ? t('dashboard.synced')
                                : t('dashboard.syncFailed'),
                            tone: _syncError == null
                                ? AppChipTone.positive
                                : AppChipTone.warning,
                            iconName: _syncError == null ? 'done' : 'warning',
                          ),
                    child: Text(
                      _syncLabel,
                      key: const ValueKey('syncStatus'),
                      style: theme.textTheme.bodySmall,
                    ),
                  ),
                  const SizedBox(height: AppTokens.gap),
                  _WeekChart(open: open, done: done),
                  const SizedBox(height: AppTokens.gap),
                  AppSectionTitle(t('dashboard.recent')),
                  AppCard(
                    padding: EdgeInsets.zero,
                    child: open.isEmpty
                        ? AppEmptyState(title: t('board.empty'))
                        : Column(
                            children: [
                              for (final job in open.take(5)) ...[
                                JobRow(
                                  job: job,
                                  rowKeyPrefix: 'todayRow_',
                                  onDoubleTap: () => AppState.toggleStar(
                                    job.id,
                                  ),
                                ),
                                if (job != open.take(5).last)
                                  Divider(
                                    height: 1,
                                    color: theme.colorScheme.outlineVariant,
                                  ),
                              ],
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

  static String _isoDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }
}

/// Due-day bar chart computed from the live open jobs (plus done on today).
class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.open, required this.done});

  final List<Job> open;
  final List<Job> done;

  static List<int> _barsFor(List<Job> open, List<Job> done, DateTime today) {
    final day = DateTime(today.year, today.month, today.day);
    final start = day.subtract(Duration(days: day.weekday - 1));
    final bars = List<int>.filled(7, 0);
    void bucket(Job job, {bool asToday = false}) {
      final due = asToday ? day : job.dueDate(day);
      final dueDay = DateTime(due.year, due.month, due.day);
      final index = dueDay.difference(start).inDays;
      if (index >= 0 && index < 7) bars[index]++;
    }

    for (final job in open) {
      bucket(job);
    }
    // Done jobs land on today so the chart reflects board activity.
    for (final job in done) {
      bucket(job, asToday: true);
    }
    return bars;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final palette = AppPalette.of(context);
    final today = DateTime.now();
    final bars = _barsFor(open, done, today);
    final peak = bars.fold<int>(1, (a, b) => a > b ? a : b);
    final todayIndex = today.weekday - 1;
    return AppCard(
      title: t('dashboard.week'),
      child: SizedBox(
        height: 86,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < bars.length; i++)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      AnimatedContainer(
                        duration: AppTokens.motion,
                        height: bars[i] == 0 ? 3 : 60 * (bars[i] / peak),
                        decoration: BoxDecoration(
                          color: i == todayIndex
                              ? palette.accent
                              : scheme.primary.withValues(alpha: 0.22),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(4),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        const ['M', 'T', 'W', 'T', 'F', 'S', 'S'][i],
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: i == todayIndex
                              ? FontWeight.w700
                              : FontWeight.w500,
                          color: i == todayIndex
                              ? scheme.onSurface
                              : scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
