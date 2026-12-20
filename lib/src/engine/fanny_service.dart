import 'dart:async';
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/widgets.dart';

import 'package:fanny/src/cubit/flow_runner_state.dart';
import 'package:fanny/src/engine/flow_catalog.dart';
import 'package:fanny/src/engine/flow_catalog_lint.dart';
import 'package:fanny/src/engine/flow_catalog_loader.dart';
import 'package:fanny/src/engine/flow_catalog_paste.dart';
import 'package:fanny/src/engine/flow_handler_registry.dart';
import 'package:fanny/src/engine/flow_recorder.dart';
import 'package:fanny/src/engine/ui_driver.dart';
import 'package:fanny/src/models/flow_definition.dart';
import 'package:fanny/src/ui/flow_batch_report.dart';
import 'package:fanny/src/ui/flow_cucumber_report.dart';
import 'package:fanny/src/ui/flow_failure_report.dart';
import 'package:fanny/src/ui/flow_junit_report.dart';
import 'package:fanny/src/ui/flow_record_archive.dart';
import 'package:fanny/src/ui/flow_run_archive.dart';
import 'package:fanny/src/ui/flow_run_report.dart';
import 'package:fanny/src/ui/ui_flow_handoff.dart';
import 'package:fanny/src/ui/ui_flow_launcher.dart';

/// Fanny's request surface for a tool outside the app: a coding agent, a
/// script, an IDE.
///
/// [handle] is the whole protocol and knows nothing about transport — a method
/// name and string parameters in, a JSON map out.
/// [registerFannyServiceExtensions] publishes it on the Dart VM Service, which
/// is what an agent already reaches through the Dart MCP server, with nothing
/// else to install.
///
/// **There is no build-mode switch in here.** `dart:developer`'s
/// `registerExtension` has none either, so Fanny does not invent one: whether
/// this surface exists is the host's call, made by calling (or not calling)
/// [registerFannyServiceExtensions] — the same way the host decides whether to
/// show Fanny's page at all.
///
/// Be clear about what that does and does not buy. Registering works in every
/// build mode, debug, profile and release alike. Being *reachable* is a
/// different question, and it belongs to the build, not to this code: a build
/// that serves no VM Service — a store release build, or a compiled web
/// build served as files — has nothing listening however this was
/// registered. Web under `flutter run` is the other way round: the debug
/// compiler keeps the handlers and the run's debug service dispatches to
/// them, so `ext.fanny.*` answers there like anywhere else. Driving Fanny in
/// a build with nothing listening needs a second transport in front of
/// [handle], which is the one thing this surface was shaped to allow.
abstract final class FannyService {
  /// Every method name, without the [prefix].
  static const methods = <String>[
    'ping',
    'outline',
    'catalog',
    'step',
    'run',
    'runAll',
    'report',
    'close',
    'shot',
    'recording',
  ];

  /// Service extension prefix. `ext.` is required by `dart:developer`.
  static const prefix = 'ext.fanny.';

  /// Bumped when a response shape changes in a way a caller would notice.
  static const protocolVersion = 1;

  static bool _registered = false;
  static bool _catalogLoaded = false;

  /// True once [registerFannyServiceExtensions] has run in this isolate.
  static bool get isRegistered => _registered;

  /// Answers one request. [method] may carry the [prefix] or not.
  ///
  /// Never throws: a bad method, a bad parameter and a handler that failed all
  /// come back as `{'ok': false, 'error': …}`, because the caller is usually a
  /// model that reads the answer rather than a program that catches.
  static Future<Map<String, Object?>> handle(
    String method,
    Map<String, String> params,
  ) async {
    final name = method.startsWith(prefix)
        ? method.substring(prefix.length)
        : method;
    try {
      return switch (name) {
        'ping' => await _ping(),
        'outline' => _outline(),
        'catalog' => await _catalog(),
        'step' => await _step(params),
        'run' => await _run(params),
        'runAll' => await _runAll(params),
        'report' => _report(params),
        'close' => _close(),
        'shot' => await _shot(),
        'recording' => await _recording(params),
        _ => _fail('Unknown method "$method". Known: ${methods.join(', ')}.'),
      };
    } catch (error) {
      return _fail('$error');
    }
  }

  static Map<String, Object?> _fail(String error) => {
    'ok': false,
    'error': error,
  };

  /// Loads the catalog if nobody has yet.
  ///
  /// The runner page loads it when it opens, and a caller out here opens
  /// nothing — so without this, `run` answers "No flow" with the whole
  /// catalog sitting unread in the asset bundle. Loading once is enough: the
  /// page republishes its own, and `run` with a pasted `json` merges over
  /// whatever is loaded.
  static Future<void> _ensureCatalog() async {
    if (_catalogLoaded || FlowCatalog.all.isNotEmpty) return;
    _catalogLoaded = true;
    try {
      await FlowCatalogLoader.load();
    } catch (error) {
      // An unreadable bundle is reported by the call that needed a flow, in
      // the same shape as any other failure. A ping still answers.
      _catalogLoaded = false;
      debugPrint('Fanny: the flow catalog could not be loaded: $error');
    }
  }

  /// Waits for a launch to fail or to be visibly under way, whichever comes
  /// first, and returns the error if it failed.
  ///
  /// A run takes minutes, so a service call cannot await it — but answering
  /// `started: true` for a launch that threw is worse than waiting: the
  /// caller then polls for a run that will never finish. [started] is what
  /// settles it, and it has to be something the launch sets *last*: a flag it
  /// raises before its first await is still raised while it fails.
  static Future<Object?> _startFailure(
    Future<void> future,
    bool Function() started,
  ) async {
    Object? failure;
    unawaited(future.catchError((Object error) => failure = error));
    for (var i = 0; i < 40; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      if (failure != null) return failure;
      if (started()) return null;
    }
    return failure ??
        StateError('it was still not under way two seconds later');
  }

  /// Handshake: what this app can do right now, so a caller can decide
  /// whether to drive it or fall back to writing JSON blind.
  static Map<String, Object?> _actionSpecs() {
    final specs = FlowHandlerRegistry.instance.specs;
    final names = specs.keys.toList()..sort();
    return {
      for (final name in names)
        name: {
          if (specs[name]!.description.isNotEmpty)
            'description': specs[name]!.description,
          'requiredParams': specs[name]!.requiredParams.toList()..sort(),
          if (specs[name]!.optionalParams.isNotEmpty)
            'optionalParams': specs[name]!.optionalParams.toList()..sort(),
          if (specs[name]!.returns.isNotEmpty)
            'returns': specs[name]!.returns.toList()..sort(),
        },
    };
  }

  static Future<Map<String, Object?>> _ping() async {
    await _ensureCatalog();
    return {
      'ok': true,
      'protocol': protocolVersion,
      'methods': methods,
      'flows': FlowCatalog.all.length,
      'actions': (FlowHandlerRegistry.instance.registeredActions.toList()
        ..sort()),
      // What a host action takes, for the actions whose host said so. A
      // model writing a flow has to guess this otherwise.
      'actionSpecs': _actionSpecs(),
      'isRunning': UiFlowLauncher.isActive,
      'isRecording': UiFlowLauncher.isRecording,
      'hasRun': !FlowRunArchive.isEmpty,
      'hasRecording': !FlowRecordArchive.isEmpty,
    };
  }

  /// The live screen as finder-ready rows — the same ones **Copy screen
  /// outline** puts on the clipboard, and the answer to "what is actually on
  /// screen" that no amount of reading the source gives.
  static Map<String, Object?> _outline() {
    final lines = UiDriver.screenOutlineLines();
    return {'ok': true, 'count': lines.length, 'lines': lines};
  }

  static Future<Map<String, Object?>> _catalog() async {
    await _ensureCatalog();
    return {
      'ok': true,
      'flows': [
        for (final flow in FlowCatalog.all)
          {
            'id': flow.id,
            'name': flow.name,
            if (flow.description.isNotEmpty) 'description': flow.description,
            'domain': flow.domain,
            'layer': flow.layer,
            'hidden': flow.hidden,
            'mutates': flow.mutates,
            'excludeFromRunAll': flow.excludeFromRunAll,
            'steps': flow.steps.length,
            'actions': {for (final step in flow.steps) step.action}.toList(),
          },
      ],
      if (FlowCatalog.unknownActions.isNotEmpty)
        'unknownActions': FlowCatalog.unknownActions,
    };
  }

  /// Runs one action against the live tree, with no flow and no HUD.
  ///
  /// This is how a finder gets tried for the price of one call instead of a
  /// whole run. Parameters are passed to the handler as they are: `$vars`,
  /// `$params` and `$today` are a flow's business and are not interpolated
  /// here.
  static Future<Map<String, Object?>> _step(Map<String, String> params) async {
    final action = params['action']?.trim();
    if (action == null || action.isEmpty) {
      return _fail('step needs an "action", for example ui.tap.');
    }
    final registry = FlowHandlerRegistry.instance;
    if (!registry.isRegistered(action)) {
      final known = registry.registeredActions.toList()..sort();
      return _fail(
        'No handler for "$action". Registered: ${known.join(', ')}.',
      );
    }

    final raw = params['params'];
    var stepParams = <String, dynamic>{};
    if (raw != null && raw.trim().isNotEmpty) {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) {
        return _fail(
          '"params" must be a JSON object, got ${decoded.runtimeType}.',
        );
      }
      stepParams = Map<String, dynamic>.from(decoded);
    }

    // A finder written next to "action" instead of inside "params" is the
    // natural mistake, and left alone it costs fifteen seconds of waiting for
    // an unspecified target before a timeout nobody can read.
    if (stepParams.isEmpty) {
      final stray =
          params.keys
              .where((k) => k != 'action' && k != 'params' && k != 'isolateId')
              .toList()
            ..sort();
      if (stray.isNotEmpty) {
        return _fail(
          'step takes the finder inside "params", as JSON: '
          'params={"key":"emailField"}. Passed next to "action" and so '
          'ignored: ${stray.join(', ')}.',
        );
      }
    }

    try {
      // One action on its own is still a step: it must not report what the
      // last one found as the candidates it saw.
      if (action.startsWith('ui.')) UiDriver.beginStep();
      final result = await registry.get(action)(stepParams);
      return {'ok': true, 'action': action, 'result': result};
    } catch (error) {
      // A step that misses is an answer, not a crash: the candidates Fanny saw
      // are what fixes the next attempt.
      return {
        'ok': false,
        'action': action,
        'error': '$error',
        'outline': UiDriver.screenOutlineLines(),
      };
    }
  }

  /// Starts a flow with the HUD over the live app, then returns.
  ///
  /// It does not wait for the run: a service call that blocks for minutes
  /// times out on the other side. Poll `ping` for `isRunning`, then collect
  /// the result with `report`.
  static Future<Map<String, Object?>> _run(Map<String, String> params) async {
    if (UiFlowLauncher.isActive) {
      return _fail('A flow is already running. Wait for ping.isRunning.');
    }
    if (UiFlowLauncher.isRecording) {
      return _fail('Fanny is recording. Stop the recording first.');
    }

    await _ensureCatalog();

    final resolved = _resolveFlow(params);
    switch (resolved) {
      case _FlowError(:final error, :final issues):
        return {
          ..._fail(error),
          if (issues.isNotEmpty)
            'lint': [for (final issue in issues) issue.toJson()],
        };
      case _FlowOk(:final flow, :final issues):
        final confirmed = params['confirm'] == 'true';
        if (!confirmed && (flow.mutates || flow.excludeFromRunAll)) {
          return _fail(
            'Flow "${flow.id}" is marked '
            '${flow.mutates ? 'mutates' : 'excludeFromRunAll'}: it changes '
            'state a person may care about. Pass confirm=true to run it.',
          );
        }

        final context = _overlayContext();
        if (context == null) {
          return _fail(
            'No Overlay in the widget tree yet. Open the app past its first '
            'frame and try again.',
          );
        }

        // The lint sees the await above and cannot see that the context
        // comes from after it: _overlayContext walks the live tree on every
        // call and returns only a mounted one.
        // ignore: use_build_context_synchronously
        final launched = UiFlowLauncher.launch(context: context, flow: flow);
        final failure = await _startFailure(
          launched,
          () => UiFlowLauncher.isActive,
        );
        if (failure != null) {
          return _fail('Flow "${flow.id}" did not start: $failure');
        }
        return {
          'ok': true,
          'started': true,
          'flowId': flow.id,
          'steps': flow.steps.length,
          // toJson, not the objects: this map is jsonEncoded by the
          // extension, and a FlowLintIssue is not encodable on its own.
          if (issues.isNotEmpty)
            'lint': [for (final issue in issues) issue.toJson()],
          'collectWith': '${prefix}report',
        };
    }
  }

  /// Runs the catalog the way the HUD's **Run All** button does, then
  /// returns.
  ///
  /// Same set the button offers — every flow that is neither `hidden` nor
  /// `excludeFromRunAll` — and the same launcher, so each flow starts from
  /// Home with the HUD over the app. `only=a,b,c` runs those ids instead, in
  /// that order, including ones the default set leaves out: a caller that
  /// names a flow has already decided.
  ///
  /// Like [_run] it does not wait: a batch is minutes, not seconds. Poll
  /// `report` with `format=batch`, which says how many flows are done and
  /// what has failed so far, and stays `running` between two flows —
  /// `ping.isRunning` cannot, and a per-flow report flips to `completed` once
  /// per flow.
  static Future<Map<String, Object?>> _runAll(
    Map<String, String> params,
  ) async {
    if (UiFlowLauncher.isActive) {
      return _fail(
        'A flow is already running. Wait for the batch report to leave '
        'status=running, then ${prefix}close.',
      );
    }
    if (UiFlowLauncher.isRecording) {
      return _fail('Fanny is recording. Stop the recording first.');
    }

    await _ensureCatalog();
    if (FlowCatalog.all.isEmpty) {
      return _fail('The flow catalog is empty, so there is nothing to run.');
    }

    final only = (params['only'] ?? '')
        .split(',')
        .map((id) => id.trim())
        .where((id) => id.isNotEmpty)
        .toList();

    final List<FlowDefinition> flows;
    if (only.isEmpty) {
      flows = [
        for (final flow in FlowCatalog.all)
          if (!flow.hidden && !flow.excludeFromRunAll) flow,
      ];
      if (flows.isEmpty) {
        return _fail(
          'Every flow in the catalog is hidden or excludeFromRunAll. Name the '
          'ones to run with only=a,b,c.',
        );
      }
    } else {
      final resolved = <FlowDefinition>[];
      final missing = <String>[];
      for (final id in only) {
        final flow = FlowCatalog.byId(id);
        if (flow == null) {
          missing.add(id);
        } else {
          resolved.add(flow);
        }
      }
      if (missing.isNotEmpty) {
        final known = FlowCatalog.all.map((f) => f.id).toList()..sort();
        return _fail(
          'No flow ${missing.map((id) => '"$id"').join(', ')}. '
          'Loaded: ${known.join(', ')}.',
        );
      }
      flows = resolved;
    }

    // Run All behind the button has a person pressing it. Out here it does
    // not, so a flow that says it changes state a person cares about needs
    // the same confirm `run` asks for.
    final mutating = [
      for (final flow in flows)
        if (flow.mutates) flow.id,
    ];
    if (mutating.isNotEmpty && params['confirm'] != 'true') {
      return _fail(
        'This set includes flows marked mutates: ${mutating.join(', ')}. They '
        'change state a person may care about. Pass confirm=true to run them, '
        'or name a set with only=a,b,c.',
      );
    }

    final context = _overlayContext();
    if (context == null) {
      return _fail(
        'No Overlay in the widget tree yet. Open the app past its first '
        'frame and try again.',
      );
    }

    // The lint sees the await above and cannot see that the context comes
    // from after it: _overlayContext walks the live tree on every call.
    // ignore: use_build_context_synchronously
    final launched = UiFlowLauncher.launchBatch(context: context, flows: flows);
    final failure = await _startFailure(
      launched,
      () => UiFlowLauncher.isActive,
    );
    if (failure != null) {
      return _fail('The batch did not start: $failure');
    }
    return {
      'ok': true,
      'started': true,
      'count': flows.length,
      'flowIds': [for (final flow in flows) flow.id],
      'steps': flows.fold<int>(0, (total, flow) => total + flow.steps.length),
      'collectWith': '${prefix}report format=batch',
    };
  }

  /// A flow from `flowId`, or from a `json` catalog the caller passes in.
  ///
  /// A pasted catalog goes through the same parse and lint as the HUD's
  /// **Paste**, so a mistake comes back here instead of at run time, and its
  /// flows join the catalog for this session the way a host catalog does: a
  /// matching id replaces the asset copy.
  static _FlowResult _resolveFlow(Map<String, String> params) {
    final json = params['json'];
    final flowId = params['flowId']?.trim();

    if (json != null && json.trim().isNotEmpty) {
      final parsed = FlowCatalogPaste.parse(
        json,
        knownFlowIds: {for (final flow in FlowCatalog.all) flow.id},
        hostActions: FlowHandlerRegistry.instance.registeredActions,
      );
      switch (parsed) {
        case FlowCatalogPasteError(:final message):
          return _FlowError(message);
        case FlowCatalogPasteOk(:final flows, :final issues):
          final errors = issues
              .where((i) => i.severity == FlowLintSeverity.error)
              .toList();
          if (errors.isNotEmpty) {
            return _FlowError(
              'The catalog does not lint: '
              '${errors.map((i) => '${i.path}: ${i.message}').join(' | ')}',
              issues: errors,
            );
          }
          final byId = {for (final flow in FlowCatalog.all) flow.id: flow};
          for (final flow in flows) {
            byId[flow.id] = flow;
          }
          FlowCatalog.replace(byId.values.toList());

          final wanted = flowId == null || flowId.isEmpty
              ? flows.where((f) => !f.hidden).firstOrNull ?? flows.first
              : flows.where((f) => f.id == flowId).firstOrNull;
          if (wanted == null) {
            return _FlowError(
              'The catalog has no flow "$flowId". It defines: '
              '${flows.map((f) => f.id).join(', ')}.',
            );
          }
          return _FlowOk(wanted, issues);
      }
    }

    if (flowId == null || flowId.isEmpty) {
      return const _FlowError('run needs a "flowId" or a "json" catalog.');
    }
    final flow = FlowCatalog.byId(flowId);
    if (flow == null) {
      final known = FlowCatalog.all.map((f) => f.id).toList()..sort();
      return _FlowError('No flow "$flowId". Loaded: ${known.join(', ')}.');
    }
    return _FlowOk(flow, const []);
  }

  /// The run the HUD is showing, or the last one archived, in the format the
  /// caller asks for.
  ///
  /// The archive is written when the HUD is dismissed, and a failed run keeps
  /// the HUD up — so a caller out here reads the live run when there is one.
  /// Its `status` is `running` until the flow reaches `completed` or `error`,
  /// which is how a script knows the run is over without watching the screen.
  ///
  /// `format=batch` reports the whole `runAll` instead of one flow, and is
  /// the one to poll: it is readable while the batch runs and stays
  /// `running` between two flows.
  static Map<String, Object?> _report(Map<String, String> params) {
    final format = (params['format'] ?? 'json').trim().toLowerCase();
    if (format == 'batch') return _batchReport();

    final runs = FlowRunArchive.isEmpty
        ? _liveRuns()
        : FlowRunArchive.runsByFlow;
    if (runs.isEmpty) {
      return _fail('Nothing has run yet in this session.');
    }
    final flowId = params['flowId']?.trim();

    MapEntry<FlowDefinition, dynamic>? entry;
    if (flowId != null && flowId.isNotEmpty) {
      entry = runs.entries.where((e) => e.key.id == flowId).firstOrNull;
      if (entry == null) {
        final have = runs.keys.map((f) => f.id).join(', ');
        return _fail('No run for "$flowId". This session has: $have.');
      }
    } else if (runs.length == 1) {
      entry = runs.entries.first;
    }

    final body = switch (format) {
      'json' when entry != null => FlowRunReport.forRun(entry.key, entry.value),
      'junit' when entry != null => FlowJunitReport.forRun(
        entry.key,
        entry.value,
      ),
      'failure' when entry != null => FlowFailureReport.forRun(
        entry.key,
        entry.value,
      ),
      'cucumber' => FlowCucumberReport.forBatch(
        runs,
        elapsed: FlowRunArchive.batchElapsed,
      ),
      'json' || 'junit' || 'failure' => null,
      _ => throw ArgumentError(
        'Unknown format "$format". Use json, junit, failure, cucumber or '
        'batch.',
      ),
    };

    if (body == null) {
      if (entry == null) {
        return _fail(
          'The archive holds ${runs.length} runs. Pass a flowId, or ask for '
          'format=batch or format=cucumber, which cover the batch.',
        );
      }
      return _fail('That run has no $format report.');
    }
    return {
      'ok': true,
      'format': format,
      'isBatch': FlowRunArchive.isBatch,
      if (entry != null) 'flowId': entry.key.id,
      'report': body,
    };
  }

  /// How far the batch is, and what has failed so far.
  ///
  /// Answers the same shape whether the batch is under way, finished, or was
  /// a single `run` — a script polls one method and reads `status`.
  static Map<String, Object?> _batchReport() {
    final flows = UiFlowLauncher.batchFlows;
    // The launcher keeps the last batch's progress until the next launch, so
    // that a caller can still read a batch whose HUD is gone. It must not
    // outlive the archive being cleared, which is the host saying "forget the
    // runs" — hence the live checks, which also cover the moment between the
    // last flow finishing and the batch being archived.
    final hasBatch =
        flows.isNotEmpty &&
        (UiFlowLauncher.isBatchActive ||
            !FlowRunArchive.isEmpty ||
            _liveRuns().isNotEmpty);
    final runs = hasBatch ? _batchRuns(flows) : _singleRun();
    if (runs.isEmpty) {
      return _fail('Nothing has run yet in this session.');
    }
    return {
      'ok': true,
      'format': 'batch',
      'isBatch': hasBatch,
      'report': FlowBatchReport.forBatch(
        runs,
        running: UiFlowLauncher.isBatchActive,
        pending: hasBatch ? [for (final flow in flows) flow.id] : const [],
        total: hasBatch ? flows.length : runs.length,
        elapsed: UiFlowLauncher.batchElapsed ?? FlowRunArchive.batchElapsed,
      ),
    };
  }

  /// The batch's finished flows, in run order, plus the one on screen.
  ///
  /// The flow under way is not in [UiFlowLauncher.batchStates] until it ends,
  /// and that is exactly the row a poller wants.
  static Map<FlowDefinition, FlowRunnerState> _batchRuns(
    List<FlowDefinition> flows,
  ) {
    final states = UiFlowLauncher.batchStates;
    final runs = <FlowDefinition, FlowRunnerState>{};
    for (final flow in flows) {
      final state = states[flow.id];
      if (state != null) runs[flow] = state;
    }
    for (final entry in _liveRuns().entries) {
      runs.putIfAbsent(entry.key, () => entry.value);
    }
    return runs;
  }

  /// A lone `run`, live or archived, so `format=batch` answers for it too.
  static Map<FlowDefinition, FlowRunnerState> _singleRun() =>
      FlowRunArchive.isEmpty ? _liveRuns() : FlowRunArchive.runsByFlow;

  /// Takes the HUD down, the way its **Close** button does.
  ///
  /// A finished run usually clears up after itself — a flow that completes
  /// returns to Fanny flow, which disposes the HUD. A *failed* one does not,
  /// by design: the HUD stays up holding the failure so the tester can read
  /// it and rerun. For a person that is the right behaviour and for a script
  /// it is a wedge, because the next `run` answers "a flow is already
  /// running". This is how a caller out here says it has read the report and
  /// is done; the run is archived on the way out, so `report` still answers
  /// afterwards.
  static Map<String, Object?> _close() {
    if (!UiFlowLauncher.isActive) {
      return {'ok': true, 'closed': false, 'wasActive': false};
    }
    UiFlowLauncher.dispose();
    return {'ok': true, 'closed': true, 'wasActive': true};
  }

  /// The run under way, keyed the way the archive keys its own.
  static Map<FlowDefinition, FlowRunnerState> _liveRuns() {
    final state = UiFlowLauncher.currentState;
    if (state == null || state is FlowRunnerStateIdle) return const {};
    final flow = flowFromRunnerState(state);
    return flow == null ? const {} : {flow: state};
  }

  /// Starts, stops and collects a gesture recording.
  ///
  /// This is the half of flow authoring a model cannot do: it has never seen
  /// the screen. The person taps through the journey, and what comes back is
  /// a catalog of taps with no keys and no assertions — exactly the thing a
  /// model is good at tightening. `action` is `status` (the default), `start`,
  /// `stop` or `latest`.
  static Future<Map<String, Object?>> _recording(
    Map<String, String> params,
  ) async {
    final action = (params['action'] ?? 'status').trim().toLowerCase();
    final recordedAt = FlowRecordArchive.recordedAt;

    switch (action) {
      case 'status':
        return {
          'ok': true,
          'isRecording': UiFlowLauncher.isRecording,
          'steps': FlowRecorder.activeStepCount,
          'hasLatest': !FlowRecordArchive.isEmpty,
          if (recordedAt != null) 'recordedAt': recordedAt.toIso8601String(),
        };

      case 'latest':
        final catalog = FlowRecordArchive.latest;
        if (catalog == null) {
          return _fail(
            'No recording kept in this session. Start one with action=start, '
            'or have someone tap Record in the flow list.',
          );
        }
        return {
          'ok': true,
          'steps': FlowRecordArchive.steps,
          if (recordedAt != null) 'recordedAt': recordedAt.toIso8601String(),
          'catalog': catalog,
        };

      case 'start':
        if (UiFlowLauncher.isActive) {
          return _fail('A flow is running. Wait for ping.isRunning.');
        }
        if (UiFlowLauncher.isRecording) {
          return _fail('Already recording. Stop it with action=stop.');
        }
        final context = _overlayContext();
        if (context == null) {
          return _fail(
            'No Overlay in the widget tree yet. Open the app past its first '
            'frame and try again.',
          );
        }
        final started = UiFlowLauncher.startRecording(context: context);
        // FlowRecorder.isActive, not isRecording: the launcher raises its own
        // flag before the first await and lowers it again if the handoff
        // fails, while the recorder is only armed once the chip is up.
        final failure = await _startFailure(
          started,
          () => FlowRecorder.isActive,
        );
        if (failure != null) {
          return _fail('The recording did not start: $failure');
        }
        return {
          'ok': true,
          'started': true,
          'next': 'Someone taps through the journey. Then action=stop.',
        };

      case 'stop':
        if (!UiFlowLauncher.isRecording) {
          return _fail('Not recording. Nothing to stop.');
        }
        // The catalog comes back in this answer, so the clipboard is not
        // where the caller reads it — and a browser that refuses the write
        // must not keep the recording alive.
        await UiFlowLauncher.stopRecording(copyToClipboard: false);
        final stopped = FlowRecordArchive.latest;
        if (stopped == null) {
          return _fail(
            'The recording produced no catalog. The chip says why — an '
            'invalid step is the usual reason.',
          );
        }
        return {
          'ok': true,
          // A clipboard write that throws leaves the chip up for a retry; the
          // catalog is archived before that, so it comes back either way.
          'stopped': !UiFlowLauncher.isRecording,
          'steps': FlowRecordArchive.steps,
          'catalog': stopped,
        };

      default:
        return _fail(
          'Unknown recording action "$action". Use status, start, stop or '
          'latest.',
        );
    }
  }

  /// A PNG of the live frame, base64 encoded.
  static Future<Map<String, Object?>> _shot() async {
    final snapshot = await UiDriver.captureStepSnapshot();
    final png = snapshot.screenshot;
    if (png == null) {
      return _fail('No frame captured. The app may not have painted yet.');
    }
    return {
      'ok': true,
      'bytes': png.length,
      'png': base64Encode(png),
      if (snapshot.targetRect != null) 'targetRect': snapshot.targetRect,
    };
  }

  /// A context that sits on an [Overlay], found the way [UiDriver] finds a
  /// navigator: by walking the live tree. A caller from outside the app has no
  /// context of its own, and asking the host to register one would be a
  /// wiring step for something Fanny can see for itself.
  ///
  /// What comes back is the Overlay's *own* context, which `Overlay.of` can
  /// not resolve — see [UiFlowLauncher.overlayFor], which is the other half
  /// of this and the reason both are reachable from a test.
  @visibleForTesting
  static BuildContext? overlayContext() => _overlayContext();

  static BuildContext? _overlayContext() {
    final root = WidgetsBinding.instance.rootElement;
    if (root == null) return null;
    NavigatorState? navigator;
    void visitor(Element element) {
      if (navigator != null) return;
      if (element is StatefulElement && element.state is NavigatorState) {
        navigator = element.state as NavigatorState;
        return;
      }
      element.visitChildren(visitor);
    }

    visitor(root);
    final overlay = navigator?.overlay;
    if (overlay == null) return null;
    return overlay.context.mounted ? overlay.context : null;
  }
}

sealed class _FlowResult {
  const _FlowResult();
}

final class _FlowOk extends _FlowResult {
  const _FlowOk(this.flow, this.issues);

  final FlowDefinition flow;

  /// Warnings the catalog linted with. Kept as issues rather than flattened
  /// to strings: the caller is usually a tool, and `rule` and `stepId` are
  /// what tell it which step to fix.
  final List<FlowLintIssue> issues;
}

final class _FlowError extends _FlowResult {
  const _FlowError(this.error, {this.issues = const []});

  /// What the message says, in the shape a caller can act on.
  final List<FlowLintIssue> issues;

  final String error;
}

/// Publishes [FannyService] on the Dart VM Service as `ext.fanny.*`.
///
/// Call it next to `registerFannyUiHandlers` when you want a tool to drive
/// this build. It is deliberately a separate call rather than a flag: adding a
/// remote-control surface to an app is a decision, and it is the host's, not
/// the package's.
///
/// Calling it twice is a no-op, and so is calling it where no VM Service will
/// ever listen — a compiled web build stores the handlers in a map nothing
/// reads, which costs nothing and keeps the call site free of platform
/// checks. The same call under `flutter run -d chrome` is live, so there is
/// nothing to special-case either way.
void registerFannyServiceExtensions() {
  if (FannyService._registered) return;
  FannyService._registered = true;
  for (final name in FannyService.methods) {
    final method = '${FannyService.prefix}$name';
    try {
      developer.registerExtension(method, (call, parameters) async {
        final body = await FannyService.handle(call, parameters);
        return developer.ServiceExtensionResponse.result(jsonEncode(body));
      });
    } on ArgumentError {
      // Already registered by another copy of Fanny in this isolate.
    }
  }
}
