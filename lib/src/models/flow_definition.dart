import 'package:flutter/foundation.dart';

/// Execution layer for Fanny flows. Feature grouping uses [FlowDefinition.domain].
abstract final class FlowLayer {
  static const mw = 'mw';
  static const ui = 'ui';
}

final class FlowDefinition {
  const FlowDefinition({
    required this.id,
    required this.name,
    this.description = '',

    /// Feature taxonomy shared by API and UI flows (`checkout`, `settings`).
    this.domain = 'general',

    /// How the flow runs: API/handlers (`mw`) or live UI (`ui`).
    this.layer = FlowLayer.mw,
    this.mutates = false,

    /// When true, Run All skips this flow. Still runnable individually.
    this.excludeFromRunAll = false,

    /// Hidden from the list and Run All; still resolvable via ui.runFlow.
    this.hidden = false,
    required this.steps,
  });

  final String id;
  final String name;
  final String description;
  final String domain;
  final String layer;
  final bool mutates;
  final bool excludeFromRunAll;
  final bool hidden;
  final List<FlowStep> steps;

  FlowDefinition copyWith({
    String? id,
    String? name,
    String? description,
    String? domain,
    String? layer,
    bool? mutates,
    bool? excludeFromRunAll,
    bool? hidden,
    List<FlowStep>? steps,
  }) {
    return FlowDefinition(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      domain: domain ?? this.domain,
      layer: layer ?? this.layer,
      mutates: mutates ?? this.mutates,
      excludeFromRunAll: excludeFromRunAll ?? this.excludeFromRunAll,
      hidden: hidden ?? this.hidden,
      steps: steps ?? this.steps,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FlowDefinition &&
            other.id == id &&
            other.name == name &&
            other.description == description &&
            other.domain == domain &&
            other.layer == layer &&
            other.mutates == mutates &&
            other.excludeFromRunAll == excludeFromRunAll &&
            other.hidden == hidden &&
            listEquals(other.steps, steps);
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    description,
    domain,
    layer,
    mutates,
    excludeFromRunAll,
    hidden,
    Object.hashAll(steps),
  );
}

extension FlowDefinitionJson on FlowDefinition {
  static FlowDefinition fromJson(Map<String, dynamic> json) {
    final rawDomain = json['domain'] as String? ?? 'general';
    final rawLayer = json['layer'] as String?;
    // Legacy: domain was used as layer ("ui"). Prefer explicit layer.
    final isLegacyUiDomain = rawDomain == FlowLayer.ui && rawLayer == null;
    return FlowDefinition(
      id: json['id'] as String,
      name: json['name'] as String,
      description: json['description'] as String? ?? '',
      domain: isLegacyUiDomain ? 'general' : rawDomain,
      layer: rawLayer ?? (isLegacyUiDomain ? FlowLayer.ui : FlowLayer.mw),
      mutates: json['mutates'] as bool? ?? false,
      excludeFromRunAll: json['excludeFromRunAll'] as bool? ?? false,
      hidden: json['hidden'] as bool? ?? false,
      steps: (json['steps'] as List<dynamic>)
          .map((s) => FlowStepJson.fromJson(s as Map<String, dynamic>))
          .toList(),
    );
  }
}

final class FlowStepRequire {
  const FlowStepRequire({
    required this.path,
    this.equals,
    this.notEquals,
    this.notEmpty,
    this.min,
    this.max,
    this.contains,
    this.oneOf,
    this.matches,
    this.message,
  });

  final String path;
  final Object? equals;
  final Object? notEquals;
  final bool? notEmpty;
  final num? min;
  final num? max;
  final String? contains;

  /// Passes when the value is one of these, compared like `equals`.
  final List<Object?>? oneOf;

  /// Passes when the value's text matches this regular expression. An
  /// unparsable pattern fails the rule and says so; `fanny_lint` reports it
  /// as `invalid-regex` before anything runs.
  final String? matches;

  final String? message;

  FlowStepRequire copyWith({
    String? path,
    Object? equals = _unset,
    Object? notEquals = _unset,
    Object? notEmpty = _unset,
    Object? min = _unset,
    Object? max = _unset,
    Object? contains = _unset,
    Object? oneOf = _unset,
    Object? matches = _unset,
    Object? message = _unset,
  }) {
    return FlowStepRequire(
      path: path ?? this.path,
      equals: identical(equals, _unset) ? this.equals : equals,
      notEquals: identical(notEquals, _unset) ? this.notEquals : notEquals,
      notEmpty: identical(notEmpty, _unset) ? this.notEmpty : notEmpty as bool?,
      min: identical(min, _unset) ? this.min : min as num?,
      max: identical(max, _unset) ? this.max : max as num?,
      contains: identical(contains, _unset)
          ? this.contains
          : contains as String?,
      oneOf: identical(oneOf, _unset) ? this.oneOf : oneOf as List<Object?>?,
      matches: identical(matches, _unset) ? this.matches : matches as String?,
      message: identical(message, _unset) ? this.message : message as String?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FlowStepRequire &&
            other.path == path &&
            other.equals == equals &&
            other.notEquals == notEquals &&
            other.notEmpty == notEmpty &&
            other.min == min &&
            other.max == max &&
            other.contains == contains &&
            listEquals(other.oneOf, oneOf) &&
            other.matches == matches &&
            other.message == message;
  }

  @override
  int get hashCode => Object.hash(
    path,
    equals,
    notEquals,
    notEmpty,
    min,
    max,
    contains,
    oneOf == null ? null : Object.hashAll(oneOf!),
    matches,
    message,
  );
}

extension FlowStepRequireJson on FlowStepRequire {
  static FlowStepRequire fromJson(Map<String, dynamic> json) => FlowStepRequire(
    path: json['path'] as String,
    equals: json['equals'],
    notEquals: json['notEquals'],
    notEmpty: json['notEmpty'] as bool?,
    min: json['min'] as num?,
    max: json['max'] as num?,
    contains: json['contains'] as String?,
    oneOf: (json['oneOf'] as List<dynamic>?)?.toList(),
    matches: json['matches'] as String?,
    message: json['message'] as String?,
  );
}

/// Conditional gate before a step runs (Maestro-style `when`).
final class FlowStepWhen {
  const FlowStepWhen({
    /// Run only on these platforms (`ios`, `android`, `web`, …).
    ///
    /// A string or list in JSON becomes this list. Combined with [visible] /
    /// [notVisible] with AND.
    this.platforms,

    /// Run only if this finder is visible.
    this.visible,

    /// Run only if this finder is not visible.
    this.notVisible,

    /// When the condition fails, also skip later steps that share [FlowStep.group].
    this.skipGroup = false,

    /// Seconds to wait for the condition (0 = current frame only).
    this.timeoutSeconds = 0,
  });

  final List<String>? platforms;
  final Map<String, dynamic>? visible;
  final Map<String, dynamic>? notVisible;
  final bool skipGroup;
  final int timeoutSeconds;

  /// True when [platforms] is null/empty or contains [platformId].
  bool matchesPlatform(String platformId) {
    final allowed = platforms;
    if (allowed == null || allowed.isEmpty) return true;
    return allowed.contains(platformId);
  }

  /// Runtime id for [matchesPlatform]: `web`, `ios`, `android`, …
  static String currentPlatformId() {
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

  FlowStepWhen copyWith({
    Object? platforms = _unset,
    Object? visible = _unset,
    Object? notVisible = _unset,
    bool? skipGroup,
    int? timeoutSeconds,
  }) {
    return FlowStepWhen(
      platforms: identical(platforms, _unset)
          ? this.platforms
          : platforms as List<String>?,
      visible: identical(visible, _unset)
          ? this.visible
          : visible as Map<String, dynamic>?,
      notVisible: identical(notVisible, _unset)
          ? this.notVisible
          : notVisible as Map<String, dynamic>?,
      skipGroup: skipGroup ?? this.skipGroup,
      timeoutSeconds: timeoutSeconds ?? this.timeoutSeconds,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FlowStepWhen &&
            listEquals(other.platforms, platforms) &&
            mapEquals(other.visible, visible) &&
            mapEquals(other.notVisible, notVisible) &&
            other.skipGroup == skipGroup &&
            other.timeoutSeconds == timeoutSeconds;
  }

  @override
  int get hashCode => Object.hash(
    platforms == null ? null : Object.hashAll(platforms!),
    visible == null ? null : _mapHash(visible!),
    notVisible == null ? null : _mapHash(notVisible!),
    skipGroup,
    timeoutSeconds,
  );
}

extension FlowStepWhenJson on FlowStepWhen {
  static FlowStepWhen? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final visible = json['visible'];
    final notVisible = json['notVisible'];
    return FlowStepWhen(
      platforms: _platformsFromJson(json['platform']),
      visible: visible is Map ? Map<String, dynamic>.from(visible) : null,
      notVisible: notVisible is Map
          ? Map<String, dynamic>.from(notVisible)
          : null,
      skipGroup: json['skipGroup'] as bool? ?? false,
      timeoutSeconds: (json['timeoutSeconds'] as num?)?.toInt() ?? 0,
    );
  }

  static List<String>? _platformsFromJson(Object? raw) {
    if (raw == null) return null;
    if (raw is String) {
      final value = raw.trim().toLowerCase();
      return value.isEmpty ? null : [value];
    }
    if (raw is List) {
      final values = <String>[
        for (final entry in raw)
          if (entry != null && '$entry'.trim().isNotEmpty)
            '$entry'.trim().toLowerCase(),
      ];
      return values.isEmpty ? null : values;
    }
    throw const FormatException(
      'when.platform must be a string or a list of strings',
    );
  }
}

/// Repeat the step handler (Maestro-style `repeat`).
final class FlowStepRepeat {
  const FlowStepRepeat({
    /// Fixed iteration count (N ≥ 1).
    this.times,

    /// Keep running while this finder is visible.
    this.whileVisible,

    /// Cap for [whileVisible] loops.
    this.max = 20,
  });

  final int? times;
  final Map<String, dynamic>? whileVisible;
  final int max;

  FlowStepRepeat copyWith({
    Object? times = _unset,
    Object? whileVisible = _unset,
    int? max,
  }) {
    return FlowStepRepeat(
      times: identical(times, _unset) ? this.times : times as int?,
      whileVisible: identical(whileVisible, _unset)
          ? this.whileVisible
          : whileVisible as Map<String, dynamic>?,
      max: max ?? this.max,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FlowStepRepeat &&
            other.times == times &&
            mapEquals(other.whileVisible, whileVisible) &&
            other.max == max;
  }

  @override
  int get hashCode => Object.hash(
    times,
    whileVisible == null ? null : _mapHash(whileVisible!),
    max,
  );
}

extension FlowStepRepeatJson on FlowStepRepeat {
  static FlowStepRepeat? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final whileVisible = json['whileVisible'];
    return FlowStepRepeat(
      times: (json['times'] as num?)?.toInt(),
      whileVisible: whileVisible is Map
          ? Map<String, dynamic>.from(whileVisible)
          : null,
      max: (json['max'] as num?)?.toInt() ?? 20,
    );
  }
}

final class FlowStep {
  const FlowStep({
    required this.id,
    required this.name,
    required this.action,
    required this.params,
    this.extract = const {},
    this.require = const [],
    this.expect = const [],

    /// When true, a blocked or failed outcome is recorded and the flow
    /// continues with the next step.
    this.continueOnFail = false,

    /// When true, this step still runs after Stop or a hard abort.
    /// Other remaining steps are skipped.
    this.alwaysRun = false,

    /// Extra attempts after the first failure (UI timing flakes).
    /// A later success is recorded as [StepOutcome.flaky].
    this.retry = 0,

    /// Filled by [FlowStepExpander] when inlining `ui.runFlow`.
    /// HUD uses it to prefix step names with the parent subflow.
    this.group,

    /// Skip this step (and optionally its group) when the condition fails.
    this.when,

    /// Run the handler multiple times within this step.
    this.repeat,

    /// How long this step's handler may take before the step is failed.
    /// Overrides [UiFlowConfig.stepTimeout], which is null by default.
    this.timeoutSeconds,
  });

  final String id;
  final String name;
  final String action;
  final Map<String, dynamic> params;
  final Map<String, String> extract;
  final List<FlowStepRequire> require;
  final List<FlowStepRequire> expect;
  final bool continueOnFail;
  final bool alwaysRun;
  final int retry;
  final String? group;
  final FlowStepWhen? when;
  final FlowStepRepeat? repeat;
  final num? timeoutSeconds;

  FlowStep copyWith({
    String? id,
    String? name,
    String? action,
    Map<String, dynamic>? params,
    Map<String, String>? extract,
    List<FlowStepRequire>? require,
    List<FlowStepRequire>? expect,
    bool? continueOnFail,
    bool? alwaysRun,
    int? retry,
    Object? group = _unset,
    Object? when = _unset,
    Object? repeat = _unset,
    Object? timeoutSeconds = _unset,
  }) {
    return FlowStep(
      id: id ?? this.id,
      name: name ?? this.name,
      action: action ?? this.action,
      params: params ?? this.params,
      extract: extract ?? this.extract,
      require: require ?? this.require,
      expect: expect ?? this.expect,
      continueOnFail: continueOnFail ?? this.continueOnFail,
      alwaysRun: alwaysRun ?? this.alwaysRun,
      retry: retry ?? this.retry,
      group: identical(group, _unset) ? this.group : group as String?,
      when: identical(when, _unset) ? this.when : when as FlowStepWhen?,
      repeat: identical(repeat, _unset)
          ? this.repeat
          : repeat as FlowStepRepeat?,
      timeoutSeconds: identical(timeoutSeconds, _unset)
          ? this.timeoutSeconds
          : timeoutSeconds as num?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is FlowStep &&
            other.id == id &&
            other.name == name &&
            other.action == action &&
            mapEquals(other.params, params) &&
            mapEquals(other.extract, extract) &&
            listEquals(other.require, require) &&
            listEquals(other.expect, expect) &&
            other.continueOnFail == continueOnFail &&
            other.alwaysRun == alwaysRun &&
            other.retry == retry &&
            other.group == group &&
            other.when == when &&
            other.repeat == repeat &&
            other.timeoutSeconds == timeoutSeconds;
  }

  @override
  int get hashCode => Object.hash(
    id,
    name,
    action,
    _mapHash(params),
    _mapHash(extract),
    Object.hashAll(require),
    Object.hashAll(expect),
    continueOnFail,
    alwaysRun,
    retry,
    group,
    when,
    repeat,
    timeoutSeconds,
  );
}

extension FlowStepJson on FlowStep {
  static FlowStep fromJson(Map<String, dynamic> json) => FlowStep(
    id: json['id'] as String,
    name: json['name'] as String,
    action: json['action'] as String,
    params: Map<String, dynamic>.from(
      (json['params'] as Map<String, dynamic>?) ?? {},
    ),
    extract: ((json['extract'] as Map<String, dynamic>?) ?? {}).map(
      (k, v) => MapEntry(k, v as String),
    ),
    require: ((json['require'] as List<dynamic>?) ?? [])
        .map(
          (rule) => FlowStepRequireJson.fromJson(rule as Map<String, dynamic>),
        )
        .toList(),
    expect: ((json['expect'] as List<dynamic>?) ?? [])
        .map(
          (rule) => FlowStepRequireJson.fromJson(rule as Map<String, dynamic>),
        )
        .toList(),
    continueOnFail: json['continueOnFail'] as bool? ?? false,
    alwaysRun: json['alwaysRun'] as bool? ?? false,
    retry: (json['retry'] as num?)?.toInt() ?? 0,
    group: json['group'] as String?,
    when: FlowStepWhenJson.fromJson(
      json['when'] is Map
          ? Map<String, dynamic>.from(json['when'] as Map)
          : null,
    ),
    repeat: FlowStepRepeatJson.fromJson(
      json['repeat'] is Map
          ? Map<String, dynamic>.from(json['repeat'] as Map)
          : null,
    ),
    timeoutSeconds: json['timeoutSeconds'] as num?,
  );
}

const Object _unset = Object();

/// Order-independent like [mapEquals]. Hashing `map.entries` directly is
/// unstable: [MapEntry] has identity hashCode and each walk makes new ones.
int _mapHash(Map<String, Object?> map) => Object.hashAllUnordered(
  map.entries.map((e) => Object.hash(e.key, e.value)),
);
