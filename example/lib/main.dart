import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

final _navigatorKey = GlobalKey<NavigatorState>();

void main() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  FlowHandlerRegistry.instance.register('app.stamp', (params) async {
    final label = params['label']?.toString() ?? 'ok';
    return {
      'stamp': '$label-${DateTime.now().millisecondsSinceEpoch}',
      'label': label,
    };
  });

  UiDriver.registerWidgetType('AlertDialog', (widget) => widget is AlertDialog);
  UiDriver.dialogTypeNames.add('AlertDialog');
  UiDriver.registerWidgetType(
    'FilledButton',
    (widget) => widget is FilledButton,
  );
  UiDriver.registerWidgetType('TextButton', (widget) => widget is TextButton);

  UiFlowConfig.configure(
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
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
        useMaterial3: true,
      ),
      home: const HomePage(),
    );
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _nameController = TextEditingController();
  String? _savedName;

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _onSave() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Save profile?'),
          content: Text('Save "$name" as your display name?'),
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
      setState(() => _savedName = name);
    }
  }

  @override
  Widget build(BuildContext context) {
    final saved = _savedName;

    return Scaffold(
      appBar: AppBar(title: const Text('Fanny example')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Profile', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            TextField(
              key: const ValueKey('nameField'),
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'Display name',
                border: OutlineInputBorder(),
              ),
              textInputAction: TextInputAction.done,
            ),
            const SizedBox(height: 16),
            FilledButton(
              key: const ValueKey('saveButton'),
              onPressed: _onSave,
              child: const Text('Save'),
            ),
            const SizedBox(height: 24),
            if (saved != null)
              Text(
                'Saved: $saved',
                key: const ValueKey('savedLabel'),
                style: Theme.of(context).textTheme.titleMedium,
              )
            else
              Text(
                'Nothing saved yet',
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: Theme.of(context).colorScheme.outline,
                ),
              ),
            const Spacer(),
            OutlinedButton(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => const FlowRunnerPage(),
                  ),
                );
              },
              child: const Text('Open flows'),
            ),
          ],
        ),
      ),
    );
  }
}
