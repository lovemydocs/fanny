/// A job on the Field desk board.
class Job {
  const Job({
    required this.id,
    required this.title,
    required this.subtitle,
    this.dueInDays = 0,
    this.priority = JobPriority.normal,
  });

  final String id;
  final String title;
  final String subtitle;

  /// Negative means the job is already overdue.
  final int dueInDays;
  final JobPriority priority;

  bool get isOverdue => dueInDays < 0;

  /// `boiler` → `jobBoiler`, the `ValueKey` flows use to find the row.
  String get rowKey => 'job${id[0].toUpperCase()}${id.substring(1)}';

  DateTime dueDate(DateTime today) => today.add(Duration(days: dueInDays));
}

enum JobPriority { low, normal, high }

/// A message in the Inbox. Flows archive these with `repeat.whileVisible`.
class InboxMessage {
  const InboxMessage({
    required this.id,
    required this.title,
    required this.body,
  });

  final String id;
  final String title;
  final String body;
}

/// Everything the detail screen shows once the repository answers.
class JobDetail {
  const JobDetail({
    required this.job,
    required this.summary,
    required this.checklist,
    required this.parts,
    required this.history,
  });

  final Job job;
  final String summary;
  final List<String> checklist;
  final List<String> parts;
  final List<String> history;
}

const defaultJobs = <Job>[
  Job(id: 'pump', title: 'Pump check', subtitle: '2 Pier', dueInDays: 0),
  Job(id: 'wiring', title: 'Wiring', subtitle: 'Unit B', dueInDays: 1),
  Job(id: 'filter', title: 'Filter swap', subtitle: 'Bay 3', dueInDays: 2),
  Job(
    id: 'lock',
    title: 'Lockset',
    subtitle: '19 Grove',
    dueInDays: -1,
    priority: JobPriority.high,
  ),
  Job(
    id: 'boiler',
    title: 'Boiler',
    subtitle: '14 Oak St',
    priority: JobPriority.high,
  ),
  Job(id: 'gutters', title: 'Gutters', subtitle: '8 Mill Lane', dueInDays: 3),
  Job(
    id: 'panel',
    title: 'Panel label',
    subtitle: 'Shed',
    dueInDays: -2,
    priority: JobPriority.low,
  ),
  Job(id: 'valve', title: 'Valve seat', subtitle: 'Yard', dueInDays: 5),
];

const defaultInbox = <InboxMessage>[
  InboxMessage(
    id: 'parts',
    title: 'Parts delivery',
    body: 'Pump seal kit arrives at the depot tomorrow.',
  ),
  InboxMessage(
    id: 'sla',
    title: 'SLA warning',
    body: 'Lockset at 19 Grove is one day past its due date.',
  ),
  InboxMessage(
    id: 'assigned',
    title: 'New job assigned',
    body: 'Boiler at 14 Oak St was moved to your round.',
  ),
  InboxMessage(
    id: 'invoice',
    title: 'Invoice approved',
    body: 'Invoice 4471 for Mill Lane was approved by finance.',
  ),
];

const sites = <String>['Oak St', 'Mill Lane', 'Workshop'];

const visitSlots = <String>['Morning', 'Afternoon', 'Evening'];
