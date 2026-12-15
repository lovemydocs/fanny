import 'package:flutter/material.dart';

import '../../app/app_state.dart';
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
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              _isoDate(today),
                              key: const ValueKey('todayLabel'),
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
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
                          caption: t('board.open'),
                        ),
                        AppMetricTile(
                          valueKey: 'metricDone',
                          label: t('dashboard.done'),
                          value: '${done.length}',
                          caption: t('board.done'),
                          accented: true,
                        ),
                        AppMetricTile(
                          valueKey: 'metricOverdue',
                          label: t('dashboard.overdue'),
                          value: '$overdue',
                          caption: t('dashboard.week'),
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
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppTokens.gap),
                  _WeekChart(open: open.length, done: done.length),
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
                                  const Divider(height: 1),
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

/// Tiny bar chart. No dependencies: bars are sized containers.
class _WeekChart extends StatelessWidget {
  const _WeekChart({required this.open, required this.done});

  final int open;
  final int done;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bars = <int>[3, 5, 2, open, done, 1, 4];
    final peak = bars.reduce((a, b) => a > b ? a : b).clamp(1, 99);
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
                      Container(
                        height: 60 * (bars[i] / peak),
                        decoration: BoxDecoration(
                          color: i == 4
                              ? scheme.primary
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
                          color: scheme.onSurfaceVariant,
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
