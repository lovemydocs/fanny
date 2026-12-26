import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fanny/fanny.dart';

const _flow = FlowDefinition(
  id: 'checkout_ui',
  name: 'Checkout',
  layer: FlowLayer.ui,
  steps: [
    FlowStep(id: 'open', name: 'Open the cart', action: 'ui.tap', params: {}),
    FlowStep(id: 'pay', name: 'Tap Checkout', action: 'ui.tap', params: {}),
  ],
);

/// A real 1x1 PNG: the panel renders the failure frame, so fake bytes
/// would blow up the image codec rather than the code under test.
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAE'
  'hQGAhKmMIQAAAABJRU5ErkJggg==',
);

final _failedRun = FlowRunnerState.error(
  flow: _flow,
  failedStepIndex: 1,
  errorMessage: 'payment screen never appeared',
  completedSteps: [
    const StepResult(rawResult: {}, extracted: {}),
    StepResult(
      rawResult: const {},
      extracted: const {},
      outcome: StepOutcome.failed,
      errorMessage: 'payment screen never appeared',
      beforeScreenshot: _png,
      screenshot: _png,
    ),
  ],
);

Future<void> _pumpPanel(WidgetTester tester) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: FlowExecutionPanel(flow: _flow, state: _failedRun),
      ),
    ),
  );
  await tester.pump();
}

void main() {
  setUp(() => UiFlowConfig.exportRunFile = null);
  tearDown(() => UiFlowConfig.exportRunFile = null);

  testWidgets('the panel header carries JUnit without any host wiring', (
    tester,
  ) async {
    await _pumpPanel(tester);

    expect(find.text('JUnit'), findsOneWidget);
    // No hook: the file export has nowhere to go, so it stays hidden.
    expect(find.text('Cucumber'), findsNothing);
  });

  testWidgets('JUnit copies to the clipboard from the panel', (tester) async {
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpPanel(tester);
    await tester.tap(find.text('JUnit'));
    await tester.pump();

    expect(copied, hasLength(1));
    expect(copied.single, contains('<testsuite'));
  });

  testWidgets('JSON run report copies from the panel', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpPanel(tester);
    await tester.tap(find.text('JSON'));
    await tester.pump();

    expect(copied, contains('"status": "error"'));
    expect(copied, contains('"flow"'));
  });

  testWidgets('with a hook, Cucumber exports the run from the panel', (
    tester,
  ) async {
    String? name;
    String? body;
    UiFlowConfig.exportRunFile = (fileName, bytes) async {
      name = fileName;
      body = utf8.decode(bytes);
    };

    await _pumpPanel(tester);

    final link = find.text('Cucumber');
    expect(link, findsOneWidget);

    await tester.tap(link);
    await tester.pumpAndSettle();

    expect(name, startsWith('fanny-checkout_ui-'));
    final lines = const LineSplitter().convert(body!);
    expect(
      (jsonDecode(lines.first) as Map<String, dynamic>).keys.single,
      'meta',
    );
    // The failure's two PNGs rode along.
    final attachments = lines
        .map((l) => jsonDecode(l) as Map<String, dynamic>)
        .where((e) => e.containsKey('attachment'));
    expect(attachments, hasLength(2));
  });

  testWidgets('narrow widths fold exports into an Export / Copy menu', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map)['text'] as String;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    await _pumpPanel(tester);

    expect(find.text('JUnit'), findsNothing);
    expect(find.text('JSON'), findsNothing);
    expect(find.byTooltip('Export / Copy'), findsOneWidget);
    expect(find.text('Copy'), findsOneWidget);
    expect(find.text('Run'), findsOneWidget);

    await tester.tap(find.byTooltip('Export / Copy'));
    await tester.pumpAndSettle();
    expect(find.text('JUnit'), findsOneWidget);

    await tester.tap(find.text('JUnit').last);
    await tester.pumpAndSettle();
    expect(copied, contains('<testsuite'));
  });
}
