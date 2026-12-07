import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';

void main() {
  registerFannyUiHandlers(FlowHandlerRegistry.instance);
  runApp(const FannyExampleApp());
}

class FannyExampleApp extends StatelessWidget {
  const FannyExampleApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const MaterialApp(home: HomePage());
  }
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  var _done = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Fanny example')),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              onPressed: () => setState(() => _done = true),
              child: const Text('Hello'),
            ),
            const SizedBox(height: 16),
            Text(_done ? 'Done' : 'Waiting'),
            const SizedBox(height: 24),
            TextButton(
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
