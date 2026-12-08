import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

final _navigatorKey = GlobalKey<NavigatorState>();

const _ink = Color(0xFF0E1116);
const _paper = Color(0xFF1A2030);
const _card = Color(0xFF242B3D);
const _line = Color(0xFF343C52);
const _muted = Color(0xFF9AA3B5);
const _cream = Color(0xFFF4F1EA);
const _amber = Color(0xFFE8A838);

void main() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);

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

  UiDriver.registerWidgetType('AlertDialog', (widget) => widget is AlertDialog);
  UiDriver.dialogTypeNames.add('AlertDialog');
  UiDriver.registerWidgetType(
    'FilledButton',
    (widget) => widget is FilledButton,
  );
  UiDriver.registerWidgetType('TextButton', (widget) => widget is TextButton);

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

  final _ideas = <_Track>[
    const _Track(
      id: 'vinyl',
      title: 'Vinyl dust',
      subtitle: 'Warm opener',
      icon: Icons.album_rounded,
    ),
    const _Track(
      id: 'jazz',
      title: 'Late jazz',
      subtitle: 'Brass + night',
      icon: Icons.nightlife_rounded,
    ),
    const _Track(
      id: 'pulse',
      title: 'City pulse',
      subtitle: 'Percussive drop',
      icon: Icons.graphic_eq_rounded,
    ),
  ];

  final _setlist = <_Track>[];
  String? _liveLine;

  @override
  void dispose() {
    _noteController.dispose();
    super.dispose();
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
            'Publish “$headline” with ${_setlist.length} '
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
      setState(() => _liveLine = 'Live: $headline');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tonight’s set'),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute<void>(builder: (_) => const FlowRunnerPage()),
              );
            },
            child: const Text('Open flows'),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 40),
        children: [
          Text(
            'Drag a track into the setlist, then publish.',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: _muted),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 320,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: _Lane(
                    title: 'Ideas',
                    emptyHint: 'Empty shelf',
                    tracks: _ideas,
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
          // Push publish controls below the fold so scrollUntilVisible matters.
          const SizedBox(height: 420),
          Text(
            'Show note',
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              color: _cream,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const ValueKey('noteField'),
            controller: _noteController,
            decoration: const InputDecoration(labelText: 'Night title'),
            textInputAction: TextInputAction.done,
          ),
          const SizedBox(height: 16),
          FilledButton(
            key: const ValueKey('publishButton'),
            onPressed: _setlist.isEmpty ? null : _onPublish,
            child: const Text('Publish set'),
          ),
          const SizedBox(height: 20),
          if (_liveLine != null)
            Container(
              key: const ValueKey('liveLabel'),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                        fontSize: 16,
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
    this.accented = false,
  });

  final String title;
  final String emptyHint;
  final List<_Track> tracks;
  final ValueChanged<_Track>? onAccept;
  final Key? dropKey;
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
                : ListView.separated(
                    itemCount: tracks.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      return _TrackCard(track: tracks[index]);
                    },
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
