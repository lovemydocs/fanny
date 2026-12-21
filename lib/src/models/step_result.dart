import 'package:flutter/foundation.dart';
import 'package:fanny/src/engine/selector_repair.dart';
import 'package:fanny/src/models/step_outcome.dart';

final class StepResult {
  const StepResult({
    required this.rawResult,
    required this.extracted,
    this.resolvedParams = const {},
    this.curlCommands = const [],
    this.duration,
    this.errorMessage,
    this.outcome = StepOutcome.success,

    /// PNG of the live frame (UI steps: success filmstrip or failure after).
    this.screenshot,

    /// PNG captured just before the UI action (failures only).
    this.beforeScreenshot,

    /// Match rect in logical pixels: left, top, width, height.
    this.targetRect,

    /// Other matches when the finder was ambiguous.
    this.matchCandidates = const [],

    /// Hittable ValueKey values visible when a UI step failed.
    this.visibleKeys = const [],

    /// On-screen Text strings when a UI step failed (dialogs included).
    this.visibleTexts = const [],

    /// Finder-ready screen outline lines when a UI step failed.
    this.screenLines = const [],
    this.selectorRepair,
  });

  final Map<String, dynamic> rawResult;
  final Map<String, dynamic> extracted;
  final Map<String, dynamic> resolvedParams;
  final List<String> curlCommands;
  final Duration? duration;
  final String? errorMessage;
  final StepOutcome outcome;
  final Uint8List? screenshot;
  final Uint8List? beforeScreenshot;
  final Map<String, double>? targetRect;
  final List<Map<String, dynamic>> matchCandidates;
  final List<String> visibleKeys;
  final List<String> visibleTexts;
  final List<String> screenLines;
  final SelectorRepair? selectorRepair;

  StepResult copyWith({
    Map<String, dynamic>? rawResult,
    Map<String, dynamic>? extracted,
    Map<String, dynamic>? resolvedParams,
    List<String>? curlCommands,
    Object? duration = _unset,
    Object? errorMessage = _unset,
    StepOutcome? outcome,
    Object? screenshot = _unset,
    Object? beforeScreenshot = _unset,
    Object? targetRect = _unset,
    List<Map<String, dynamic>>? matchCandidates,
    List<String>? visibleKeys,
    List<String>? visibleTexts,
    List<String>? screenLines,
    Object? selectorRepair = _unset,
  }) {
    return StepResult(
      rawResult: rawResult ?? this.rawResult,
      extracted: extracted ?? this.extracted,
      resolvedParams: resolvedParams ?? this.resolvedParams,
      curlCommands: curlCommands ?? this.curlCommands,
      duration: identical(duration, _unset)
          ? this.duration
          : duration as Duration?,
      errorMessage: identical(errorMessage, _unset)
          ? this.errorMessage
          : errorMessage as String?,
      outcome: outcome ?? this.outcome,
      screenshot: identical(screenshot, _unset)
          ? this.screenshot
          : screenshot as Uint8List?,
      beforeScreenshot: identical(beforeScreenshot, _unset)
          ? this.beforeScreenshot
          : beforeScreenshot as Uint8List?,
      targetRect: identical(targetRect, _unset)
          ? this.targetRect
          : targetRect as Map<String, double>?,
      matchCandidates: matchCandidates ?? this.matchCandidates,
      visibleKeys: visibleKeys ?? this.visibleKeys,
      visibleTexts: visibleTexts ?? this.visibleTexts,
      screenLines: screenLines ?? this.screenLines,
      selectorRepair: identical(selectorRepair, _unset)
          ? this.selectorRepair
          : selectorRepair as SelectorRepair?,
    );
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        other is StepResult &&
            mapEquals(other.rawResult, rawResult) &&
            mapEquals(other.extracted, extracted) &&
            mapEquals(other.resolvedParams, resolvedParams) &&
            listEquals(other.curlCommands, curlCommands) &&
            other.duration == duration &&
            other.errorMessage == errorMessage &&
            other.outcome == outcome &&
            _bytesEqual(other.screenshot, screenshot) &&
            _bytesEqual(other.beforeScreenshot, beforeScreenshot) &&
            mapEquals(other.targetRect, targetRect) &&
            listEquals(other.matchCandidates, matchCandidates) &&
            listEquals(other.visibleKeys, visibleKeys) &&
            listEquals(other.visibleTexts, visibleTexts) &&
            listEquals(other.screenLines, screenLines) &&
            other.selectorRepair == selectorRepair;
  }

  @override
  int get hashCode => Object.hash(
    Object.hashAll(rawResult.entries),
    Object.hashAll(extracted.entries),
    Object.hashAll(resolvedParams.entries),
    Object.hashAll(curlCommands),
    duration,
    errorMessage,
    outcome,
    screenshot == null ? null : Object.hashAll(screenshot!),
    beforeScreenshot == null ? null : Object.hashAll(beforeScreenshot!),
    targetRect == null ? null : Object.hashAll(targetRect!.entries),
    Object.hashAll(matchCandidates),
    Object.hashAll(visibleKeys),
    Object.hashAll(visibleTexts),
    Object.hashAll(screenLines),
    selectorRepair,
  );
}

bool _bytesEqual(Uint8List? a, Uint8List? b) {
  if (identical(a, b)) return true;
  if (a == null || b == null) return false;
  if (a.length != b.length) return false;
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) return false;
  }
  return true;
}

const Object _unset = Object();
