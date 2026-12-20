// The one place a `$token` becomes a value.
//
// Three passes used to resolve tokens, each with its own regexes and its own
// rules: `FlowStepExpander` for `$params` at expand time, the interpolator
// for `$vars` / `$steps` / `$today` / `$timestamp` at run time, and the
// precondition evaluator for a `require` path. A flow author sees one `$`
// syntax, so there is one grammar and one resolver.
//
// Flutter-free on purpose, like `flow_catalog_lint.dart` and
// `fanny_context_scan.dart`, which read the same grammar: they work on
// decoded JSON and must run under the plain Dart VM.
library;

/// What a token reads from.
enum FlowTokenKind {
  /// `$params.name` — a value the calling `ui.runFlow` step passed.
  params,

  /// `$vars.name` — a value an earlier step extracted.
  vars,

  /// `$steps[0].name` — an extracted value, by step index.
  steps,

  /// `$today`, `$today+2d`, `$today-1d.day` — the run's date.
  today,

  /// `$timestamp` — one millisecond stamp, stable for the whole run.
  timestamp,
}

/// One token found in a string.
final class FlowToken {
  const FlowToken({
    required this.kind,
    required this.raw,
    required this.path,
    required this.start,
    required this.end,
    this.stepIndex,
    this.dayOffset = 0,
    this.dateField,
  });

  /// What it reads from.
  final FlowTokenKind kind;

  /// The token exactly as written, `$vars.user.name`.
  final String raw;

  /// What follows the prefix, `user.name`. Empty for `$today`/`$timestamp`.
  final String path;

  /// Offsets of [raw] in the string it was found in.
  final int start;
  final int end;

  /// The `N` of `$steps[N]`, null for every other kind.
  final int? stepIndex;

  /// Days to add for `$today+2d` / `$today-1d`.
  final int dayOffset;

  /// `day`, `month`, `year`, `iso`, or null for bare `$today`.
  final String? dateField;

  /// The key a catalog declares: `$vars.user.name` reads the extract key
  /// `user` and then walks `.name` inside it. The lint checks this, not the
  /// whole path, because only the first segment is a name anything declares.
  String get name {
    if (path.isEmpty) return '';
    final head = path.split('.').first;
    final bracket = head.indexOf('[');
    return bracket == -1 ? head : head.substring(0, bracket);
  }

  @override
  String toString() => raw;
}

/// A resolved value, or why it could not be resolved.
///
/// Two callers want different things from a miss: interpolation throws,
/// because a flow that reads a value nothing wrote is broken; a `require`
/// rule takes the null and fails with its own message, because "not there"
/// is a condition, not a bug.
final class FlowTokenValue {
  const FlowTokenValue.resolved(this.value) : problem = null;
  const FlowTokenValue.missing(String this.problem) : value = null;

  final dynamic value;

  /// Null when the token resolved, otherwise a sentence naming the token
  /// and what *is* available.
  final String? problem;

  bool get isMissing => problem != null;
}

/// What a `$token` can see.
///
/// A scope resolves only the kinds it owns. A token of any other kind is
/// left exactly as written, because a later pass owns it: `$vars.id` is
/// still literal text while the expander is inlining a subflow.
final class FlowTokenScope {
  const FlowTokenScope._({
    required this.owns,
    this.params = const {},
    this.vars = const {},
    this.steps = const [],
    this.timestamp = '',
    this.where,
  });

  /// The expander's scope: `$params` from the calling `ui.runFlow` step.
  factory FlowTokenScope.params(
    Map<String, dynamic> params, {
    required String where,
  }) => FlowTokenScope._(
    owns: const {FlowTokenKind.params},
    params: params,
    where: where,
  );

  /// The run's scope: everything a step can read while the flow runs.
  factory FlowTokenScope.run({
    required Map<String, dynamic> vars,
    required List<Map<String, dynamic>> steps,
    required String timestamp,
    String? where,
  }) => FlowTokenScope._(
    owns: const {
      FlowTokenKind.vars,
      FlowTokenKind.steps,
      FlowTokenKind.today,
      FlowTokenKind.timestamp,
    },
    vars: vars,
    steps: steps,
    timestamp: timestamp,
    where: where,
  );

  final Set<FlowTokenKind> owns;
  final Map<String, dynamic> params;
  final Map<String, dynamic> vars;
  final List<Map<String, dynamic>> steps;
  final String timestamp;

  /// Where the token was written, `step "open_job"`, for the error text.
  final String? where;

  bool handles(FlowTokenKind kind) => owns.contains(kind);

  FlowTokenValue valueOf(FlowToken token) => switch (token.kind) {
    FlowTokenKind.params => _fromMap(token, params, 'params'),
    FlowTokenKind.vars => _fromMap(token, vars, 'flow vars'),
    FlowTokenKind.steps => _fromStep(token),
    FlowTokenKind.today => FlowTokenValue.resolved(_today(token)),
    FlowTokenKind.timestamp => FlowTokenValue.resolved(timestamp),
  };

  FlowTokenValue _fromMap(
    FlowToken token,
    Map<String, dynamic> source,
    String label,
  ) {
    // The whole path as one key first: an `extract` may write "a.b" as a
    // flat name, and that used to be the only way it was read.
    if (source.containsKey(token.path)) {
      return FlowTokenValue.resolved(source[token.path]);
    }
    if (!source.containsKey(token.name)) {
      return FlowTokenValue.missing(
        '${token.raw}${_at()}: no "${token.name}" in $label '
        '(available: ${_names(source)})',
      );
    }
    final value = FlowTokenResolver.resolvePath(source, token.path);
    // A key that exists with nothing under the rest of the path is the same
    // quiet nothing as a key that was never written, so it reads the same.
    if (value == null && token.path != token.name) {
      return FlowTokenValue.missing(
        '${token.raw}${_at()}: "${token.name}" in $label has nothing at '
        '"${token.path.substring(token.name.length)}"',
      );
    }
    return FlowTokenValue.resolved(value);
  }

  FlowTokenValue _fromStep(FlowToken token) {
    final index = token.stepIndex!;
    if (index < 0 || index >= steps.length) {
      return FlowTokenValue.missing(
        '${token.raw}${_at()}: step index $index is out of range '
        '(${steps.length} steps completed so far)',
      );
    }
    return _fromMap(token, steps[index], 'the results of step $index');
  }

  String _today(FlowToken token) {
    final at = DateTime.now();
    final date = DateTime(
      at.year,
      at.month,
      at.day,
    ).add(Duration(days: token.dayOffset));
    return switch (token.dateField) {
      'day' => '${date.day}',
      'month' => '${date.month}',
      'year' => '${date.year}',
      _ =>
        '${date.year.toString().padLeft(4, '0')}-'
            '${date.month.toString().padLeft(2, '0')}-'
            '${date.day.toString().padLeft(2, '0')}',
    };
  }

  String _at() => where == null ? '' : ' in $where';

  static String _names(Map<String, dynamic> source) =>
      source.isEmpty ? 'nothing' : (source.keys.toList()..sort()).join(', ');
}

/// Reads `$token`s and turns them into values.
abstract final class FlowTokenResolver {
  /// A dotted path with optional `[index]` on any segment.
  static const _path =
      r'[A-Za-z0-9_]+(?:\[\d+\])?(?:\.[A-Za-z0-9_]+(?:\[\d+\])?)*';

  /// Every token Fanny understands, in one grammar.
  ///
  /// A token ends at the first character that cannot be part of it, which is
  /// what lets it sit inside a longer string: in `"user-$vars.id@x.com"` the
  /// path stops at the `@`.
  static final RegExp pattern = RegExp(
    r'\$(?:'
    // Not raw: $_path is interpolated into these two.
    '(params|vars)\\.($_path)'
    '|steps\\[(\\d+)\\]\\.($_path)'
    r'|(today)(?:([+-]\d+)d)?(?:\.(day|month|year|iso))?'
    r'|(timestamp)'
    r')',
  );

  /// Every token in [text], in the order they appear.
  static List<FlowToken> tokensIn(String text) => [
    for (final match in pattern.allMatches(text)) _tokenOf(match),
  ];

  static FlowToken _tokenOf(RegExpMatch match) {
    final prefix = match.group(1);
    if (prefix != null) {
      return FlowToken(
        kind: prefix == 'params' ? FlowTokenKind.params : FlowTokenKind.vars,
        raw: match.group(0)!,
        path: match.group(2)!,
        start: match.start,
        end: match.end,
      );
    }
    if (match.group(3) != null) {
      return FlowToken(
        kind: FlowTokenKind.steps,
        raw: match.group(0)!,
        path: match.group(4)!,
        start: match.start,
        end: match.end,
        stepIndex: int.parse(match.group(3)!),
      );
    }
    if (match.group(5) != null) {
      final offset = match.group(6);
      return FlowToken(
        kind: FlowTokenKind.today,
        raw: match.group(0)!,
        path: '',
        start: match.start,
        end: match.end,
        dayOffset: offset == null ? 0 : int.parse(offset),
        dateField: match.group(7),
      );
    }
    return FlowToken(
      kind: FlowTokenKind.timestamp,
      raw: match.group(0)!,
      path: '',
      start: match.start,
      end: match.end,
    );
  }

  /// Resolves every token in [value], walking Maps and Lists.
  static dynamic resolve(dynamic value, FlowTokenScope scope) {
    if (value is Map) {
      return value.map((key, child) => MapEntry(key, resolve(child, scope)));
    }
    if (value is List) {
      return [for (final child in value) resolve(child, scope)];
    }
    if (value is String) return resolveString(value, scope);
    return value;
  }

  /// Resolves the tokens in [text].
  ///
  /// A string that is one token and nothing else becomes that token's value
  /// **with its type**: `"$vars.count"` is the number 3, not `"3"`. A token
  /// inside a longer string is substituted and stringified, so
  /// `"user-$vars.id@example.com"` is a String.
  ///
  /// Throws [InterpolationException] naming the token, where it was written
  /// and what is available, for a value the scope owns but cannot find.
  static dynamic resolveString(String text, FlowTokenScope scope) {
    final matches = pattern.allMatches(text).toList();
    if (matches.isEmpty) return text;

    if (matches.length == 1 &&
        matches.single.start == 0 &&
        matches.single.end == text.length) {
      final token = _tokenOf(matches.single);
      if (!scope.handles(token.kind)) return text;
      final resolved = scope.valueOf(token);
      if (resolved.isMissing) throw InterpolationException(resolved.problem!);
      return resolved.value;
    }

    final out = StringBuffer();
    var cursor = 0;
    for (final match in matches) {
      final token = _tokenOf(match);
      if (!scope.handles(token.kind)) continue;
      final resolved = scope.valueOf(token);
      if (resolved.isMissing) throw InterpolationException(resolved.problem!);
      out
        ..write(text.substring(cursor, token.start))
        ..write(resolved.value);
      cursor = token.end;
    }
    out.write(text.substring(cursor));
    return out.toString();
  }

  /// Like [resolveString] for a field that has to stay a String.
  static String resolveText(String text, FlowTokenScope scope) =>
      '${resolveString(text, scope)}';

  /// Resolves a `require` path, which is one token and nothing else.
  ///
  /// Returns null for anything else — a path the scope does not own, a value
  /// nothing wrote, or text that is not a token at all — so the rule fails
  /// and says what it got. It never throws: a missing value is a condition
  /// a `require` exists to catch, not a broken flow.
  static dynamic resolveToken(String path, FlowTokenScope scope) {
    final matches = pattern.allMatches(path).toList();
    if (matches.length != 1 ||
        matches.single.start != 0 ||
        matches.single.end != path.length) {
      return null;
    }
    final token = _tokenOf(matches.single);
    if (!scope.handles(token.kind)) return null;
    final resolved = scope.valueOf(token);
    return resolved.isMissing ? null : resolved.value;
  }

  /// Whether [text] is one token and nothing else.
  static bool isWholeToken(String text) {
    final matches = pattern.allMatches(text).toList();
    return matches.length == 1 &&
        matches.single.start == 0 &&
        matches.single.end == text.length;
  }

  /// Resolves a dotted/bracket path inside decoded JSON.
  ///
  /// Missing keys and out-of-range indexes return null instead of throwing,
  /// so an empty list can block a step through `require` rather than fail it
  /// as a hard error.
  static dynamic resolvePath(dynamic data, String path) {
    dynamic current = data;
    for (final segment in path.split('.')) {
      if (current == null) return null;
      final arrayMatch = _arraySegment.firstMatch(segment);
      if (arrayMatch != null) {
        if (current is! Map) return null;
        final list = current[arrayMatch.group(1)!];
        final index = int.parse(arrayMatch.group(2)!);
        if (list is! List || index < 0 || index >= list.length) return null;
        current = list[index];
      } else {
        if (current is! Map) return null;
        current = current[segment];
      }
    }
    return current;
  }

  static final _arraySegment = RegExp(r'^(\w+)\[(\d+)\]$');
}

/// A `$token` the flow reads but nothing wrote.
class InterpolationException implements Exception {
  final String message;
  const InterpolationException(this.message);

  @override
  String toString() => 'InterpolationException: $message';
}
