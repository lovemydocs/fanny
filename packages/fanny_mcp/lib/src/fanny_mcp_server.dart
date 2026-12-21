import 'dart:async';
import 'dart:convert';

import 'package:dart_mcp/server.dart';

import 'bridge_options.dart';
import 'compact_outline.dart';
import 'vm_service_client.dart';

const _outlineFormat = 'fanny-outline/1';

base class FannyMcpServer extends MCPServer with ToolsSupport {
  FannyMcpServer(super.channel, this.options, {FannyVmClient? vmClient})
    : vmClient =
          vmClient ??
          FannyVmClient(
            uriSource: options.uriSource,
            isolateId: options.isolateId,
          ),
      super.fromStreamChannel(
        implementation: Implementation(name: 'fanny_mcp', version: '0.1.0'),
        instructions:
            'Fanny MCP bridge. Read-only unless --allow-mutations was enabled. '
            'Use fanny_report to read flow status; run and run_all only start '
            'flows. VM Service access is restricted to loopback.',
      ) {
    _registerTools();
  }

  final BridgeOptions options;
  final FannyVmClient vmClient;
  Future<void> _tail = Future<void>.value();

  @override
  Future<void> shutdown() async {
    await vmClient.close();
    await super.shutdown();
  }

  void _registerTools() {
    final readOnlyNotice = options.allowMutations
        ? ''
        : ' Mutations are disabled; restart the bridge with '
              '`--allow-mutations` to enable actions.';
    _register(
      'fanny_ping',
      'Check Fanny protocol, supported actions and bridge configuration.$readOnlyNotice',
      const {},
      (_) async {
        final body = await _call('ping');
        return CallToolResult(
          content: [
            TextContent(
              text: jsonEncode({
                'fanny': body,
                'bridge': {
                  'mutationsAllowed': options.allowMutations,
                  if (!options.allowMutations)
                    'hint':
                        'Add --allow-mutations to the MCP server arguments to '
                        'enable fanny_step, fanny_run, fanny_run_all and '
                        'fanny_close.',
                  'version': '0.1.0',
                  'uriSource': options.uriSourceLabel,
                },
              }),
            ),
          ],
          isError: body['ok'] == false,
        );
      },
      readOnly: true,
    );
    _register(
      'fanny_outline',
      'Read the live screen outline in compact form; format=raw returns Fanny’s original response.$readOnlyNotice',
      {
        'format': _enumSchema(const [
          'compact',
          'raw',
        ], 'compact (default) or the unmodified Fanny response.'),
      },
      (args) async {
        final body = await _call('outline');
        if (_format(args) == 'raw' || body['ok'] == false) {
          return _jsonResult(body);
        }
        final lines = _lines(body);
        return _textResult(_outlineText(lines, status: 'observed'));
      },
      readOnly: true,
    );
    _register(
      'fanny_catalog',
      'List available flows and their mutation flags.$readOnlyNotice',
      const {},
      (_) async => _jsonResult(await _call('catalog')),
      readOnly: true,
    );
    if (options.allowMutations) {
      _register(
        'fanny_step',
        'Run one registered action against the live screen. Finder fields go inside params. Compact mode includes a stable screen snapshot; snapshot=false skips it.',
        {
          'action': Schema.string(description: 'Registered Fanny action.'),
          'params': Schema.object(
            properties: const {},
            additionalProperties: true,
            description: 'Finder/action parameters as a JSON object.',
          ),
          'format': _enumSchema(const [
            'compact',
            'raw',
          ], 'compact (default) or the unmodified Fanny response.'),
          'snapshot': Schema.bool(
            description:
                'Include a stabilized outline after a successful step.',
          ),
        },
        _step,
        required: const ['action'],
        destructive: true,
      );
      _register(
        'fanny_run',
        'Start a flow; this returns for the launch, not its final result. Read fanny_report afterward. Fanny may require confirm=true for mutating flows.',
        {
          'flowId': Schema.string(description: 'Catalog flow ID.'),
          'json': Schema.string(description: 'Optional flow catalog JSON.'),
          'confirm': Schema.bool(
            description: 'Explicitly confirm a flow marked as mutating.',
          ),
        },
        (args) => _call('run', {
          if (args['flowId'] is String) 'flowId': args['flowId'] as String,
          if (args['json'] is String) 'json': args['json'] as String,
          if (args['confirm'] is bool) 'confirm': '${args['confirm']}',
        }).then(_jsonResult),
        destructive: true,
      );
      _register(
        'fanny_run_all',
        'Start selected or default Run All flows; this returns for the launch, not completion. Read fanny_report with format=batch afterward.',
        {
          'only': Schema.string(
            description: 'Optional comma-separated flow IDs.',
          ),
          'confirm': Schema.bool(
            description: 'Explicitly confirm flows marked as mutating.',
          ),
        },
        (args) => _call('runAll', {
          if (args['only'] is String) 'only': args['only'] as String,
          if (args['confirm'] is bool) 'confirm': '${args['confirm']}',
        }).then(_jsonResult),
        destructive: true,
      );
    }
    _register(
      'fanny_report',
      'Read the latest or in-progress flow report. Use format=batch for Run All.$readOnlyNotice',
      {
        'format': _enumSchema(
          const ['json', 'junit', 'failure', 'cucumber', 'batch'],
          'json, junit, failure, cucumber or batch.',
          defaultValue: 'json',
        ),
        'flowId': Schema.string(description: 'Optional flow ID.'),
      },
      (args) => _call('report', {
        if (args['format'] is String) 'format': args['format'] as String,
        if (args['flowId'] is String) 'flowId': args['flowId'] as String,
      }).then(_jsonResult),
      readOnly: true,
    );
    if (options.allowMutations) {
      _register(
        'fanny_close',
        'Close the Fanny HUD after reading a failed run report.',
        const {},
        (_) => _call('close').then(_jsonResult),
        destructive: true,
      );
    }
    _register(
      'fanny_shot',
      'Capture the current app frame as a PNG image.$readOnlyNotice',
      const {},
      (_) => _shot(),
      readOnly: true,
    );
    _register(
      'fanny_recording',
      'Inspect recording state and the latest recorded flow.$readOnlyNotice',
      {
        'action': UntitledSingleSelectEnumSchema(
          values: options.allowMutations
              ? const ['status', 'latest', 'start', 'stop']
              : const ['status', 'latest'],
          description: options.allowMutations
              ? 'status, latest, start or stop.'
              : 'status or latest. Mutations are disabled.',
          defaultValue: 'status',
        ),
      },
      (args) async {
        final action = args['action'] as String? ?? 'status';
        if (!options.allowMutations && action != 'status' && action != 'latest') {
          return _errorResult('Recording changes require --allow-mutations.');
        }
        return _jsonResult(await _call('recording', {'action': action}));
      },
      readOnly: !options.allowMutations,
      destructive: options.allowMutations,
    );
  }

  void _register(
    String name,
    String description,
    Map<String, Schema> properties,
    Future<CallToolResult> Function(Map<String, Object?> args) callback, {
    List<String> required = const [],
    bool readOnly = false,
    bool destructive = false,
  }) {
    registerTool(
      Tool(
        name: name,
        description: description,
        inputSchema: Schema.object(
          properties: properties,
          required: required,
          additionalProperties: false,
        ),
        annotations: ToolAnnotations(
          readOnlyHint: readOnly,
          destructiveHint: destructive,
        ),
      ),
      (request) => _serialize(() async {
        try {
          return await callback(request.arguments ?? const {});
        } on VmServiceException catch (error) {
          return _errorResult(error.message);
        } on FormatException catch (error) {
          return _errorResult(error.message);
        }
      }),
    );
  }

  Future<CallToolResult> _step(Map<String, Object?> args) async {
    final action = (args['action'] as String).trim();
    if (action.isEmpty) return _errorResult('step requires a nonempty action.');
    final format = _format(args);
    final body = await _call('step', {
      'action': action,
      if (args['params'] is Map)
        'params': jsonEncode(args['params'] as Map<String, Object?>),
    });
    if (format == 'raw') return _jsonResult(body);

    if (body['ok'] != true) {
      final outline = body.containsKey('outline')
          ? _lines(body, field: 'outline')
          : const <String>[];
      final payload = Map<String, Object?>.from(body)..remove('outline');
      final header = jsonEncode(payload);
      return CallToolResult(
        content: [
          TextContent(
            text: [
              header,
              if (outline.isNotEmpty) _outlineText(outline, status: 'observed'),
            ].join('\n'),
          ),
        ],
        isError: true,
      );
    }

    final readOnlyAction = action.startsWith('ui.read') ||
        action.startsWith('ui.assert') ||
        action.startsWith('ui.wait');
    final snapshotRequested = args['snapshot'] as bool? ?? !readOnlyAction;
    if (!snapshotRequested) return _jsonResult(body);
    final snapshot = await _sampleOutline();
    final header = Map<String, Object?>.from(body);
    header['snapshot'] = {
      'format': _outlineFormat,
      'status': snapshot.status,
      'count': snapshot.lines.length,
      'truncated': isTruncatedOutline(snapshot.lines),
    };
    return CallToolResult(
      content: [
        TextContent(
          text: [
            jsonEncode(header),
            if (snapshot.lines.isNotEmpty)
              compactOutline(snapshot.lines),
          ].join('\n'),
        ),
      ],
    );
  }

  Future<CallToolResult> _shot() async {
    final body = await _call('shot');
    if (body['ok'] != true) return _jsonResult(body);
    final png = body['png'];
    if (png is! String) {
      return _errorResult('Fanny shot response did not contain a PNG.');
    }
    final details = Map<String, Object?>.from(body)..remove('png');
    return CallToolResult(
      content: [
        TextContent(text: jsonEncode(details)),
        ImageContent(data: png, mimeType: 'image/png'),
      ],
    );
  }

  Future<Map<String, Object?>> _call(
    String method, [
    Map<String, String> params = const {},
  ]) => vmClient.call(method, params: params);

  Future<Map<String, Object?>> _callWithTimeout(
    String method,
    Duration timeout,
  ) => vmClient.call(method, timeout: timeout, sameConnection: true);

  Future<_OutlineSnapshot> _sampleOutline() async {
    final watch = Stopwatch()..start();
    final budget = Duration(milliseconds: options.outlineBudgetMs);
    final initialDelay = Duration(milliseconds: options.outlineInitialDelayMs);
    if (initialDelay > budget) {
      return const _OutlineSnapshot('timedOut', []);
    }
    await Future<void>.delayed(initialDelay);
    List<String>? previous;
    List<String> latest = const [];
    try {
      while (watch.elapsed < budget) {
        final remaining = budget - watch.elapsed;
        if (remaining <= Duration.zero) break;
        final body = await _callWithTimeout('outline', remaining);
        if (body['ok'] != true) {
          return const _OutlineSnapshot('unavailable', []);
        }
        latest = _lines(body);
        if (!isTruncatedOutline(latest) &&
            previous != null &&
            _sameLines(previous, latest)) {
          return _OutlineSnapshot('stable', latest);
        }
        previous = latest;
        final remainingAfterSample = budget - watch.elapsed;
        if (remainingAfterSample <= Duration.zero) break;
        final interval = Duration(
          milliseconds: options.outlineSampleIntervalMs,
        );
        await Future<void>.delayed(
          interval < remainingAfterSample ? interval : remainingAfterSample,
        );
      }
    } on VmServiceException catch (error) {
      return _OutlineSnapshot(
        error.timedOut ? 'timedOut' : 'unavailable',
        latest,
      );
    }
    return _OutlineSnapshot('timedOut', latest);
  }

  Future<T> _serialize<T>(Future<T> Function() task) {
    final next = _tail.then((_) => task());
    _tail = next.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return next;
  }
}

class _OutlineSnapshot {
  const _OutlineSnapshot(this.status, this.lines);

  final String status;
  final List<String> lines;
}

bool _sameLines(List<String> left, List<String> right) {
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index] != right[index]) return false;
  }
  return true;
}

Schema _enumSchema(
  List<String> values,
  String description, {
  String? defaultValue,
}) => UntitledSingleSelectEnumSchema(
  values: values,
  description: description,
  defaultValue: defaultValue,
);

List<String> _lines(Map<String, Object?> body, {String field = 'lines'}) {
  final raw = body[field];
  if (raw is List && raw.every((row) => row is String)) {
    return raw.cast<String>();
  }
  throw const VmServiceException('Fanny returned an invalid outline.');
}

String _format(Map<String, Object?> args) =>
    args['format'] == 'raw' ? 'raw' : 'compact';

String _outlineText(List<String> lines, {required String status}) {
  final truncated = isTruncatedOutline(lines);
  final rows = compactOutline(lines);
  return [
    '$_outlineFormat status=$status count=${lines.length} '
        'truncated=$truncated',
    if (rows.isNotEmpty) rows,
  ].join('\n');
}

CallToolResult _jsonResult(Map<String, Object?> body) => CallToolResult(
  content: [TextContent(text: jsonEncode(body))],
  isError: body['ok'] == false,
);

CallToolResult _textResult(String text) =>
    CallToolResult(content: [TextContent(text: text)]);

CallToolResult _errorResult(String message) => CallToolResult(
  content: [
    TextContent(text: jsonEncode({'ok': false, 'error': message})),
  ],
  isError: true,
);
