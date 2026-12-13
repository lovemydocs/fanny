import 'dart:convert';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

import 'door_page.dart';
import 'login_page.dart';
import 'recording_client.dart';

final _navigatorKey = GlobalKey<NavigatorState>();

const _slate = Color(0xFF2F3A45);
const _paper = Color(0xFFF7F8F9);
const _surface = Color(0xFFFFFFFF);
const _line = Color(0xFFD5DBE0);
const _muted = Color(0xFF5C6B78);

const _sites = <String>['Oak St', 'Mill Lane', 'Workshop'];

const _defaultJobs = <_Job>[
  _Job(
    id: 'pump',
    title: 'Pump check, 2 Pier',
    subtitle: 'Open · morning',
    icon: Icons.water_drop_outlined,
  ),
  _Job(
    id: 'wiring',
    title: 'Wiring, Unit B',
    subtitle: 'Open · electrical',
    icon: Icons.electrical_services_outlined,
  ),
  _Job(
    id: 'filter',
    title: 'Filter swap, Bay 3',
    subtitle: 'Open · HVAC',
    icon: Icons.air_outlined,
  ),
  _Job(
    id: 'lock',
    title: 'Lockset, 19 Grove',
    subtitle: 'Open · hardware',
    icon: Icons.lock_outline_rounded,
  ),
  _Job(
    id: 'boiler',
    title: 'Boiler, 14 Oak St',
    subtitle: 'Open · heat',
    icon: Icons.local_fire_department_outlined,
  ),
  _Job(
    id: 'gutters',
    title: 'Gutters, 8 Mill Lane',
    subtitle: 'Open · exterior',
    icon: Icons.roofing_outlined,
  ),
  _Job(
    id: 'panel',
    title: 'Panel label, Shed',
    subtitle: 'Open · labels',
    icon: Icons.dashboard_outlined,
  ),
  _Job(
    id: 'valve',
    title: 'Valve seat, Yard',
    subtitle: 'Open · plumbing',
    icon: Icons.plumbing_outlined,
  ),
];

/// Shared Open-lane jobs. Network `app.loadCatalog` replaces this after a fetch.
final catalogStore = ValueNotifier<List<_Job>>(List<_Job>.of(_defaultJobs));

/// Bumped by `app.resetBoard` so Desk clears Done / form state if still open.
final boardResetTick = ValueNotifier<int>(0);

/// When false, the root shows [LoginPage].
final signedIn = ValueNotifier<bool>(false);

void main() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  FlowTraffic.capture = exampleCurlCapture;

  FlowHandlerRegistry.instance.register('app.stamp', (params) async {
    final label = params['label']?.toString() ?? 'ok';
    return {
      'stamp': '$label-${DateTime.now().millisecondsSinceEpoch}',
      'label': label,
    };
  });
  FlowHandlerRegistry.instance.register('app.suggest', (params) async {
    return {'title': 'Boiler follow-up'};
  });
  FlowHandlerRegistry.instance.register('app.loadCatalog', (_) async {
    return _loadCatalog();
  });
  FlowHandlerRegistry.instance.register('app.http', exampleHttpCall);
  FlowHandlerRegistry.instance.register('app.resetBoard', (_) async {
    final nav = _navigatorKey.currentState;
    if (nav != null) {
      nav.popUntil((route) => route.isFirst);
    }
    // Sign out first so Login is the root for the next UI steps.
    signedIn.value = false;
    boardResetTick.value++;
    catalogStore.value = List<_Job>.of(_defaultJobs);
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    return {'status': 'ok', 'count': _defaultJobs.length};
  });

  UiDriver.registerWidgetType('AlertDialog', (widget) => widget is AlertDialog);
  UiDriver.dialogTypeNames.add('AlertDialog');
  UiDriver.registerWidgetType(
    'FilledButton',
    (widget) => widget is FilledButton,
  );
  UiDriver.registerWidgetType('TextButton', (widget) => widget is TextButton);
  UiDriver.dropdownButtonTest = (widget) => widget is DropdownButton;

  UiFlowConfig.configure(
    pace: UiFlowPace.follow,
    leaveRunnerShell: (context) async {
      final nav = _navigatorKey.currentState;
      if (nav != null && nav.canPop()) {
        nav.pop();
      }
    },
    reopenFannyFlow: (context) {
      _navigatorKey.currentState?.push(
        MaterialPageRoute<void>(builder: (_) => const FlowRunnerPage()),
      );
    },
  );

  runApp(const FannyExampleApp());
}

Future<Map<String, dynamic>> _loadCatalog() async {
  try {
    final response = await exampleHttp
        .get(Uri.parse('https://dummyjson.com/products?limit=8'))
        .timeout(const Duration(seconds: 8));
    if (response.statusCode != 200) {
      throw StateError('HTTP ${response.statusCode}');
    }
    final body = jsonDecode(response.body) as Map<String, dynamic>;
    final products = (body['products'] as List<dynamic>? ?? const []);
    final jobs = <_Job>[];
    for (var i = 0; i < products.length; i++) {
      final product = products[i] as Map<String, dynamic>;
      final title = product['title']?.toString() ?? 'Job ${i + 1}';
      final brand = product['brand']?.toString();
      final category = product['category']?.toString() ?? 'catalog';
      jobs.add(
        _Job(
          id: 'item${i + 1}',
          title: title,
          subtitle: brand == null || brand.isEmpty ? category : brand,
          icon: _iconForIndex(i),
        ),
      );
    }
    if (jobs.isEmpty) {
      throw StateError('Empty catalog');
    }
    catalogStore.value = List<_Job>.of(jobs);
    return _catalogResult(jobs, source: 'network');
  } catch (_) {
    final fallback = List<_Job>.of(_defaultJobs);
    catalogStore.value = fallback;
    return _catalogResult(fallback, source: 'fallback');
  }
}

Map<String, dynamic> _catalogResult(List<_Job> jobs, {required String source}) {
  return {
    'count': jobs.length,
    'firstTitle': jobs.first.title,
    'source': source,
    'tracks': [
      for (final job in jobs)
        {'id': job.id, 'title': job.title, 'subtitle': job.subtitle},
    ],
  };
}

IconData _iconForIndex(int index) {
  const icons = <IconData>[
    Icons.water_drop_outlined,
    Icons.electrical_services_outlined,
    Icons.air_outlined,
    Icons.lock_outline_rounded,
    Icons.local_fire_department_outlined,
    Icons.roofing_outlined,
    Icons.dashboard_outlined,
    Icons.plumbing_outlined,
  ];
  return icons[index % icons.length];
}

void _openFlows() {
  _navigatorKey.currentState?.push(
    MaterialPageRoute<void>(builder: (_) => const FlowRunnerPage()),
  );
}

class FannyExampleApp extends StatelessWidget {
  const FannyExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Field desk',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.light,
        scaffoldBackgroundColor: _paper,
        colorScheme: const ColorScheme.light(
          primary: _slate,
          onPrimary: Colors.white,
          surface: _surface,
          onSurface: _slate,
          onSurfaceVariant: _muted,
          error: Color(0xFFB3261E),
          surfaceContainerHighest: Color(0xFFEEF1F4),
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _paper,
          foregroundColor: _slate,
          elevation: 0,
          scrolledUnderElevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _surface,
          labelStyle: const TextStyle(color: _muted),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(8),
            borderSide: const BorderSide(color: _slate, width: 1.5),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _slate,
            foregroundColor: Colors.white,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8),
            ),
          ),
        ),
      ),
      home: ValueListenableBuilder<bool>(
        valueListenable: signedIn,
        builder: (context, isSignedIn, _) {
          if (!isSignedIn) {
            return LoginPage(
              onSignedIn: () => signedIn.value = true,
              onOpenFlows: _openFlows,
            );
          }
          return const DeskPage();
        },
      ),
    );
  }
}

class _Job {
  const _Job({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.icon,
  });

  final String id;
  final String title;
  final String subtitle;
  final IconData icon;
}

class DeskPage extends StatefulWidget {
  const DeskPage({super.key});

  @override
  State<DeskPage> createState() => _DeskPageState();
}

class _DeskPageState extends State<DeskPage> {
  final _noteController = TextEditingController();
  late List<_Job> _open;
  final _done = <_Job>[];
  String _site = _sites.first;
  String? _doneLine;

  @override
  void initState() {
    super.initState();
    _open = List<_Job>.of(catalogStore.value);
    catalogStore.addListener(_onCatalogChanged);
    boardResetTick.addListener(_onBoardReset);
  }

  @override
  void dispose() {
    catalogStore.removeListener(_onCatalogChanged);
    boardResetTick.removeListener(_onBoardReset);
    _noteController.dispose();
    super.dispose();
  }

  void _onCatalogChanged() {
    if (!mounted) return;
    final doneIds = _done.map((j) => j.id).toSet();
    setState(() {
      _open = catalogStore.value
          .where((job) => !doneIds.contains(job.id))
          .toList();
    });
  }

  void _onBoardReset() {
    if (!mounted) return;
    setState(() {
      _done.clear();
      _open = List<_Job>.of(catalogStore.value);
      _site = _sites.first;
      _doneLine = null;
      _noteController.clear();
    });
  }

  void _moveToDone(_Job job) {
    setState(() {
      _open.removeWhere((j) => j.id == job.id);
      _done.removeWhere((j) => j.id == job.id);
      _done.add(job);
    });
  }

  Future<void> _onMarkDone() async {
    if (_done.isEmpty) return;
    final note = _noteController.text.trim();
    final headline = note.isEmpty ? _done.first.title : note;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Mark done?'),
          content: Text(
            'Finish “$headline” at $_site with ${_done.length} '
            'job${_done.length == 1 ? '' : 's'}?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: const Text('Confirm'),
            ),
          ],
        );
      },
    );

    if (confirmed == true && mounted) {
      setState(() => _doneLine = 'Done: $headline · $_site');
    }
  }

  void _openSite() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (_) => const DoorPage()));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Field desk'),
        actions: [
          TextButton(
            key: const ValueKey('siteButton'),
            onPressed: _openSite,
            child: const Text('Site'),
          ),
          TextButton(onPressed: _openFlows, child: const Text('Open flows')),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Scroll Open, drag into Done, pick a site, then mark done.',
              style: theme.textTheme.bodyMedium?.copyWith(color: _muted),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Lane(
                      title: 'Open',
                      emptyHint: 'No open jobs',
                      jobs: _open,
                      listKey: const ValueKey('laneOpen'),
                      onAccept: null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Lane(
                      title: 'Done',
                      emptyHint: 'Drop jobs here',
                      jobs: _done,
                      accented: true,
                      dropKey: const ValueKey('laneDone'),
                      onAccept: _moveToDone,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Job note',
              style: theme.textTheme.titleMedium?.copyWith(
                color: _slate,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Site'),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: const ValueKey('siteField'),
                  value: _site,
                  isExpanded: true,
                  items: [
                    for (final site in _sites)
                      DropdownMenuItem(value: site, child: Text(site)),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _site = value);
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('noteField'),
              controller: _noteController,
              decoration: const InputDecoration(labelText: 'Note'),
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('doneButton'),
              onPressed: _done.isEmpty ? null : _onMarkDone,
              child: const Text('Mark done'),
            ),
            const SizedBox(height: 12),
            if (_doneLine != null)
              Container(
                key: const ValueKey('doneLabel'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _slate.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: _slate.withValues(alpha: 0.28)),
                ),
                child: Text(
                  _doneLine!,
                  style: const TextStyle(
                    color: _slate,
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              )
            else
              Text(
                'Nothing marked done yet',
                style: theme.textTheme.bodyMedium?.copyWith(color: _muted),
              ),
          ],
        ),
      ),
    );
  }
}

class _Lane extends StatelessWidget {
  const _Lane({
    required this.title,
    required this.emptyHint,
    required this.jobs,
    required this.onAccept,
    this.dropKey,
    this.listKey,
    this.accented = false,
  });

  final String title;
  final String emptyHint;
  final List<_Job> jobs;
  final ValueChanged<_Job>? onAccept;
  final Key? dropKey;
  final Key? listKey;
  final bool accented;

  @override
  Widget build(BuildContext context) {
    final lane = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: accented ? _slate.withValues(alpha: 0.45) : _line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              color: accented ? _slate : _muted,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: jobs.isEmpty
                ? Center(
                    child: Text(
                      emptyHint,
                      style: const TextStyle(color: _muted, fontSize: 13),
                    ),
                  )
                : KeyedSubtree(
                    key: listKey,
                    child: ListView.separated(
                      primary: false,
                      itemCount: jobs.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        return _JobCard(job: jobs[index]);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );

    if (onAccept == null) return lane;

    return DragTarget<_Job>(
      key: dropKey,
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onAccept!(details.data),
      builder: (context, candidate, rejected) {
        final hovering = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(8),
            boxShadow: hovering
                ? [
                    BoxShadow(
                      color: _slate.withValues(alpha: 0.18),
                      blurRadius: 12,
                    ),
                  ]
                : null,
          ),
          child: lane,
        );
      },
    );
  }
}

class _JobCard extends StatelessWidget {
  const _JobCard({required this.job});

  final _Job job;

  Key get _key => ValueKey('job${_capitalize(job.id)}');

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return '${value[0].toUpperCase()}${value.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: const Color(0xFFEEF1F4),
      borderRadius: BorderRadius.circular(8),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(job.icon, color: _slate, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    job.title,
                    style: const TextStyle(
                      color: _slate,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    job.subtitle,
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return LongPressDraggable<_Job>(
      key: _key,
      data: job,
      delay: const Duration(milliseconds: 250),
      feedback: Material(
        color: Colors.transparent,
        elevation: 6,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(width: 160, child: card),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }
}
