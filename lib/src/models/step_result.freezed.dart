// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'step_result.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$StepResult {

 Map<String, dynamic> get rawResult; Map<String, dynamic> get extracted; Map<String, dynamic> get resolvedParams; List<String> get curlCommands; Duration? get duration; String? get errorMessage; StepOutcome get outcome;/// PNG of the live frame (UI steps: success filmstrip or failure after).
 Uint8List? get screenshot;/// PNG captured just before the UI action (failures only).
 Uint8List? get beforeScreenshot;/// Match rect in logical pixels: left, top, width, height.
 Map<String, double>? get targetRect;/// Other matches when the finder was ambiguous.
 List<Map<String, dynamic>> get matchCandidates;/// Hittable ValueKey values visible when a UI step failed.
 List<String> get visibleKeys;/// On-screen Text strings when a UI step failed (dialogs included).
 List<String> get visibleTexts;
/// Create a copy of StepResult
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StepResultCopyWith<StepResult> get copyWith => _$StepResultCopyWithImpl<StepResult>(this as StepResult, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StepResult&&const DeepCollectionEquality().equals(other.rawResult, rawResult)&&const DeepCollectionEquality().equals(other.extracted, extracted)&&const DeepCollectionEquality().equals(other.resolvedParams, resolvedParams)&&const DeepCollectionEquality().equals(other.curlCommands, curlCommands)&&(identical(other.duration, duration) || other.duration == duration)&&(identical(other.errorMessage, errorMessage) || other.errorMessage == errorMessage)&&(identical(other.outcome, outcome) || other.outcome == outcome)&&const DeepCollectionEquality().equals(other.screenshot, screenshot)&&const DeepCollectionEquality().equals(other.beforeScreenshot, beforeScreenshot)&&const DeepCollectionEquality().equals(other.targetRect, targetRect)&&const DeepCollectionEquality().equals(other.matchCandidates, matchCandidates)&&const DeepCollectionEquality().equals(other.visibleKeys, visibleKeys)&&const DeepCollectionEquality().equals(other.visibleTexts, visibleTexts));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(rawResult),const DeepCollectionEquality().hash(extracted),const DeepCollectionEquality().hash(resolvedParams),const DeepCollectionEquality().hash(curlCommands),duration,errorMessage,outcome,const DeepCollectionEquality().hash(screenshot),const DeepCollectionEquality().hash(beforeScreenshot),const DeepCollectionEquality().hash(targetRect),const DeepCollectionEquality().hash(matchCandidates),const DeepCollectionEquality().hash(visibleKeys),const DeepCollectionEquality().hash(visibleTexts));

@override
String toString() {
  return 'StepResult(rawResult: $rawResult, extracted: $extracted, resolvedParams: $resolvedParams, curlCommands: $curlCommands, duration: $duration, errorMessage: $errorMessage, outcome: $outcome, screenshot: $screenshot, beforeScreenshot: $beforeScreenshot, targetRect: $targetRect, matchCandidates: $matchCandidates, visibleKeys: $visibleKeys, visibleTexts: $visibleTexts)';
}


}

/// @nodoc
abstract mixin class $StepResultCopyWith<$Res>  {
  factory $StepResultCopyWith(StepResult value, $Res Function(StepResult) _then) = _$StepResultCopyWithImpl;
@useResult
$Res call({
 Map<String, dynamic> rawResult, Map<String, dynamic> extracted, Map<String, dynamic> resolvedParams, List<String> curlCommands, Duration? duration, String? errorMessage, StepOutcome outcome, Uint8List? screenshot, Uint8List? beforeScreenshot, Map<String, double>? targetRect, List<Map<String, dynamic>> matchCandidates, List<String> visibleKeys, List<String> visibleTexts
});




}
/// @nodoc
class _$StepResultCopyWithImpl<$Res>
    implements $StepResultCopyWith<$Res> {
  _$StepResultCopyWithImpl(this._self, this._then);

  final StepResult _self;
  final $Res Function(StepResult) _then;

/// Create a copy of StepResult
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? rawResult = null,Object? extracted = null,Object? resolvedParams = null,Object? curlCommands = null,Object? duration = freezed,Object? errorMessage = freezed,Object? outcome = null,Object? screenshot = freezed,Object? beforeScreenshot = freezed,Object? targetRect = freezed,Object? matchCandidates = null,Object? visibleKeys = null,Object? visibleTexts = null,}) {
  return _then(_self.copyWith(
rawResult: null == rawResult ? _self.rawResult : rawResult // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,extracted: null == extracted ? _self.extracted : extracted // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,resolvedParams: null == resolvedParams ? _self.resolvedParams : resolvedParams // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,curlCommands: null == curlCommands ? _self.curlCommands : curlCommands // ignore: cast_nullable_to_non_nullable
as List<String>,duration: freezed == duration ? _self.duration : duration // ignore: cast_nullable_to_non_nullable
as Duration?,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as StepOutcome,screenshot: freezed == screenshot ? _self.screenshot : screenshot // ignore: cast_nullable_to_non_nullable
as Uint8List?,beforeScreenshot: freezed == beforeScreenshot ? _self.beforeScreenshot : beforeScreenshot // ignore: cast_nullable_to_non_nullable
as Uint8List?,targetRect: freezed == targetRect ? _self.targetRect : targetRect // ignore: cast_nullable_to_non_nullable
as Map<String, double>?,matchCandidates: null == matchCandidates ? _self.matchCandidates : matchCandidates // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,visibleKeys: null == visibleKeys ? _self.visibleKeys : visibleKeys // ignore: cast_nullable_to_non_nullable
as List<String>,visibleTexts: null == visibleTexts ? _self.visibleTexts : visibleTexts // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [StepResult].
extension StepResultPatterns on StepResult {
/// A variant of `map` that fallback to returning `orElse`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StepResult value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StepResult() when $default != null:
return $default(_that);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// Callbacks receives the raw object, upcasted.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case final Subclass2 value:
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StepResult value)  $default,){
final _that = this;
switch (_that) {
case _StepResult():
return $default(_that);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `map` that fallback to returning `null`.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case final Subclass value:
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StepResult value)?  $default,){
final _that = this;
switch (_that) {
case _StepResult() when $default != null:
return $default(_that);case _:
  return null;

}
}
/// A variant of `when` that fallback to an `orElse` callback.
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return orElse();
/// }
/// ```

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<String, dynamic> rawResult,  Map<String, dynamic> extracted,  Map<String, dynamic> resolvedParams,  List<String> curlCommands,  Duration? duration,  String? errorMessage,  StepOutcome outcome,  Uint8List? screenshot,  Uint8List? beforeScreenshot,  Map<String, double>? targetRect,  List<Map<String, dynamic>> matchCandidates,  List<String> visibleKeys,  List<String> visibleTexts)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StepResult() when $default != null:
return $default(_that.rawResult,_that.extracted,_that.resolvedParams,_that.curlCommands,_that.duration,_that.errorMessage,_that.outcome,_that.screenshot,_that.beforeScreenshot,_that.targetRect,_that.matchCandidates,_that.visibleKeys,_that.visibleTexts);case _:
  return orElse();

}
}
/// A `switch`-like method, using callbacks.
///
/// As opposed to `map`, this offers destructuring.
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case Subclass2(:final field2):
///     return ...;
/// }
/// ```

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<String, dynamic> rawResult,  Map<String, dynamic> extracted,  Map<String, dynamic> resolvedParams,  List<String> curlCommands,  Duration? duration,  String? errorMessage,  StepOutcome outcome,  Uint8List? screenshot,  Uint8List? beforeScreenshot,  Map<String, double>? targetRect,  List<Map<String, dynamic>> matchCandidates,  List<String> visibleKeys,  List<String> visibleTexts)  $default,) {final _that = this;
switch (_that) {
case _StepResult():
return $default(_that.rawResult,_that.extracted,_that.resolvedParams,_that.curlCommands,_that.duration,_that.errorMessage,_that.outcome,_that.screenshot,_that.beforeScreenshot,_that.targetRect,_that.matchCandidates,_that.visibleKeys,_that.visibleTexts);case _:
  throw StateError('Unexpected subclass');

}
}
/// A variant of `when` that fallback to returning `null`
///
/// It is equivalent to doing:
/// ```dart
/// switch (sealedClass) {
///   case Subclass(:final field):
///     return ...;
///   case _:
///     return null;
/// }
/// ```

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<String, dynamic> rawResult,  Map<String, dynamic> extracted,  Map<String, dynamic> resolvedParams,  List<String> curlCommands,  Duration? duration,  String? errorMessage,  StepOutcome outcome,  Uint8List? screenshot,  Uint8List? beforeScreenshot,  Map<String, double>? targetRect,  List<Map<String, dynamic>> matchCandidates,  List<String> visibleKeys,  List<String> visibleTexts)?  $default,) {final _that = this;
switch (_that) {
case _StepResult() when $default != null:
return $default(_that.rawResult,_that.extracted,_that.resolvedParams,_that.curlCommands,_that.duration,_that.errorMessage,_that.outcome,_that.screenshot,_that.beforeScreenshot,_that.targetRect,_that.matchCandidates,_that.visibleKeys,_that.visibleTexts);case _:
  return null;

}
}

}

/// @nodoc


class _StepResult implements StepResult {
  const _StepResult({required final  Map<String, dynamic> rawResult, required final  Map<String, dynamic> extracted, final  Map<String, dynamic> resolvedParams = const {}, final  List<String> curlCommands = const [], this.duration, this.errorMessage, this.outcome = StepOutcome.success, this.screenshot, this.beforeScreenshot, final  Map<String, double>? targetRect, final  List<Map<String, dynamic>> matchCandidates = const [], final  List<String> visibleKeys = const [], final  List<String> visibleTexts = const []}): _rawResult = rawResult,_extracted = extracted,_resolvedParams = resolvedParams,_curlCommands = curlCommands,_targetRect = targetRect,_matchCandidates = matchCandidates,_visibleKeys = visibleKeys,_visibleTexts = visibleTexts;
  

 final  Map<String, dynamic> _rawResult;
@override Map<String, dynamic> get rawResult {
  if (_rawResult is EqualUnmodifiableMapView) return _rawResult;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_rawResult);
}

 final  Map<String, dynamic> _extracted;
@override Map<String, dynamic> get extracted {
  if (_extracted is EqualUnmodifiableMapView) return _extracted;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_extracted);
}

 final  Map<String, dynamic> _resolvedParams;
@override@JsonKey() Map<String, dynamic> get resolvedParams {
  if (_resolvedParams is EqualUnmodifiableMapView) return _resolvedParams;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_resolvedParams);
}

 final  List<String> _curlCommands;
@override@JsonKey() List<String> get curlCommands {
  if (_curlCommands is EqualUnmodifiableListView) return _curlCommands;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_curlCommands);
}

@override final  Duration? duration;
@override final  String? errorMessage;
@override@JsonKey() final  StepOutcome outcome;
/// PNG of the live frame (UI steps: success filmstrip or failure after).
@override final  Uint8List? screenshot;
/// PNG captured just before the UI action (failures only).
@override final  Uint8List? beforeScreenshot;
/// Match rect in logical pixels: left, top, width, height.
 final  Map<String, double>? _targetRect;
/// Match rect in logical pixels: left, top, width, height.
@override Map<String, double>? get targetRect {
  final value = _targetRect;
  if (value == null) return null;
  if (_targetRect is EqualUnmodifiableMapView) return _targetRect;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

/// Other matches when the finder was ambiguous.
 final  List<Map<String, dynamic>> _matchCandidates;
/// Other matches when the finder was ambiguous.
@override@JsonKey() List<Map<String, dynamic>> get matchCandidates {
  if (_matchCandidates is EqualUnmodifiableListView) return _matchCandidates;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_matchCandidates);
}

/// Hittable ValueKey values visible when a UI step failed.
 final  List<String> _visibleKeys;
/// Hittable ValueKey values visible when a UI step failed.
@override@JsonKey() List<String> get visibleKeys {
  if (_visibleKeys is EqualUnmodifiableListView) return _visibleKeys;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_visibleKeys);
}

/// On-screen Text strings when a UI step failed (dialogs included).
 final  List<String> _visibleTexts;
/// On-screen Text strings when a UI step failed (dialogs included).
@override@JsonKey() List<String> get visibleTexts {
  if (_visibleTexts is EqualUnmodifiableListView) return _visibleTexts;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_visibleTexts);
}


/// Create a copy of StepResult
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StepResultCopyWith<_StepResult> get copyWith => __$StepResultCopyWithImpl<_StepResult>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _StepResult&&const DeepCollectionEquality().equals(other._rawResult, _rawResult)&&const DeepCollectionEquality().equals(other._extracted, _extracted)&&const DeepCollectionEquality().equals(other._resolvedParams, _resolvedParams)&&const DeepCollectionEquality().equals(other._curlCommands, _curlCommands)&&(identical(other.duration, duration) || other.duration == duration)&&(identical(other.errorMessage, errorMessage) || other.errorMessage == errorMessage)&&(identical(other.outcome, outcome) || other.outcome == outcome)&&const DeepCollectionEquality().equals(other.screenshot, screenshot)&&const DeepCollectionEquality().equals(other.beforeScreenshot, beforeScreenshot)&&const DeepCollectionEquality().equals(other._targetRect, _targetRect)&&const DeepCollectionEquality().equals(other._matchCandidates, _matchCandidates)&&const DeepCollectionEquality().equals(other._visibleKeys, _visibleKeys)&&const DeepCollectionEquality().equals(other._visibleTexts, _visibleTexts));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_rawResult),const DeepCollectionEquality().hash(_extracted),const DeepCollectionEquality().hash(_resolvedParams),const DeepCollectionEquality().hash(_curlCommands),duration,errorMessage,outcome,const DeepCollectionEquality().hash(screenshot),const DeepCollectionEquality().hash(beforeScreenshot),const DeepCollectionEquality().hash(_targetRect),const DeepCollectionEquality().hash(_matchCandidates),const DeepCollectionEquality().hash(_visibleKeys),const DeepCollectionEquality().hash(_visibleTexts));

@override
String toString() {
  return 'StepResult(rawResult: $rawResult, extracted: $extracted, resolvedParams: $resolvedParams, curlCommands: $curlCommands, duration: $duration, errorMessage: $errorMessage, outcome: $outcome, screenshot: $screenshot, beforeScreenshot: $beforeScreenshot, targetRect: $targetRect, matchCandidates: $matchCandidates, visibleKeys: $visibleKeys, visibleTexts: $visibleTexts)';
}


}

/// @nodoc
abstract mixin class _$StepResultCopyWith<$Res> implements $StepResultCopyWith<$Res> {
  factory _$StepResultCopyWith(_StepResult value, $Res Function(_StepResult) _then) = __$StepResultCopyWithImpl;
@override @useResult
$Res call({
 Map<String, dynamic> rawResult, Map<String, dynamic> extracted, Map<String, dynamic> resolvedParams, List<String> curlCommands, Duration? duration, String? errorMessage, StepOutcome outcome, Uint8List? screenshot, Uint8List? beforeScreenshot, Map<String, double>? targetRect, List<Map<String, dynamic>> matchCandidates, List<String> visibleKeys, List<String> visibleTexts
});




}
/// @nodoc
class __$StepResultCopyWithImpl<$Res>
    implements _$StepResultCopyWith<$Res> {
  __$StepResultCopyWithImpl(this._self, this._then);

  final _StepResult _self;
  final $Res Function(_StepResult) _then;

/// Create a copy of StepResult
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? rawResult = null,Object? extracted = null,Object? resolvedParams = null,Object? curlCommands = null,Object? duration = freezed,Object? errorMessage = freezed,Object? outcome = null,Object? screenshot = freezed,Object? beforeScreenshot = freezed,Object? targetRect = freezed,Object? matchCandidates = null,Object? visibleKeys = null,Object? visibleTexts = null,}) {
  return _then(_StepResult(
rawResult: null == rawResult ? _self._rawResult : rawResult // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,extracted: null == extracted ? _self._extracted : extracted // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,resolvedParams: null == resolvedParams ? _self._resolvedParams : resolvedParams // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,curlCommands: null == curlCommands ? _self._curlCommands : curlCommands // ignore: cast_nullable_to_non_nullable
as List<String>,duration: freezed == duration ? _self.duration : duration // ignore: cast_nullable_to_non_nullable
as Duration?,errorMessage: freezed == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String?,outcome: null == outcome ? _self.outcome : outcome // ignore: cast_nullable_to_non_nullable
as StepOutcome,screenshot: freezed == screenshot ? _self.screenshot : screenshot // ignore: cast_nullable_to_non_nullable
as Uint8List?,beforeScreenshot: freezed == beforeScreenshot ? _self.beforeScreenshot : beforeScreenshot // ignore: cast_nullable_to_non_nullable
as Uint8List?,targetRect: freezed == targetRect ? _self._targetRect : targetRect // ignore: cast_nullable_to_non_nullable
as Map<String, double>?,matchCandidates: null == matchCandidates ? _self._matchCandidates : matchCandidates // ignore: cast_nullable_to_non_nullable
as List<Map<String, dynamic>>,visibleKeys: null == visibleKeys ? _self._visibleKeys : visibleKeys // ignore: cast_nullable_to_non_nullable
as List<String>,visibleTexts: null == visibleTexts ? _self._visibleTexts : visibleTexts // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}

// dart format on
