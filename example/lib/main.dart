import 'dart:convert';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

import 'door_page.dart';
import 'recording_client.dart';

final _navigatorKey = GlobalKey<NavigatorState>();

const _ink = Color(0xFF0E1116);
const _paper = Color(0xFF1A2030);
const _card = Color(0xFF242B3D);
const _line = Color(0xFF343C52);
const _muted = Color(0xFF9AA3B5);
const _cream = Color(0xFFF4F1EA);
const _amber = Color(0xFFE8A838);

const _venues = <String>['Club', 'Hall', 'Rooftop'];

const _defaultCatalog = <_Track>[
  _Track(
    id: 'vinyl',
    title: 'Vinyl dust',
    subtitle: 'Warm opener',
    icon: Icons.album_rounded,
  ),
  _Track(
    id: 'jazz',
    title: 'Late jazz',
    subtitle: 'Brass + night',
    icon: Icons.nightlife_rounded,
  ),
  _Track(
    id: 'pulse',
    title: 'City pulse',
    subtitle: 'Percussive drop',
    icon: Icons.graphic_eq_rounded,
  ),
  _Track(
    id: 'neon',
    title: 'Neon alley',
    subtitle: 'Synth stroll',
    icon: Icons.lightbulb_outline_rounded,
  ),
  _Track(
    id: 'haze',
    title: 'Harbor haze',
    subtitle: 'Slow swell',
    icon: Icons.waves_rounded,
  ),
  _Track(
    id: 'groove',
    title: 'Basement groove',
    subtitle: 'Low-end swing',
    icon: Icons.speaker_rounded,
  ),
  _Track(
    id: 'chrome',
    title: 'Chrome skyline',
    subtitle: 'Glossy pads',
    icon: Icons.apartment_rounded,
  ),
  _Track(
    id: 'ember',
    title: 'Ember coda',
    subtitle: 'Soft closer',
    icon: Icons.local_fire_department_rounded,
  ),
];

/// Shared Ideas shelf. Network `app.loadCatalog` replaces this after a fetch.
final catalogStore = ValueNotifier<List<_Track>>(
  List<_Track>.of(_defaultCatalog),
);

/// Bumped by `app.resetBoard` so Home clears setlist / live state.
final boardResetTick = ValueNotifier<int>(0);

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
    return {'title': 'Blue note'};
  });
  FlowHandlerRegistry.instance.register('app.loadCatalog', (_) async {
    return _loadCatalog();
  });
  FlowHandlerRegistry.instance.register('app.http', exampleHttpCall);
  FlowHandlerRegistry.instance.register('app.resetBoard', (_) async {
    // Clear the board first, then refresh the catalog, so a catalog
    // listener cannot keep Ember/Vinyl filtered into Setlist.
    boardResetTick.value++;
    catalogStore.value = List<_Track>.of(_defaultCatalog);
    // Wait for HomePage setState to hit the tree. Duration.zero is not
    // enough: the next ui.scrollUntilVisible can still see tracks in
    // Setlist and report them as outside withinKey=laneIdeas.
    await WidgetsBinding.instance.endOfFrame;
    await WidgetsBinding.instance.endOfFrame;
    return {'status': 'ok', 'count': _defaultCatalog.length};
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
    final tracks = <_Track>[];
    for (var i = 0; i < products.length; i++) {
      final product = products[i] as Map<String, dynamic>;
      final title = product['title']?.toString() ?? 'Track ${i + 1}';
      final brand = product['brand']?.toString();
      final category = product['category']?.toString() ?? 'catalog';
      tracks.add(
        _Track(
          id: 'item${i + 1}',
          title: title,
          subtitle: brand == null || brand.isEmpty ? category : brand,
          icon: _iconForIndex(i),
        ),
      );
    }
    if (tracks.isEmpty) {
      throw StateError('Empty catalog');
    }
    catalogStore.value = List<_Track>.of(tracks);
    return _catalogResult(tracks, source: 'network');
  } catch (_) {
    final fallback = List<_Track>.of(_defaultCatalog);
    catalogStore.value = fallback;
    return _catalogResult(fallback, source: 'fallback');
  }
}

Map<String, dynamic> _catalogResult(
  List<_Track> tracks, {
  required String source,
}) {
  return {
    'count': tracks.length,
    'firstTitle': tracks.first.title,
    'source': source,
    'tracks': [
      for (final track in tracks)
        {'id': track.id, 'title': track.title, 'subtitle': track.subtitle},
    ],
  };
}

IconData _iconForIndex(int index) {
  const icons = <IconData>[
    Icons.album_rounded,
    Icons.nightlife_rounded,
    Icons.graphic_eq_rounded,
    Icons.lightbulb_outline_rounded,
    Icons.waves_rounded,
    Icons.speaker_rounded,
    Icons.apartment_rounded,
    Icons.local_fire_department_rounded,
  ];
  return icons[index % icons.length];
}

class FannyExampleApp extends StatelessWidget {
  const FannyExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      navigatorKey: _navigatorKey,
      title: 'Fanny example',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        scaffoldBackgroundColor: _ink,
        colorScheme: const ColorScheme.dark(
          primary: _amber,
          onPrimary: _ink,
          surface: _paper,
          onSurface: _cream,
        ),
        appBarTheme: const AppBarTheme(
          backgroundColor: _ink,
          foregroundColor: _cream,
          elevation: 0,
        ),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: _card,
          labelStyle: const TextStyle(color: _muted),
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _line),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _line),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(14),
            borderSide: const BorderSide(color: _amber, width: 1.5),
          ),
        ),
      ),
      home: const HomePage(),
    );
  }
}

class _Track {
  const _Track({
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

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _noteController = TextEditingController();
  late List<_Track> _ideas;
  final _setlist = <_Track>[];
  String _venue = _venues.first;
  String? _liveLine;

  @override
  void initState() {
    super.initState();
    _ideas = List<_Track>.of(catalogStore.value);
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
    final setIds = _setlist.map((t) => t.id).toSet();
    setState(() {
      _ideas = catalogStore.value
          .where((track) => !setIds.contains(track.id))
          .toList();
    });
  }

  void _onBoardReset() {
    if (!mounted) return;
    // Clear setlist before rebuilding ideas so a catalog notify in the
    // same turn cannot keep Ember/Vinyl filtered into the setlist lane.
    setState(() {
      _setlist.clear();
      _ideas = List<_Track>.of(catalogStore.value);
      _venue = _venues.first;
      _liveLine = null;
      _noteController.clear();
    });
  }

  void _moveToSetlist(_Track track) {
    setState(() {
      _ideas.removeWhere((t) => t.id == track.id);
      _setlist.removeWhere((t) => t.id == track.id);
      _setlist.add(track);
    });
  }

  Future<void> _onPublish() async {
    if (_setlist.isEmpty) return;
    final note = _noteController.text.trim();
    final headline = note.isEmpty ? _setlist.first.title : note;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          backgroundColor: _paper,
          title: const Text('Go live?'),
          content: Text(
            'Publish “$headline” at $_venue with ${_setlist.length} '
            'track${_setlist.length == 1 ? '' : 's'}?',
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
      setState(() => _liveLine = 'Live: $headline · $_venue');
    }
  }

  void _openFlows() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const FlowRunnerPage()),
    );
  }

  void _openDoor() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const DoorPage()),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tonight’s set'),
        actions: [
          TextButton(
            key: const ValueKey('doorButton'),
            onPressed: _openDoor,
            child: const Text('Door'),
          ),
          TextButton(
            onPressed: _openFlows,
            child: const Text('Open flows'),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Scroll Ideas, drag into Setlist, pick a room, then publish.',
              style: Theme.of(
                context,
              ).textTheme.bodyMedium?.copyWith(color: _muted),
            ),
            const SizedBox(height: 12),
            Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Lane(
                      title: 'Ideas',
                      emptyHint: 'Empty shelf',
                      tracks: _ideas,
                      listKey: const ValueKey('laneIdeas'),
                      onAccept: null,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _Lane(
                      title: 'Setlist',
                      emptyHint: 'Drop tracks here',
                      tracks: _setlist,
                      accented: true,
                      dropKey: const ValueKey('laneSetlist'),
                      onAccept: _moveToSetlist,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'Show note',
              style: Theme.of(context).textTheme.titleMedium?.copyWith(
                color: _cream,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 10),
            InputDecorator(
              decoration: const InputDecoration(labelText: 'Room'),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  key: const ValueKey('venueField'),
                  value: _venue,
                  isExpanded: true,
                  dropdownColor: _paper,
                  items: [
                    for (final venue in _venues)
                      DropdownMenuItem(value: venue, child: Text(venue)),
                  ],
                  onChanged: (value) {
                    if (value == null) return;
                    setState(() => _venue = value);
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const ValueKey('noteField'),
              controller: _noteController,
              decoration: const InputDecoration(labelText: 'Night title'),
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 12),
            FilledButton(
              key: const ValueKey('publishButton'),
              onPressed: _setlist.isEmpty ? null : _onPublish,
              child: const Text('Publish set'),
            ),
            const SizedBox(height: 12),
            if (_liveLine != null)
              Container(
                key: const ValueKey('liveLabel'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _amber.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: _amber.withValues(alpha: 0.45)),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.podcasts_rounded, color: _amber),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _liveLine!,
                        style: const TextStyle(
                          color: _cream,
                          fontWeight: FontWeight.w600,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ),
              )
            else
              Text(
                'Not live yet',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: _muted),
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
    required this.tracks,
    required this.onAccept,
    this.dropKey,
    this.listKey,
    this.accented = false,
  });

  final String title;
  final String emptyHint;
  final List<_Track> tracks;
  final ValueChanged<_Track>? onAccept;
  final Key? dropKey;
  final Key? listKey;
  final bool accented;

  @override
  Widget build(BuildContext context) {
    final lane = Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _paper,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: accented ? _amber.withValues(alpha: 0.35) : _line,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(
              color: accented ? _amber : _cream,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.4,
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: tracks.isEmpty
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
                      itemCount: tracks.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, index) {
                        return _TrackCard(track: tracks[index]);
                      },
                    ),
                  ),
          ),
        ],
      ),
    );

    if (onAccept == null) return lane;

    return DragTarget<_Track>(
      key: dropKey,
      onWillAcceptWithDetails: (_) => true,
      onAcceptWithDetails: (details) => onAccept!(details.data),
      builder: (context, candidate, rejected) {
        final hovering = candidate.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            boxShadow: hovering
                ? [
                    BoxShadow(
                      color: _amber.withValues(alpha: 0.25),
                      blurRadius: 18,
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

class _TrackCard extends StatelessWidget {
  const _TrackCard({required this.track});

  final _Track track;

  Key get _key => ValueKey('idea${_capitalize(track.id)}');

  static String _capitalize(String value) {
    if (value.isEmpty) return value;
    return '${value[0].toUpperCase()}${value.substring(1)}';
  }

  @override
  Widget build(BuildContext context) {
    final card = Material(
      color: _card,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Row(
          children: [
            Icon(track.icon, color: _amber, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    track.title,
                    style: const TextStyle(
                      color: _cream,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    track.subtitle,
                    style: const TextStyle(color: _muted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return LongPressDraggable<_Track>(
      key: _key,
      data: track,
      delay: const Duration(milliseconds: 250),
      feedback: Material(
        color: Colors.transparent,
        elevation: 8,
        borderRadius: BorderRadius.circular(14),
        child: SizedBox(width: 160, child: card),
      ),
      childWhenDragging: Opacity(opacity: 0.35, child: card),
      child: card,
    );
  }
}
