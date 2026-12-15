import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../data/job.dart';
import '../../data/jobs_repository.dart';
import '../../design/design.dart';
import '../../l10n/app_strings.dart';

/// Job detail with an async load, a checklist and tabs.
///
/// This is the screen `job_checklist` drives: it waits for the `AppLoader`
/// to go away (`loaderTest`), double taps / taps the star by `icon`, repeats
/// `nextStepButton` with `repeat.times`, then waits for `completeButton` with
/// `{"enabled": true}` before tapping it.
class JobDetailPage extends StatefulWidget {
  const JobDetailPage({super.key, required this.job});

  final Job job;

  @override
  State<JobDetailPage> createState() => _JobDetailPageState();
}

class _JobDetailPageState extends State<JobDetailPage> {
  JobDetail? _detail;
  String? _error;
  bool _loading = true;
  int _tab = 0;
  final _checked = <int>{};
  bool _completed = false;
  String? _ordered;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await jobsRepository.loadDetail(widget.job);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _loading = false;
      });
    }
  }

  void _checkNextStep() {
    final steps = _detail?.checklist.length ?? 0;
    for (var i = 0; i < steps; i++) {
      if (!_checked.contains(i)) {
        setState(() => _checked.add(i));
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.job;
    return ValueListenableBuilder<Set<String>>(
      valueListenable: AppState.starred,
      builder: (context, starred, _) {
        final isStarred = starred.contains(job.id);
        return Scaffold(
          appBar: AppBar(
            title: Text(job.title, key: const ValueKey('jobTitle')),
            actions: [
              AppIconButton(
                key: const ValueKey('starButton'),
                iconName: isStarred ? 'starFilled' : 'star',
                tooltip: t('action.star'),
                selected: isStarred,
                onPressed: () => AppState.toggleStar(job.id),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: _body(context),
        );
      },
    );
  }

  Widget _body(BuildContext context) {
    if (_loading) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: AppLoader(
            key: const ValueKey('jobLoader'),
            size: 22,
            label: t('job.loading'),
          ),
        ),
      );
    }

    final error = _error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppEmptyState(
                title: t('job.offline'),
                message: error,
                iconName: 'offline',
              ),
              const SizedBox(height: AppTokens.gap),
              Text(error, key: const ValueKey('jobError'), maxLines: 2),
              const SizedBox(height: AppTokens.gap),
              AppButton(
                key: const ValueKey('retryButton'),
                label: t('action.retry'),
                iconName: 'refresh',
                onPressed: _load,
              ),
            ],
          ),
        ),
      );
    }

    final detail = _detail!;
    return SingleChildScrollView(
      padding: AppTokens.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    AppChip(
                      label: detail.job.subtitle,
                      tone: AppChipTone.info,
                      iconName: 'site',
                    ),
                    const SizedBox(width: AppTokens.gapSmall),
                    if (_completed)
                      AppChip(
                        label: t('job.completed'),
                        tone: AppChipTone.positive,
                        iconName: 'done',
                      ),
                  ],
                ),
                const SizedBox(height: AppTokens.gapSmall),
                Text(detail.summary, key: const ValueKey('jobSummary')),
              ],
            ),
          ),
          const SizedBox(height: AppTokens.gap),
          _tabs(context),
          const SizedBox(height: AppTokens.gap),
          switch (_tab) {
            1 => _parts(detail),
            2 => _history(detail),
            _ => _overview(detail),
          },
          const SizedBox(height: AppTokens.gap),
          AppSectionTitle(t('job.photos')),
          SizedBox(
            height: 74,
            child: ListView.separated(
              key: const ValueKey('photoStrip'),
              scrollDirection: Axis.horizontal,
              itemCount: 8,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: AppTokens.gapSmall),
              itemBuilder: (context, index) => _photo(context, index + 1),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tabs(BuildContext context) {
    const keys = ['tabOverview', 'tabParts', 'tabHistory'];
    const labels = ['job.overview', 'job.parts', 'job.history'];
    return Row(
      children: [
        for (var i = 0; i < keys.length; i++) ...[
          AppButton(
            key: ValueKey(keys[i]),
            label: t(labels[i]),
            compact: true,
            variant: _tab == i
                ? AppButtonVariant.primary
                : AppButtonVariant.secondary,
            onPressed: () => setState(() => _tab = i),
          ),
          if (i != keys.length - 1) const SizedBox(width: AppTokens.gapSmall),
        ],
      ],
    );
  }

  Widget _overview(JobDetail detail) {
    final total = detail.checklist.length;
    final allChecked = _checked.length == total;
    return AppCard(
      title: t('job.checklist'),
      trailing: Text(
        '${_checked.length} / $total',
        key: const ValueKey('checklistProgress'),
        style: Theme.of(context).textTheme.bodySmall,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < total; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Icon(
                    _checked.contains(i)
                        ? Icons.check_circle
                        : Icons.radio_button_unchecked,
                    size: 18,
                    color: _checked.contains(i)
                        ? const Color(0xFF15803D)
                        : Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      detail.checklist[i],
                      key: ValueKey('checkItem_$i'),
                      style: TextStyle(
                        decoration: _checked.contains(i)
                            ? TextDecoration.lineThrough
                            : null,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          const SizedBox(height: AppTokens.gap),
          Row(
            children: [
              Expanded(
                child: AppButton(
                  key: const ValueKey('nextStepButton'),
                  label: 'Check next step',
                  variant: AppButtonVariant.secondary,
                  expand: true,
                  onPressed: allChecked ? null : _checkNextStep,
                ),
              ),
              const SizedBox(width: AppTokens.gapSmall),
              Expanded(
                child: AppButton(
                  key: const ValueKey('completeButton'),
                  label: t('action.complete'),
                  iconName: 'done',
                  expand: true,
                  onPressed: allChecked && !_completed
                      ? () => setState(() => _completed = true)
                      : null,
                ),
              ),
            ],
          ),
          if (_completed) ...[
            const SizedBox(height: AppTokens.gap),
            Text(
              t('job.completed'),
              key: const ValueKey('jobStatus'),
              style: const TextStyle(
                color: Color(0xFF15803D),
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _parts(JobDetail detail) {
    final ordered = _ordered;
    return AppCard(
      title: t('job.parts'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final part in detail.parts)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(part)),
                  // Three identical labels on purpose: a flow picks one with
                  // a nested finder (`below: {"text": "Seal kit 24mm"}`).
                  AppButton(
                    label: 'Order',
                    variant: AppButtonVariant.ghost,
                    compact: true,
                    onPressed: () => setState(() => _ordered = part),
                  ),
                ],
              ),
            ),
          if (ordered != null) ...[
            const SizedBox(height: AppTokens.gapSmall),
            Text(
              'Ordered: $ordered',
              key: const ValueKey('orderStatus'),
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _history(JobDetail detail) {
    return AppCard(
      title: t('job.history'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final entry in detail.history)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.primary,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(child: Text(entry)),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _photo(BuildContext context, int index) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: 96,
      decoration: BoxDecoration(
        color: scheme.primary.withValues(alpha: 0.08),
        borderRadius: AppTokens.borderSmall,
        border: Border.all(color: scheme.outlineVariant),
      ),
      alignment: Alignment.center,
      child: Text(
        'Photo $index',
        style: TextStyle(fontSize: 11, color: scheme.onSurfaceVariant),
      ),
    );
  }
}
