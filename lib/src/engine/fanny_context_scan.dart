/// What a model needs to know about an app before it can write a flow.
///
/// The README prompt asks a person to paste these by hand, and the skill digs
/// them out with five greps and then has to interpret the result. This reads
/// them once and says which keys are actually usable as finders, which is the
/// part a grep cannot tell you.
///
/// Deliberately free of `dart:io` and of Flutter: the scan takes source text,
/// so `bin/fanny_context.dart` owns the file walking and this stays testable
/// from fixtures and harmless to the package's platform support.
library;

import 'dart:convert';

import 'package:fanny/src/engine/flow_token_resolver.dart';

/// How usable a `ValueKey` is as a finder.
enum FannyKeyKind {
  /// A plain string literal. A step can name it.
  usable,

  /// A literal with interpolation — `ValueKey('row_$id')`. The name only
  /// exists at run time, so a step cannot name it: use the container or a
  /// stable sibling.
  runtime,

  /// Built from a variable — `ValueKey(item.navKey)`. A real finder whose
  /// name lives elsewhere and has to be traced to its literal.
  indirect,
}

final class FannyKey {
  const FannyKey({
    required this.name,
    required this.kind,
    required this.path,
    required this.line,
    this.via,
  });

  /// The literal, or the expression when [kind] is [FannyKeyKind.indirect].
  final String name;
  final FannyKeyKind kind;
  final String path;
  final int line;

  /// The wrapper parameter the key was passed through, when it was not
  /// written as a `ValueKey` at this call site — `fieldKey` for an
  /// `AppField(fieldKey: 'x')` whose build puts it in `ValueKey(fieldKey)`.
  ///
  /// [path] and [line] are the call site, which is the screen the agent is
  /// automating; the `ValueKey` itself is in the wrapper.
  final String? via;
}

final class FannyHandler {
  const FannyHandler({
    required this.action,
    required this.returns,
    required this.path,
    required this.line,
    this.partialReturns = false,
  });

  final String action;

  /// Keys of the map the handler returns, when they could be read off the
  /// source. These are what a step can `extract` or `expect` on.
  final List<String> returns;

  /// The returned map spreads another one (`return {...result, 'ok': true}`),
  /// so [returns] is what the source shows and not the whole story.
  final bool partialReturns;
  final String path;
  final int line;
}

final class FannyFragment {
  const FannyFragment({
    required this.id,
    required this.name,
    required this.params,
    required this.path,
  });

  final String id;
  final String name;

  /// `$params.x` names the fragment reads, so a caller knows what to pass.
  final List<String> params;
  final String path;
}

/// The harvest, ready to print.
final class FannyContext {
  const FannyContext({
    required this.keys,
    required this.widgetTypes,
    required this.handlers,
    required this.fragments,
    required this.hasTextResolver,
    required this.catalogDirs,
    required this.filesScanned,
  });

  final List<FannyKey> keys;
  final List<String> widgetTypes;
  final List<FannyHandler> handlers;
  final List<FannyFragment> fragments;

  /// Whether `UiTextResolver.lookup` is wired, in which case a step should
  /// prefer `{"l10n": "key"}` over a visible string.
  final bool hasTextResolver;

  /// Extra catalog folders the host added to `FannyAssets.prefixes`.
  final List<String> catalogDirs;
  final int filesScanned;

  Iterable<FannyKey> ofKind(FannyKeyKind kind) =>
      keys.where((k) => k.kind == kind);

  Map<String, Object?> toJson() => {
    'filesScanned': filesScanned,
    'hasTextResolver': hasTextResolver,
    'catalogDirs': catalogDirs,
    'widgetTypes': widgetTypes,
    'keys': [
      for (final key in keys)
        {
          'name': key.name,
          'kind': key.kind.name,
          'path': key.path,
          'line': key.line,
          if (key.via != null) 'via': key.via,
        },
    ],
    'handlers': [
      for (final handler in handlers)
        {
          'action': handler.action,
          'returns': handler.returns,
          'partialReturns': handler.partialReturns,
          'path': handler.path,
          'line': handler.line,
        },
    ],
    'fragments': [
      for (final fragment in fragments)
        {
          'id': fragment.id,
          'name': fragment.name,
          'params': fragment.params,
          'path': fragment.path,
        },
    ],
  };

  /// The blanks of the README prompt, filled.
  ///
  /// Section names match the prompt exactly, so the output pastes into the
  /// chat a person already has open, with no editing.
  String toPromptBlock() {
    final out = StringBuffer();

    out.writeln('Labels and ValueKeys:');
    final usable = ofKind(FannyKeyKind.usable).toList();
    if (usable.isEmpty) {
      out.writeln('none');
    } else {
      for (final key in usable) {
        final via = key.via == null ? '' : ', via ${key.via}:';
        out.writeln('  ${key.name}   (${key.path}:${key.line}$via)');
      }
    }
    final indirect = ofKind(FannyKeyKind.indirect).toList();
    if (indirect.isNotEmpty) {
      out.writeln(
        '  # Built from a variable: a real finder, but trace it to its'
        ' literal first.',
      );
      final resolved = {
        for (final key in keys)
          if (key.via != null) key.via,
      };
      for (final key in indirect) {
        final param = _trailingName(key.name);
        final tail = param != null && resolved.contains(param)
            ? ' — literals resolved above'
            : '';
        out.writeln('  #   ${key.name}   (${key.path}:${key.line})$tail');
      }
    }
    final runtime = ofKind(FannyKeyKind.runtime).toList();
    if (runtime.isNotEmpty) {
      out.writeln(
        '  # Built from run-time data: NOT usable as a finder. Name the'
        ' container or a stable sibling.',
      );
      for (final key in runtime) {
        out.writeln('  #   ${key.name}   (${key.path}:${key.line})');
      }
    }

    out
      ..writeln()
      ..writeln('Registered types:')
      ..writeln(widgetTypes.isEmpty ? 'none' : widgetTypes.join(', '))
      ..writeln()
      ..writeln('App handlers (id and what they return):');
    if (handlers.isEmpty) {
      out.writeln('none');
    } else {
      for (final handler in handlers) {
        final returns = handler.returns.isEmpty
            ? '(return value not readable from the source)'
            : handler.partialReturns
            ? '{${handler.returns.join(', ')}, plus keys it spreads in}'
            : '{${handler.returns.join(', ')}}';
        out.writeln('  ${handler.action} -> $returns');
      }
    }

    out
      ..writeln()
      ..writeln('Fragments to call with ui.runFlow:');
    if (fragments.isEmpty) {
      out.writeln('none');
    } else {
      for (final fragment in fragments) {
        final params = fragment.params.isEmpty
            ? 'no \$params'
            : '\$params: ${fragment.params.join(', ')}';
        out.writeln('  ${fragment.id} — ${fragment.name} ($params)');
      }
    }

    if (hasTextResolver) {
      out
        ..writeln()
        ..writeln(
          'UiTextResolver.lookup is wired: prefer {"l10n": "key"} over a'
          ' visible string, so the flow runs in every locale.',
        );
    }
    if (catalogDirs.isNotEmpty) {
      out
        ..writeln()
        ..writeln('Extra catalog folders: ${catalogDirs.join(', ')}');
    }

    return out.toString();
  }
}

/// The last identifier of a plain dotted expression, or null when the
/// expression is anything else.
///
/// `fieldKey` and `item.navKey` both name a parameter a literal could be
/// traced to; `keys[i]` names nothing a call site passes by name.
String? _trailingName(String expression) {
  if (expression.contains('[')) return null;
  final parts = expression.split('.');
  final last = parts.last;
  if (last.isEmpty) return null;
  return RegExp(r'^[A-Za-z_][A-Za-z0-9_]*$').hasMatch(last) ? last : null;
}

/// Reads the finders, types, handlers and fragments out of source text.
abstract final class FannyContextScan {
  /// `ValueKey(` or `Key(`, but not `GlobalKey(`, `UniqueKey(`, `ObjectKey(`
  /// or `PageStorageKey(`, whose values are not string finders.
  static final _key = RegExp(
    r'''(?<![A-Za-z0-9_])(?:ValueKey|Key)\(\s*(?:'([^']*)'|"([^"]*)"|([A-Za-z_][A-Za-z0-9_.\[\]]*))\s*\)''',
  );
  static final _widgetType = RegExp(r"""registerWidgetType\(\s*'([^']+)'""");
  static final _handler = RegExp(r"""\.register\(\s*'(app\.[^']+)'""");
  static final _textResolver = RegExp(r'UiTextResolver\.lookup\s*=');
  static final _catalogDir = RegExp(
    r"""FannyAssets\.prefixes\.add\(\s*'([^']+)'""",
  );
  static final _returnKey = RegExp(r"""'([A-Za-z_][A-Za-z0-9_]*)'\s*:""");

  /// Scans [sources] (path to Dart source) and [catalogs] (path to flow JSON).
  ///
  /// [keySources] narrows where finders are read from while types, handlers
  /// and the rest still come from all of [sources]: keys belong to the screen
  /// being automated, but `registerWidgetType` and the `app.*` handlers live
  /// in `main.dart` and the design system. Defaults to [sources].
  static FannyContext run({
    required Map<String, String> sources,
    Map<String, String>? keySources,
    Map<String, String> catalogs = const {},
  }) {
    final keys = <String, FannyKey>{};
    final widgetTypes = <String>{};
    final handlers = <String, FannyHandler>{};
    var hasTextResolver = false;
    final catalogDirs = <String>{};

    final finderSources = keySources ?? sources;
    final finderPaths = finderSources.keys.toList()..sort();
    for (final path in finderPaths) {
      final source = finderSources[path]!;
      for (final match in _key.allMatches(source)) {
        final literal = match.group(1) ?? match.group(2);
        final expression = match.group(3);
        final name = literal ?? expression;
        if (name == null || name.isEmpty) continue;
        final kind = literal == null
            ? FannyKeyKind.indirect
            : literal.contains(r'$')
            ? FannyKeyKind.runtime
            : FannyKeyKind.usable;
        // First sighting wins: a key used on several screens is one finder.
        keys.putIfAbsent(
          '${kind.name}:$name',
          () => FannyKey(
            name: name,
            kind: kind,
            path: path,
            line: _lineAt(source, match.start),
          ),
        );
      }
    }

    // A literal passed to a wrapper's own parameter — AppField(fieldKey: 'x')
    // — is a finder, but the ValueKey is built inside the widget, so the
    // literal never sits in a ValueKey( call the pass above can see.
    //
    // Only parameter names the code itself corroborates are read, which means
    // a name this scan already saw inside a ValueKey somewhere in [sources].
    // Without that rule any `apiKey: '...'` would be printed as a finder, and
    // a context block is pasted into a chat.
    final keyedParams = <String>{};
    for (final source in sources.values) {
      for (final match in _key.allMatches(source)) {
        final expression = match.group(3);
        if (expression == null) continue;
        final name = _trailingName(expression);
        if (name != null) keyedParams.add(name);
      }
    }
    if (keyedParams.isNotEmpty) {
      final named = RegExp(
        '''(?<![A-Za-z0-9_'"])(${keyedParams.map(RegExp.escape).join('|')})'''
        r'''\s*:\s*(?:'([^']*)'|"([^"]*)")''',
      );
      for (final path in finderPaths) {
        final source = finderSources[path]!;
        for (final match in named.allMatches(source)) {
          final name = match.group(2) ?? match.group(3);
          if (name == null || name.isEmpty) continue;
          final kind = name.contains(r'$')
              ? FannyKeyKind.runtime
              : FannyKeyKind.usable;
          // A key written out as a ValueKey at its own call site wins: this
          // only fills in what the first pass could not see.
          keys.putIfAbsent(
            '${kind.name}:$name',
            () => FannyKey(
              name: name,
              kind: kind,
              path: path,
              line: _lineAt(source, match.start),
              via: match.group(1),
            ),
          );
        }
      }
    }

    final paths = sources.keys.toList()..sort();
    for (final path in paths) {
      final source = sources[path]!;
      for (final match in _widgetType.allMatches(source)) {
        widgetTypes.add(match.group(1)!);
      }

      for (final match in _handler.allMatches(source)) {
        final action = match.group(1)!;
        handlers.putIfAbsent(
          action,
          () {
            final returned = _returnedKeys(source, match.end);
            return FannyHandler(
              action: action,
              returns: returned.keys,
              partialReturns: returned.partial,
              path: path,
              line: _lineAt(source, match.start),
            );
          },
        );
      }

      if (_textResolver.hasMatch(source)) hasTextResolver = true;
      for (final match in _catalogDir.allMatches(source)) {
        catalogDirs.add(match.group(1)!);
      }
    }

    final sortedKeys = keys.values.toList()
      ..sort((a, b) => a.name.compareTo(b.name));
    final sortedHandlers = handlers.values.toList()
      ..sort((a, b) => a.action.compareTo(b.action));

    return FannyContext(
      keys: sortedKeys,
      widgetTypes: widgetTypes.toList()..sort(),
      handlers: sortedHandlers,
      fragments: _fragments(catalogs),
      hasTextResolver: hasTextResolver,
      catalogDirs: catalogDirs.toList()..sort(),
      filesScanned: sources.length + catalogs.length,
    );
  }

  /// Keys of the first `return {...}` after [from], which is what a step can
  /// `extract` or put an `expect` on. Brace-counted rather than parsed: a
  /// handler that builds its map elsewhere simply reports nothing.
  static ({List<String> keys, bool partial}) _returnedKeys(
    String source,
    int from,
  ) {
    const none = (keys: <String>[], partial: false);
    final start = source.indexOf('return {', from);
    if (start < 0) return none;
    // Stop at the end of the handler, so the next one's map is not read.
    final nextRegister = source.indexOf(".register('", from);
    if (nextRegister >= 0 && nextRegister < start) return none;

    var depth = 0;
    var end = -1;
    for (var i = start + 'return '.length; i < source.length; i++) {
      final char = source[i];
      if (char == '{') depth++;
      if (char == '}') {
        depth--;
        if (depth == 0) {
          end = i;
          break;
        }
      }
    }
    if (end < 0) return none;
    final body = source.substring(start, end);
    return (
      keys: [
        for (final match in _returnKey.allMatches(body)) match.group(1)!,
      ],
      partial: body.contains('...'),
    );
  }

  static List<FannyFragment> _fragments(Map<String, String> catalogs) {
    final found = <FannyFragment>[];
    final paths = catalogs.keys.toList()..sort();
    for (final path in paths) {
      Object? decoded;
      try {
        decoded = jsonDecode(catalogs[path]!);
      } on FormatException {
        continue;
      }
      if (decoded is! Map) continue;
      final flows = decoded['flows'];
      if (flows is! List) continue;
      for (final flow in flows) {
        if (flow is! Map) continue;
        if (flow['hidden'] != true) continue;
        final id = flow['id'];
        if (id is! String) continue;
        final params = <String>{};
        _collectParams(flow['steps'], params);
        found.add(
          FannyFragment(
            id: id,
            name: flow['name'] is String ? flow['name'] as String : id,
            params: params.toList()..sort(),
            path: path,
          ),
        );
      }
    }
    return found..sort((a, b) => a.id.compareTo(b.id));
  }

  static void _collectParams(Object? node, Set<String> into) {
    switch (node) {
      case String():
        for (final token in FlowTokenResolver.tokensIn(node)) {
          if (token.kind == FlowTokenKind.params) into.add(token.name);
        }
      case List():
        for (final item in node) {
          _collectParams(item, into);
        }
      case Map():
        for (final value in node.values) {
          _collectParams(value, into);
        }
    }
  }

  static int _lineAt(String source, int offset) {
    var line = 1;
    for (var i = 0; i < offset && i < source.length; i++) {
      if (source.codeUnitAt(i) == 0x0A) line++;
    }
    return line;
  }
}
