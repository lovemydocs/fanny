import 'dart:async';

import 'package:fanny/fanny.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Stopping a recording when the clipboard refuses the copy.
///
/// A browser without focus refuses it, which is where this came from: the
/// stop archived the catalog, failed the copy, and returned early — leaving
/// the recording armed with nothing left able to end it, so every later run
/// answered "Fanny is recording".
void main() {
  late List<MethodCall> platformCalls;

  setUp(() {
    platformCalls = [];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          platformCalls.add(call);
          if (call.method == 'Clipboard.setData') {
            throw PlatformException(code: 'not-allowed');
          }
          return null;
        });
    FlowRecordArchive.clear();
  });

  tearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    FlowRecordArchive.clear();
  });

  /// Arms a recording. Not awaited: starting one waits for frames, and in a
  /// test the frames only come from [WidgetTester.pump].
  Future<void> record(WidgetTester tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: Scaffold(body: Text('Home'))),
    );
    unawaited(
      UiFlowLauncher.startRecording(context: FannyService.overlayContext()!),
    );
    for (var i = 0; i < 20 && !FlowRecorder.isActive; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(FlowRecorder.isActive, isTrue, reason: 'the recorder is armed');
  }

  /// Same reason: a stop pumps the chip away and hands off to Fanny.
  Future<void> stop(WidgetTester tester, {bool copyToClipboard = true}) async {
    unawaited(UiFlowLauncher.stopRecording(copyToClipboard: copyToClipboard));
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a copy that fails keeps the chip, so Stop can retry', (
    tester,
  ) async {
    await record(tester);

    await stop(tester);

    expect(platformCalls.map((c) => c.method), contains('Clipboard.setData'));
    expect(UiFlowLauncher.isRecording, isTrue);
    expect(
      FlowRecordArchive.isEmpty,
      isFalse,
      reason: 'the catalog is archived before the copy is attempted',
    );

    // Leave nothing armed for the next test.
    await stop(tester, copyToClipboard: false);
  });

  testWidgets('copyToClipboard: false stops without touching the clipboard', (
    tester,
  ) async {
    await record(tester);

    await stop(tester, copyToClipboard: false);

    expect(
      platformCalls.map((c) => c.method),
      isNot(contains('Clipboard.setData')),
    );
    expect(UiFlowLauncher.isRecording, isFalse);
    expect(FlowRecorder.isActive, isFalse);
    expect(FlowRecordArchive.latest, contains('"flows"'));
  });

  testWidgets('and the service stop leaves nothing armed', (tester) async {
    await record(tester);

    Map<String, Object?>? body;
    unawaited(
      FannyService.handle('recording', const {
        'action': 'stop',
      }).then((answer) => body = answer),
    );
    for (var i = 0; i < 20 && body == null; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
    expect(body, isNotNull);

    expect(body!['ok'], isTrue);
    expect(body!['stopped'], isTrue);
    expect('${body!['catalog']}', contains('"flows"'));
    expect(UiFlowLauncher.isRecording, isFalse);
  });
}
