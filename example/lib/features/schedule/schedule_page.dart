import 'package:flutter/material.dart';

import '../../app/app_state.dart';
import '../../data/job.dart';
import '../../design/design.dart';
import '../../l10n/app_strings.dart';

/// Visit scheduling. Built for Fanny's date interpolation: the day chips are
/// labelled with ISO dates, so a flow can tap `{"text": "$today+2d"}` and
/// type `$today+2d` / `$timestamp` into the form.
class SchedulePage extends StatefulWidget {
  const SchedulePage({super.key});

  @override
  State<SchedulePage> createState() => _SchedulePageState();
}

class _SchedulePageState extends State<SchedulePage> {
  final _dateController = TextEditingController();
  final _referenceController = TextEditingController();
  String _slot = visitSlots.first;

  @override
  void initState() {
    super.initState();
    AppState.resetTick.addListener(_onReset);
  }

  @override
  void dispose() {
    AppState.resetTick.removeListener(_onReset);
    _dateController.dispose();
    _referenceController.dispose();
    super.dispose();
  }

  void _onReset() {
    if (!mounted) return;
    setState(() {
      _dateController.clear();
      _referenceController.clear();
      _slot = visitSlots.first;
    });
  }

  void _book() {
    final date = _dateController.text.trim();
    if (date.isEmpty) return;
    final reference = _referenceController.text.trim();
    AppState.bookedVisit.value = [
      t('schedule.booked'),
      date,
      _slot,
      if (reference.isNotEmpty) reference,
    ].join(' · ');
  }

  static String isoDate(DateTime value) {
    final month = value.month.toString().padLeft(2, '0');
    final day = value.day.toString().padLeft(2, '0');
    return '${value.year}-$month-$day';
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final today = DateTime.now();
    return SingleChildScrollView(
      padding: AppTokens.pagePadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppSectionTitle(t('schedule.days')),
          SizedBox(
            height: 78,
            child: ListView.separated(
              key: const ValueKey('dayStrip'),
              scrollDirection: Axis.horizontal,
              itemCount: 8,
              separatorBuilder: (_, __) =>
                  const SizedBox(width: AppTokens.gapSmall),
              itemBuilder: (context, index) {
                final date = today.add(Duration(days: index));
                final iso = isoDate(date);
                final selected = _dateController.text.trim() == iso;
                return Material(
                  color: selected
                      ? theme.colorScheme.primary.withValues(alpha: 0.14)
                      : theme.colorScheme.surfaceContainerHighest,
                  shape: RoundedRectangleBorder(
                    borderRadius: AppTokens.borderSmall,
                  ),
                  child: InkWell(
                    key: ValueKey('day_$index'),
                    borderRadius: AppTokens.borderSmall,
                    onTap: () => setState(() => _dateController.text = iso),
                    child: Container(
                      width: 104,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 10,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            _weekday(date),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: selected
                                  ? theme.colorScheme.primary
                                  : theme.colorScheme.onSurfaceVariant,
                              fontWeight: FontWeight.w600,
                              fontFamily: 'monospace',
                            ),
                          ),
                          const SizedBox(height: 4),
                          // ISO text so `{"text": "$today+2d"}` matches.
                          Text(
                            iso,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: AppTokens.gap),
          ValueListenableBuilder<String?>(
            valueListenable: AppState.bookedVisit,
            builder: (context, booked, _) {
              if (booked == null) {
                return AppCard(
                  child: Text(
                    t('schedule.none'),
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                );
              }
              return AppCard(
                accented: true,
                child: Row(
                  children: [
                    Icon(
                      Icons.event_available_outlined,
                      size: 18,
                      color: theme.colorScheme.primary,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        booked,
                        key: const ValueKey('visitLabel'),
                        style: TextStyle(
                          color: theme.colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: AppTokens.gap),
          AppCard(
            title: t('schedule.title'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                AppField(
                  fieldKey: 'visitDateField',
                  label: t('field.visitDate'),
                  hint: 'YYYY-MM-DD',
                  controller: _dateController,
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: AppTokens.gapSmall),
                AppSelect(
                  fieldKey: 'visitSlotField',
                  label: t('field.slot'),
                  value: _slot,
                  options: visitSlots,
                  onChanged: (value) => setState(() => _slot = value),
                ),
                const SizedBox(height: AppTokens.gapSmall),
                AppField(
                  fieldKey: 'visitRefField',
                  label: t('field.reference'),
                  hint: 'FD-0000',
                  controller: _referenceController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _book(),
                ),
                const SizedBox(height: AppTokens.gap),
                AppButton(
                  key: const ValueKey('bookVisitButton'),
                  label: t('action.bookVisit'),
                  iconName: 'schedule',
                  expand: true,
                  onPressed: _book,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _weekday(DateTime date) {
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    return names[date.weekday - 1];
  }
}
