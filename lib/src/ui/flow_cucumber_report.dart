import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/models/step_outcome.dart';
import 'package:fanny/src/models/step_result.dart';

/// Cucumber Messages (NDJSON) for a run, with the evidence attached.
///
/// Unlike the clipboard reports, this one carries payloads. The `before` and
/// `after` screenshots of every failed or blocked step ride along as BASE64
/// `attachment` envelopes, and so do the calls each step made, as the `curl`
/// commands [FlowTraffic] captured — plain text, every step that made one,
/// because a request can be replayed and a screenshot cannot. Hand the file
/// to the Cucumber HTML Formatter to read both.
///
/// A flow has no Gherkin source, so one is synthesised: a feature per flow,
/// a single scenario, one step per [FlowStep]. `stepDefinitionIds` and
/// `stepMatchArgumentsLists` are left off — both are optional, and Fanny has
/// no step definitions to point at.
abstract final class FlowCucumberReport {
  /// Cucumber Messages schema version this output targets.
  static const protocolVersion = '35.0.0';

  /// Keep in step with `version:` in pubspec.yaml.
  ///
  /// It rides in the report's `meta.implementation.version`, which is how a
  /// reader knows what produced the file. `version_sync_test.dart` checks it.
  static const fannyVersion = '1.5.0';

  static const _mediaType = 'text/x.cucumber.gherkin+plain';
  static const _language = 'en';

  /// NDJSON for a single run, or null when nothing has run yet.
  static String? forRun(
    FlowDefinition flow,
    FlowRunnerState state, {
    DateTime? startedAt,
    int idSeed = 0,
  }) {
    if (state is FlowRunnerStateIdle) return null;
    return forBatch({flow: state}, startedAt: startedAt, idSeed: idSeed);
  }

  /// NDJSON for a Run All batch: one feature per flow in a single file.
  /// [elapsed] is the batch's wall-clock time, used to place the run on the
  /// clock when [startedAt] is omitted. Per-step timestamps still accumulate
  /// from step durations, so gaps between flows are not modelled.
  static String? forBatch(
    Map<FlowDefinition, FlowRunnerState> runs, {
    DateTime? startedAt,
    Duration? elapsed,
    int idSeed = 0,
  }) {
    final entries = [
      for (final entry in runs.entries)
        if (entry.value is! FlowRunnerStateIdle) entry,
    ];
    if (entries.isEmpty) return null;

    final ids = _IdFactory(idSeed);
    final lines = <String>[];

    var clock =
        (startedAt ?? DateTime.now().subtract(elapsed ?? _totalOf(entries)))
            .toUtc();

    lines.add(_encode({'meta': _meta()}));

    final documents = [
      for (final entry in entries)
        _FlowDocument.build(entry.key, entry.value, ids),
    ];
    for (final doc in documents) {
      lines
        ..add(_encode({'source': doc.source}))
        ..add(_encode({'gherkinDocument': doc.gherkinDocument}))
        ..add(_encode({'pickle': doc.pickle}));
    }

    final testRunStartedId = ids.next();
    lines.add(
      _encode({
        'testRunStarted': {
          'id': testRunStartedId,
          'timestamp': _timestamp(clock),
        },
      }),
    );

    var success = true;
    for (final doc in documents) {
      final completed = _completed(doc.state);
      final steps = doc.flow.steps;

      final testStepIds = [for (var i = 0; i < steps.length; i++) ids.next()];
      final testCaseId = ids.next();
      lines.add(
        _encode({
          'testCase': {
            'id': testCaseId,
            'pickleId': doc.pickleId,
            'testSteps': [
              for (var i = 0; i < steps.length; i++)
                {'id': testStepIds[i], 'pickleStepId': doc.pickleStepIds[i]},
            ],
            'testRunStartedId': testRunStartedId,
          },
        }),
      );

      final testCaseStartedId = ids.next();
      lines.add(
        _encode({
          'testCaseStarted': {
            'attempt': 0,
            'id': testCaseStartedId,
            'testCaseId': testCaseId,
            'timestamp': _timestamp(clock),
          },
        }),
      );

      for (var i = 0; i < steps.length; i++) {
        final result = i < completed.length ? completed[i] : null;
        lines.add(
          _encode({
            'testStepStarted': {
              'testCaseStartedId': testCaseStartedId,
              'testStepId': testStepIds[i],
              'timestamp': _timestamp(clock),
            },
          }),
        );

        if (result != null) {
          if (_isProblem(result)) success = false;
          for (final attachment in _attachments(
            step: steps[i],
            result: result,
            testCaseStartedId: testCaseStartedId,
            testStepId: testStepIds[i],
            at: clock,
          )) {
            lines.add(_encode({'attachment': attachment}));
          }
        }

        final duration = result?.duration ?? Duration.zero;
        clock = clock.add(duration);

        lines.add(
          _encode({
            'testStepFinished': {
              'testCaseStartedId': testCaseStartedId,
              'testStepId': testStepIds[i],
              'testStepResult': _stepResult(result, duration),
              'timestamp': _timestamp(clock),
            },
          }),
        );
      }

      lines.add(
        _encode({
          'testCaseFinished': {
            'testCaseStartedId': testCaseStartedId,
            'timestamp': _timestamp(clock),
            'willBeRetried': false,
          },
        }),
      );
    }

    lines.add(
      _encode({
        'testRunFinished': {
          'success': success,
          'timestamp': _timestamp(clock),
          'testRunStartedId': testRunStartedId,
        },
      }),
    );

    return '${lines.join('\n')}\n';
  }

  /// `fanny-<flow id>-20260216-154233.ndjson`
  static String fileNameFor(FlowDefinition flow, {DateTime? at}) =>
      'fanny-${_slug(flow.id)}-${_stamp(at ?? DateTime.now())}.ndjson';

  /// `fanny-run-all-20260216-154233.ndjson`
  static String batchFileName({DateTime? at}) =>
      'fanny-run-all-${_stamp(at ?? DateTime.now())}.ndjson';

  static Duration _totalOf(
    List<MapEntry<FlowDefinition, FlowRunnerState>> entries,
  ) {
    var total = Duration.zero;
    for (final entry in entries) {
      for (final step in _completed(entry.value)) {
        total += step.duration ?? Duration.zero;
      }
    }
    return total;
  }

  static Map<String, dynamic> _meta() => {
    'protocolVersion': protocolVersion,
    'implementation': {'name': 'Fanny', 'version': fannyVersion},
    'runtime': {'name': 'Flutter'},
    'os': {'name': _osName()},
    'cpu': {'name': 'unknown'},
  };

  static String _osName() {
    if (kIsWeb) return 'web';
    return switch (defaultTargetPlatform) {
      TargetPlatform.iOS => 'ios',
      TargetPlatform.android => 'android',
      TargetPlatform.macOS => 'macos',
      TargetPlatform.windows => 'windows',
      TargetPlatform.linux => 'linux',
      TargetPlatform.fuchsia => 'fuchsia',
    };
  }

  static Map<String, dynamic> _stepResult(
    StepResult? result,
    Duration duration,
  ) {
    final error = result?.errorMessage?.trim();
    final hasError = error != null && error.isNotEmpty;
    final status = switch (result?.outcome) {
      StepOutcome.success => 'PASSED',
      StepOutcome.flaky => 'PASSED',
      StepOutcome.failed => 'FAILED',
      StepOutcome.blocked => 'FAILED',
      StepOutcome.skipped => 'SKIPPED',
      null => 'SKIPPED',
    };
    final message = switch (result?.outcome) {
      StepOutcome.flaky =>
        hasError
            ? 'Passed after a retry. First attempt: $error'
            : 'Passed after a retry.',
      StepOutcome.failed => hasError ? error : 'failed',
      // Cucumber has no error status; JUnit's <error> has no twin here.
      StepOutcome.blocked => hasError ? 'blocked: $error' : 'blocked',
      _ => null,
    };
    return {
      'duration': _duration(duration),
      if (message != null) 'message': message,
      'status': status,
    };
  }

  static List<Map<String, dynamic>> _attachments({
    required FlowStep step,
    required StepResult result,
    required String testCaseStartedId,
    required String testStepId,
    required DateTime at,
  }) {
    final out = <Map<String, dynamic>>[];
    void add(Uint8List? bytes, String suffix) {
      if (bytes == null || bytes.isEmpty) return;
      out.add({
        'body': base64Encode(bytes),
        'contentEncoding': 'BASE64',
        'fileName': '${_slug(step.id)}-$suffix.png',
        'mediaType': 'image/png',
        'testCaseStartedId': testCaseStartedId,
        'testStepId': testStepId,
        'timestamp': _timestamp(at),
      });
    }

    // Screenshots ride along only for a step that broke: a filmstrip of a
    // whole passing run is megabytes nobody reads.
    if (_isProblem(result)) {
      add(result.beforeScreenshot, 'before');
      add(result.screenshot, 'after');
    }

    // The calls do ride along for every step. They are a few hundred bytes,
    // and the request that caused a failure is usually the thing a backend
    // developer asks for first -- as is the one before it that succeeded.
    if (result.curlCommands.isNotEmpty) {
      out.add({
        'body': result.curlCommands.join('\n\n'),
        'contentEncoding': 'IDENTITY',
        'fileName': '${_slug(step.id)}-requests.sh',
        'mediaType': 'text/plain',
        'testCaseStartedId': testCaseStartedId,
        'testStepId': testStepId,
        'timestamp': _timestamp(at),
      });
    }

    return out;
  }

  static bool _isProblem(StepResult result) =>
      result.outcome == StepOutcome.failed ||
      result.outcome == StepOutcome.blocked;

  static List<StepResult> _completed(FlowRunnerState state) {
    return switch (state) {
      FlowRunnerStateRunning(:final completedSteps) => completedSteps,
      FlowRunnerStateStepCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateFlowCompleted(:final completedSteps) => completedSteps,
      FlowRunnerStateError(:final completedSteps) => completedSteps,
      FlowRunnerStateIdle() => const [],
    };
  }

  static Map<String, int> _timestamp(DateTime at) {
    final micros = at.toUtc().microsecondsSinceEpoch;
    return {
      'seconds': micros ~/ Duration.microsecondsPerSecond,
      'nanos': (micros % Duration.microsecondsPerSecond) * 1000,
    };
  }

  static Map<String, int> _duration(Duration duration) => {
    'seconds': duration.inSeconds,
    'nanos': (duration.inMicroseconds % Duration.microsecondsPerSecond) * 1000,
  };

  static String _encode(Map<String, dynamic> envelope) => jsonEncode(envelope);

  static String _slug(String value) {
    final slug = value.replaceAll(RegExp(r'[^A-Za-z0-9._-]+'), '-');
    return slug.isEmpty ? 'flow' : slug;
  }

  static String _stamp(DateTime at) {
    String two(int value) => value.toString().padLeft(2, '0');
    return '${at.year}${two(at.month)}${two(at.day)}'
        '-${two(at.hour)}${two(at.minute)}${two(at.second)}';
  }
}

/// Synthetic Gherkin for one flow: source text, AST and pickle in one pass,
/// so every `Location.line` points at the line it describes in [source].
final class _FlowDocument {
  _FlowDocument({
    required this.flow,
    required this.state,
    required this.pickleId,
    required this.pickleStepIds,
    required this.source,
    required this.gherkinDocument,
    required this.pickle,
  });

  final FlowDefinition flow;
  final FlowRunnerState state;
  final String pickleId;
  final List<String> pickleStepIds;
  final Map<String, dynamic> source;
  final Map<String, dynamic> gherkinDocument;
  final Map<String, dynamic> pickle;

  static _FlowDocument build(
    FlowDefinition flow,
    FlowRunnerState state,
    _IdFactory ids,
  ) {
    final uri = 'fanny/${FlowCucumberReport._slug(flow.id)}.feature';
    final name = flow.name.isEmpty ? flow.id : flow.name;

    final text = StringBuffer();
    var cursor = 0;
    int write(String content) {
      text.writeln(content);
      return ++cursor;
    }

    final featureLine = write('Feature: $name');

    final descriptionLines = <String>[];
    final description = flow.description.trim();
    if (description.isNotEmpty) {
      for (final raw in const LineSplitter().convert(description)) {
        final trimmed = raw.trim();
        final line = trimmed.isEmpty ? '' : '  $trimmed';
        descriptionLines.add(line);
        write(line);
      }
    }

    write('');
    final scenarioLine = write('  Scenario: $name');

    final scenarioId = ids.next();
    final astSteps = <Map<String, dynamic>>[];
    final pickleSteps = <Map<String, dynamic>>[];
    final pickleStepIds = <String>[];

    for (var i = 0; i < flow.steps.length; i++) {
      final step = flow.steps[i];
      final stepText = step.name.isEmpty ? step.id : step.name;
      final keywordType = _keywordType(step, i);
      final keyword = switch (keywordType) {
        'Context' => 'Given ',
        'Outcome' => 'Then ',
        _ => 'When ',
      };
      final stepLine = write('    $keyword$stepText');

      final astId = ids.next();
      astSteps.add({
        'location': {'line': stepLine, 'column': 5},
        'keyword': keyword,
        'keywordType': keywordType,
        'text': stepText,
        'id': astId,
      });

      final pickleStepId = ids.next();
      pickleStepIds.add(pickleStepId);
      pickleSteps.add({
        'astNodeIds': [astId],
        'id': pickleStepId,
        'type': keywordType,
        'text': stepText,
      });
    }

    final pickleId = ids.next();

    return _FlowDocument(
      flow: flow,
      state: state,
      pickleId: pickleId,
      pickleStepIds: pickleStepIds,
      source: {
        'uri': uri,
        'data': text.toString(),
        'mediaType': FlowCucumberReport._mediaType,
      },
      gherkinDocument: {
        'uri': uri,
        'feature': {
          'location': {'line': featureLine, 'column': 1},
          'tags': <dynamic>[],
          'language': FlowCucumberReport._language,
          'keyword': 'Feature',
          'name': name,
          'description': descriptionLines.join('\n'),
          'children': [
            {
              'scenario': {
                'location': {'line': scenarioLine, 'column': 3},
                'tags': <dynamic>[],
                'keyword': 'Scenario',
                'name': name,
                'description': '',
                'steps': astSteps,
                'examples': <dynamic>[],
                'id': scenarioId,
              },
            },
          ],
        },
        'comments': <dynamic>[],
      },
      pickle: {
        'id': pickleId,
        'uri': uri,
        'name': name,
        'language': FlowCucumberReport._language,
        'steps': pickleSteps,
        'tags': <dynamic>[],
        'astNodeIds': [scenarioId],
      },
    );
  }

  /// First step sets the scene; waits and assertions read as outcomes.
  static String _keywordType(FlowStep step, int index) {
    if (index == 0) return 'Context';
    final action = step.action;
    if (action.startsWith('ui.waitFor') ||
        action.startsWith('ui.assert') ||
        action.startsWith('ui.audit') ||
        step.expect.isNotEmpty) {
      return 'Outcome';
    }
    return 'Action';
  }
}

final class _IdFactory {
  _IdFactory(this._next);

  int _next;

  String next() => '${_next++}';
}
