import 'dart:convert';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

import 'door_page.dart';
import 'login_page.dart';
import 'recording_client.dart';

final _navigatorKey = GlobalKey<NavigatorState>();

const _ink = Color(0xFF1A1A1A);
const _paper = Color(0xFFFFFFFF);
const _line = Color(0xFFE5E5E5);
const _muted = Color(0xFF737373);
const _inset = Color(0xFFF5F5F5);
const _radius = 4.0;

const _sites = <String>['Oak St', 'Mill Lane', 'Workshop'];

const _defaultJobs = <_Job>[
  _Job(id: 'pump', title: 'Pump check', subtitle: '2 Pier'),
  _Job(id: 'wiring', title: 'Wiring', subtitle: 'Unit B'),
  _Job(id: 'filter', title: 'Filter swap', subtitle: 'Bay 3'),
  _Job(id: 'lock', title: 'Lockset', subtitle: '19 Grove'),
  _Job(id: 'boiler', title: 'Boiler', subtitle: '14 Oak St'),
  _Job(id: 'gutters', title: 'Gutters', subtitle: '8 Mill Lane'),
  _Job(id: 'panel', title: 'Panel label', subtitle: 'Shed'),
  _Job(id: 'valve', title: 'Valve seat', subtitle: 'Yard'),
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
          primary: _ink,
          onPrimary: Colors.white,
          surface: _paper,
          onSurface: _ink,
          onSurfaceVariant: _muted,
          error: Color(0xFFB91C1C),
          surfaceContainerHighest: _inset,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _paper,
          foregroundColor: _ink,
          elevation: 0,
          scrolledUnderElevation: 0,
          titleTextStyle: TextStyle(
            color: _ink,
            fontSize: 16,
            fontWeight: FontWeight.w600,
          ),
        ),
        dividerTheme: const DividerThemeData(
          color: _line,
          thickness: 1,
          space: 1,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: false,
          isDense: true,
          labelStyle: const TextStyle(color: _muted, fontSize: 13),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_radius),
            borderSide: const BorderSide(color: _line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_radius),
            borderSide: const BorderSide(color: _line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(_radius),
            borderSide: const BorderSide(color: _ink),
          ),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(
            backgroundColor: _ink,
            foregroundColor: Colors.white,
            elevation: 0,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(_radius),
            ),
          ),
        ),
        textButtonTheme: TextButtonThemeData(
          style: TextButton.styleFrom(foregroundColor: _ink),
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
  const _Job({required this.id, required this.title, required this.subtitle});

  final String id;
  final String title;
  final String subtitle;
}

class DeskPage extends StatefulWidget {
  const DeskPage({super.key});

  @override
  State<DeskPage> createState() => _DeskPageState();
}

class _DeskPageState extends State<DeskPage> {
  final _noteController = TextEditingController();
  final _searchController = TextEditingController();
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
    // Fanny ui.enterText sets the controller; listen so Open refilters.
    _searchController.addListener(_onSearchText);
  }

  @override
  void dispose() {
    catalogStore.removeListener(_onCatalogChanged);
    boardResetTick.removeListener(_onBoardReset);
    _searchController.removeListener(_onSearchText);
    _noteController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchText() {
    if (!mounted) return;
    setState(() {});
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
      _searchController.clear();
    });
  }

  List<_Job> get _visibleOpen {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty) return _open;
    return _open.where((job) {
      return job.id.toLowerCase().contains(q) ||
          job.title.toLowerCase().contains(q) ||
          job.subtitle.toLowerCase().contains(q);
    }).toList();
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
    final visibleOpen = _visibleOpen;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Field desk'),
        actions: [
          TextButton(
            key: const ValueKey('siteButton'),
            onPressed: _openSite,
            child: const Text('Site'),
          ),
          const TextButton(onPressed: _openFlows, child: Text('Flows')),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              key: const ValueKey('searchField'),
              controller: _searchController,
              decoration: const InputDecoration(
                labelText: 'Search',
                hintText: 'Filter open jobs',
              ),
              textInputAction: TextInputAction.search,
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Lane(
                      title: 'Open',
                      count: visibleOpen.length,
                      emptyHint: 'No open jobs',
                      jobs: visibleOpen,
                      listKey: const ValueKey('laneOpen'),
                      onAccept: null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Lane(
                      title: 'Done',
                      count: _done.length,
                      emptyHint: 'Empty',
                      jobs: _done,
                      accented: true,
                      dropKey: const ValueKey('laneDone'),
                      onAccept: _moveToDone,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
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
            const SizedBox(height: 8),
            TextField(
              key: const ValueKey('noteField'),
              controller: _noteController,
              decoration: const InputDecoration(labelText: 'Note'),
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 10),
            FilledButton(
              key: const ValueKey('doneButton'),
              onPressed: _done.isEmpty ? null : _onMarkDone,
              child: const Text('Mark done'),
            ),
            const SizedBox(height: 10),
            if (_doneLine != null)
              Container(
                key: const ValueKey('doneLabel'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: _inset,
                  borderRadius: BorderRadius.circular(_radius),
                  border: Border.all(color: _line),
                ),
                child: Text(
                  _doneLine!,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              )
            else
              const Text(
                'Nothing marked done yet',
                style: TextStyle(color: _muted, fontSize: 12),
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
  final List<_Job> jobs;
  final ValueChanged<_Job>? onAccept;
  final Key? dropKey;
  final Key? listKey;
  final bool accented;

  @override
  Widget build(BuildContext context) {
    final lane = Material(
      color: _paper,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(_radius),
        side: BorderSide(color: accented ? _ink : _line),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: Row(
              children: [
                Text(
                  title,
                  style: TextStyle(
                    color: accented ? _ink : _muted,
                    fontWeight: FontWeight.w600,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  '$count',
                  style: const TextStyle(color: _muted, fontSize: 12),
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
                      style: const TextStyle(color: _muted, fontSize: 12),
                    ),
                  )
                : KeyedSubtree(
                    key: listKey,
                    child: ListView.separated(
                      primary: false,
                      itemCount: jobs.length,
                      separatorBuilder: (_, __) =>
                          const Divider(height: 1, indent: 12, endIndent: 12),
                      itemBuilder: (context, index) {
                        return _JobRow(job: jobs[index]);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );

    if (onAccept == null) return lane;

    // Opaque hit target so empty Done still accepts drops under the HUD.
    return DragTarget<_Job>(
      key: dropKey,
      hitTestBehavior: HitTestBehavior.opaque,
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onAccept!(details.data),
      builder: (context, candidate, rejected) {
        final hovering = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(_radius),
            border: Border.all(
              color: hovering ? _ink : Colors.transparent,
              width: hovering ? 1.5 : 1,
            ),
          ),
          child: lane,
        );
      },
    );
  }
}

class _JobRow extends StatelessWidget {
  const _JobRow({required this.job});

  final _Job job;

  Key get _key => ValueKey('job${_capitalize(job.id)}');

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return '${value[0].toUpperCase()}${value.substring(1)}';
  }

  Widget _row() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 52,
            child: Text(
              job.id.toUpperCase(),
              style: const TextStyle(
                color: _muted,
                fontSize: 11,
                fontFamily: 'monospace',
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  job.title,
                  style: const TextStyle(
                    color: _ink,
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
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
    );
  }

  @override
  Widget build(BuildContext context) {
    // Material gives the full row an opaque hit box. Bare Text children
    // only hit glyphs, so ui.drag's center press can miss LongPress.
    return LongPressDraggable<_Job>(
      key: _key,
      data: job,
      delay: const Duration(milliseconds: 250),
      hitTestBehavior: HitTestBehavior.opaque,
      feedback: Material(
        color: _paper,
        elevation: 2,
        borderRadius: BorderRadius.circular(_radius),
        child: SizedBox(
          width: 200,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border.all(color: _line),
              borderRadius: BorderRadius.circular(_radius),
            ),
            child: _row(),
          ),
        ),
      ),
      childWhenDragging: Opacity(
        opacity: 0.35,
        child: Material(color: _paper, child: _row()),
      ),
      child: Material(color: _paper, child: _row()),
    );
  }
}
