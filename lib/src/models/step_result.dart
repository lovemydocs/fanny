import 'dart:typed_data';

import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:fanny/src/models/step_outcome.dart';

part 'step_result.freezed.dart';

@freezed
abstract class StepResult with _$StepResult {
  const factory StepResult({
    required Map<String, dynamic> rawResult,
    required Map<String, dynamic> extracted,
    @Default({}) Map<String, dynamic> resolvedParams,
    @Default([]) List<String> curlCommands,
    Duration? duration,
    String? errorMessage,
    @Default(StepOutcome.success) StepOutcome outcome,

    /// PNG of the live frame (UI steps: success filmstrip or failure after).
    Uint8List? screenshot,

    /// PNG captured just before the UI action (failures only).
    Uint8List? beforeScreenshot,

    /// Match rect in logical pixels: left, top, width, height.
    Map<String, double>? targetRect,

    /// Other matches when the finder was ambiguous.
    @Default([]) List<Map<String, dynamic>> matchCandidates,

    /// Hittable ValueKey values visible when a UI step failed.
    @Default([]) List<String> visibleKeys,

    /// On-screen Text strings when a UI step failed (dialogs included).
    @Default([]) List<String> visibleTexts,
  }) = _StepResult;
}
