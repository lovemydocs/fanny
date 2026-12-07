import 'package:freezed_annotation/freezed_annotation.dart';

part 'flow_definition.freezed.dart';

/// Execution layer for Fanny flows. Feature grouping uses [FlowDefinition.domain].
abstract final class FlowLayer {
  static const mw = 'mw';
  static const ui = 'ui';
}

@freezed
abstract class FlowDefinition with _$FlowDefinition {
  const factory FlowDefinition({
    required String id,
    required String name,
    @Default('') String description,

    /// Feature taxonomy shared by API and UI flows (`checkout`, `settings`).
    @Default('general') String domain,

    /// How the flow runs: API/handlers (`mw`) or live UI (`ui`).
    @Default(FlowLayer.mw) String layer,
    @Default(false) bool mutates,

    /// When true, Run All skips this flow. Still runnable individually.
    @Default(false) bool excludeFromRunAll,

    /// Hidden from the list and Run All; still resolvable via ui.runFlow.
    @Default(false) bool hidden,
    required List<FlowStep> steps,
  }) = _FlowDefinition;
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

@freezed
abstract class FlowStepRequire with _$FlowStepRequire {
  const factory FlowStepRequire({
    required String path,
    Object? equals,
    bool? notEmpty,
    num? min,
    String? contains,
    String? message,
  }) = _FlowStepRequire;
}

extension FlowStepRequireJson on FlowStepRequire {
  static FlowStepRequire fromJson(Map<String, dynamic> json) => FlowStepRequire(
    path: json['path'] as String,
    equals: json['equals'],
    notEmpty: json['notEmpty'] as bool?,
    min: json['min'] as num?,
    contains: json['contains'] as String?,
    message: json['message'] as String?,
  );
}

/// Conditional gate before a step runs (Maestro-style `when`).
@freezed
abstract class FlowStepWhen with _$FlowStepWhen {
  const factory FlowStepWhen({
    /// Run only if this finder is visible.
    Map<String, dynamic>? visible,

    /// Run only if this finder is not visible.
    Map<String, dynamic>? notVisible,

    /// When the condition fails, also skip later steps that share [FlowStep.group].
    @Default(false) bool skipGroup,

    /// Seconds to wait for the condition (0 = current frame only).
    @Default(0) int timeoutSeconds,
  }) = _FlowStepWhen;
}

extension FlowStepWhenJson on FlowStepWhen {
  static FlowStepWhen? fromJson(Map<String, dynamic>? json) {
    if (json == null) return null;
    final visible = json['visible'];
    final notVisible = json['notVisible'];
    return FlowStepWhen(
      visible: visible is Map ? Map<String, dynamic>.from(visible) : null,
      notVisible: notVisible is Map
          ? Map<String, dynamic>.from(notVisible)
          : null,
      skipGroup: json['skipGroup'] as bool? ?? false,
      timeoutSeconds: (json['timeoutSeconds'] as num?)?.toInt() ?? 0,
    );
  }
}

/// Repeat the step handler (Maestro-style `repeat`).
@freezed
abstract class FlowStepRepeat with _$FlowStepRepeat {
  const factory FlowStepRepeat({
    /// Fixed iteration count (N ≥ 1).
    int? times,

    /// Keep running while this finder is visible.
    Map<String, dynamic>? whileVisible,

    /// Cap for [whileVisible] loops.
    @Default(20) int max,
  }) = _FlowStepRepeat;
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

@freezed
abstract class FlowStep with _$FlowStep {
  const factory FlowStep({
    required String id,
    required String name,
    required String action,
    required Map<String, dynamic> params,
    @Default({}) Map<String, String> extract,
    @Default([]) List<FlowStepRequire> require,
    @Default([]) List<FlowStepRequire> expect,

    /// When true, a blocked or failed outcome is recorded and the flow
    /// continues with the next step.
    @Default(false) bool continueOnFail,

    /// When true, this step still runs after Stop or a hard abort.
    /// Other remaining steps are skipped.
    @Default(false) bool alwaysRun,

    /// Extra attempts after the first failure (UI timing flakes).
    /// A later success is recorded as [StepOutcome.flaky].
    @Default(0) int retry,

    /// Filled by [FlowStepExpander] when inlining `ui.runFlow`.
    /// HUD uses it to prefix step names with the parent subflow.
    String? group,

    /// Skip this step (and optionally its group) when the condition fails.
    FlowStepWhen? when,

    /// Run the handler multiple times within this step.
    FlowStepRepeat? repeat,
  }) = _FlowStep;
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
  );
}
