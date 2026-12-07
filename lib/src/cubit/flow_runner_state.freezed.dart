// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'flow_runner_state.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$FlowRunnerState {





@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowRunnerState);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'FlowRunnerState()';
}


}

/// @nodoc
class $FlowRunnerStateCopyWith<$Res>  {
$FlowRunnerStateCopyWith(FlowRunnerState _, $Res Function(FlowRunnerState) __);
}


/// Adds pattern-matching-related methods to [FlowRunnerState].
extension FlowRunnerStatePatterns on FlowRunnerState {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>({TResult Function( FlowRunnerStateIdle value)?  idle,TResult Function( FlowRunnerStateRunning value)?  running,TResult Function( FlowRunnerStateStepCompleted value)?  stepCompleted,TResult Function( FlowRunnerStateFlowCompleted value)?  flowCompleted,TResult Function( FlowRunnerStateError value)?  error,required TResult orElse(),}){
final _that = this;
switch (_that) {
case FlowRunnerStateIdle() when idle != null:
return idle(_that);case FlowRunnerStateRunning() when running != null:
return running(_that);case FlowRunnerStateStepCompleted() when stepCompleted != null:
return stepCompleted(_that);case FlowRunnerStateFlowCompleted() when flowCompleted != null:
return flowCompleted(_that);case FlowRunnerStateError() when error != null:
return error(_that);case _:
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

@optionalTypeArgs TResult map<TResult extends Object?>({required TResult Function( FlowRunnerStateIdle value)  idle,required TResult Function( FlowRunnerStateRunning value)  running,required TResult Function( FlowRunnerStateStepCompleted value)  stepCompleted,required TResult Function( FlowRunnerStateFlowCompleted value)  flowCompleted,required TResult Function( FlowRunnerStateError value)  error,}){
final _that = this;
switch (_that) {
case FlowRunnerStateIdle():
return idle(_that);case FlowRunnerStateRunning():
return running(_that);case FlowRunnerStateStepCompleted():
return stepCompleted(_that);case FlowRunnerStateFlowCompleted():
return flowCompleted(_that);case FlowRunnerStateError():
return error(_that);}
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>({TResult? Function( FlowRunnerStateIdle value)?  idle,TResult? Function( FlowRunnerStateRunning value)?  running,TResult? Function( FlowRunnerStateStepCompleted value)?  stepCompleted,TResult? Function( FlowRunnerStateFlowCompleted value)?  flowCompleted,TResult? Function( FlowRunnerStateError value)?  error,}){
final _that = this;
switch (_that) {
case FlowRunnerStateIdle() when idle != null:
return idle(_that);case FlowRunnerStateRunning() when running != null:
return running(_that);case FlowRunnerStateStepCompleted() when stepCompleted != null:
return stepCompleted(_that);case FlowRunnerStateFlowCompleted() when flowCompleted != null:
return flowCompleted(_that);case FlowRunnerStateError() when error != null:
return error(_that);case _:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>({TResult Function()?  idle,TResult Function( FlowDefinition flow,  int currentStepIndex,  List<StepResult> completedSteps)?  running,TResult Function( FlowDefinition flow,  int completedStepIndex,  List<StepResult> completedSteps)?  stepCompleted,TResult Function( FlowDefinition flow,  List<StepResult> completedSteps)?  flowCompleted,TResult Function( FlowDefinition flow,  int failedStepIndex,  List<StepResult> completedSteps,  String errorMessage)?  error,required TResult orElse(),}) {final _that = this;
switch (_that) {
case FlowRunnerStateIdle() when idle != null:
return idle();case FlowRunnerStateRunning() when running != null:
return running(_that.flow,_that.currentStepIndex,_that.completedSteps);case FlowRunnerStateStepCompleted() when stepCompleted != null:
return stepCompleted(_that.flow,_that.completedStepIndex,_that.completedSteps);case FlowRunnerStateFlowCompleted() when flowCompleted != null:
return flowCompleted(_that.flow,_that.completedSteps);case FlowRunnerStateError() when error != null:
return error(_that.flow,_that.failedStepIndex,_that.completedSteps,_that.errorMessage);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>({required TResult Function()  idle,required TResult Function( FlowDefinition flow,  int currentStepIndex,  List<StepResult> completedSteps)  running,required TResult Function( FlowDefinition flow,  int completedStepIndex,  List<StepResult> completedSteps)  stepCompleted,required TResult Function( FlowDefinition flow,  List<StepResult> completedSteps)  flowCompleted,required TResult Function( FlowDefinition flow,  int failedStepIndex,  List<StepResult> completedSteps,  String errorMessage)  error,}) {final _that = this;
switch (_that) {
case FlowRunnerStateIdle():
return idle();case FlowRunnerStateRunning():
return running(_that.flow,_that.currentStepIndex,_that.completedSteps);case FlowRunnerStateStepCompleted():
return stepCompleted(_that.flow,_that.completedStepIndex,_that.completedSteps);case FlowRunnerStateFlowCompleted():
return flowCompleted(_that.flow,_that.completedSteps);case FlowRunnerStateError():
return error(_that.flow,_that.failedStepIndex,_that.completedSteps,_that.errorMessage);}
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>({TResult? Function()?  idle,TResult? Function( FlowDefinition flow,  int currentStepIndex,  List<StepResult> completedSteps)?  running,TResult? Function( FlowDefinition flow,  int completedStepIndex,  List<StepResult> completedSteps)?  stepCompleted,TResult? Function( FlowDefinition flow,  List<StepResult> completedSteps)?  flowCompleted,TResult? Function( FlowDefinition flow,  int failedStepIndex,  List<StepResult> completedSteps,  String errorMessage)?  error,}) {final _that = this;
switch (_that) {
case FlowRunnerStateIdle() when idle != null:
return idle();case FlowRunnerStateRunning() when running != null:
return running(_that.flow,_that.currentStepIndex,_that.completedSteps);case FlowRunnerStateStepCompleted() when stepCompleted != null:
return stepCompleted(_that.flow,_that.completedStepIndex,_that.completedSteps);case FlowRunnerStateFlowCompleted() when flowCompleted != null:
return flowCompleted(_that.flow,_that.completedSteps);case FlowRunnerStateError() when error != null:
return error(_that.flow,_that.failedStepIndex,_that.completedSteps,_that.errorMessage);case _:
  return null;

}
}

}

/// @nodoc


class FlowRunnerStateIdle implements FlowRunnerState {
  const FlowRunnerStateIdle();
  






@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowRunnerStateIdle);
}


@override
int get hashCode => runtimeType.hashCode;

@override
String toString() {
  return 'FlowRunnerState.idle()';
}


}




/// @nodoc


class FlowRunnerStateRunning implements FlowRunnerState {
  const FlowRunnerStateRunning({required this.flow, required this.currentStepIndex, required final  List<StepResult> completedSteps}): _completedSteps = completedSteps;
  

 final  FlowDefinition flow;
 final  int currentStepIndex;
 final  List<StepResult> _completedSteps;
 List<StepResult> get completedSteps {
  if (_completedSteps is EqualUnmodifiableListView) return _completedSteps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_completedSteps);
}


/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FlowRunnerStateRunningCopyWith<FlowRunnerStateRunning> get copyWith => _$FlowRunnerStateRunningCopyWithImpl<FlowRunnerStateRunning>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowRunnerStateRunning&&(identical(other.flow, flow) || other.flow == flow)&&(identical(other.currentStepIndex, currentStepIndex) || other.currentStepIndex == currentStepIndex)&&const DeepCollectionEquality().equals(other._completedSteps, _completedSteps));
}


@override
int get hashCode => Object.hash(runtimeType,flow,currentStepIndex,const DeepCollectionEquality().hash(_completedSteps));

@override
String toString() {
  return 'FlowRunnerState.running(flow: $flow, currentStepIndex: $currentStepIndex, completedSteps: $completedSteps)';
}


}

/// @nodoc
abstract mixin class $FlowRunnerStateRunningCopyWith<$Res> implements $FlowRunnerStateCopyWith<$Res> {
  factory $FlowRunnerStateRunningCopyWith(FlowRunnerStateRunning value, $Res Function(FlowRunnerStateRunning) _then) = _$FlowRunnerStateRunningCopyWithImpl;
@useResult
$Res call({
 FlowDefinition flow, int currentStepIndex, List<StepResult> completedSteps
});


$FlowDefinitionCopyWith<$Res> get flow;

}
/// @nodoc
class _$FlowRunnerStateRunningCopyWithImpl<$Res>
    implements $FlowRunnerStateRunningCopyWith<$Res> {
  _$FlowRunnerStateRunningCopyWithImpl(this._self, this._then);

  final FlowRunnerStateRunning _self;
  final $Res Function(FlowRunnerStateRunning) _then;

/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? flow = null,Object? currentStepIndex = null,Object? completedSteps = null,}) {
  return _then(FlowRunnerStateRunning(
flow: null == flow ? _self.flow : flow // ignore: cast_nullable_to_non_nullable
as FlowDefinition,currentStepIndex: null == currentStepIndex ? _self.currentStepIndex : currentStepIndex // ignore: cast_nullable_to_non_nullable
as int,completedSteps: null == completedSteps ? _self._completedSteps : completedSteps // ignore: cast_nullable_to_non_nullable
as List<StepResult>,
  ));
}

/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FlowDefinitionCopyWith<$Res> get flow {
  
  return $FlowDefinitionCopyWith<$Res>(_self.flow, (value) {
    return _then(_self.copyWith(flow: value));
  });
}
}

/// @nodoc


class FlowRunnerStateStepCompleted implements FlowRunnerState {
  const FlowRunnerStateStepCompleted({required this.flow, required this.completedStepIndex, required final  List<StepResult> completedSteps}): _completedSteps = completedSteps;
  

 final  FlowDefinition flow;
 final  int completedStepIndex;
 final  List<StepResult> _completedSteps;
 List<StepResult> get completedSteps {
  if (_completedSteps is EqualUnmodifiableListView) return _completedSteps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_completedSteps);
}


/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FlowRunnerStateStepCompletedCopyWith<FlowRunnerStateStepCompleted> get copyWith => _$FlowRunnerStateStepCompletedCopyWithImpl<FlowRunnerStateStepCompleted>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowRunnerStateStepCompleted&&(identical(other.flow, flow) || other.flow == flow)&&(identical(other.completedStepIndex, completedStepIndex) || other.completedStepIndex == completedStepIndex)&&const DeepCollectionEquality().equals(other._completedSteps, _completedSteps));
}


@override
int get hashCode => Object.hash(runtimeType,flow,completedStepIndex,const DeepCollectionEquality().hash(_completedSteps));

@override
String toString() {
  return 'FlowRunnerState.stepCompleted(flow: $flow, completedStepIndex: $completedStepIndex, completedSteps: $completedSteps)';
}


}

/// @nodoc
abstract mixin class $FlowRunnerStateStepCompletedCopyWith<$Res> implements $FlowRunnerStateCopyWith<$Res> {
  factory $FlowRunnerStateStepCompletedCopyWith(FlowRunnerStateStepCompleted value, $Res Function(FlowRunnerStateStepCompleted) _then) = _$FlowRunnerStateStepCompletedCopyWithImpl;
@useResult
$Res call({
 FlowDefinition flow, int completedStepIndex, List<StepResult> completedSteps
});


$FlowDefinitionCopyWith<$Res> get flow;

}
/// @nodoc
class _$FlowRunnerStateStepCompletedCopyWithImpl<$Res>
    implements $FlowRunnerStateStepCompletedCopyWith<$Res> {
  _$FlowRunnerStateStepCompletedCopyWithImpl(this._self, this._then);

  final FlowRunnerStateStepCompleted _self;
  final $Res Function(FlowRunnerStateStepCompleted) _then;

/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? flow = null,Object? completedStepIndex = null,Object? completedSteps = null,}) {
  return _then(FlowRunnerStateStepCompleted(
flow: null == flow ? _self.flow : flow // ignore: cast_nullable_to_non_nullable
as FlowDefinition,completedStepIndex: null == completedStepIndex ? _self.completedStepIndex : completedStepIndex // ignore: cast_nullable_to_non_nullable
as int,completedSteps: null == completedSteps ? _self._completedSteps : completedSteps // ignore: cast_nullable_to_non_nullable
as List<StepResult>,
  ));
}

/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FlowDefinitionCopyWith<$Res> get flow {
  
  return $FlowDefinitionCopyWith<$Res>(_self.flow, (value) {
    return _then(_self.copyWith(flow: value));
  });
}
}

/// @nodoc


class FlowRunnerStateFlowCompleted implements FlowRunnerState {
  const FlowRunnerStateFlowCompleted({required this.flow, required final  List<StepResult> completedSteps}): _completedSteps = completedSteps;
  

 final  FlowDefinition flow;
 final  List<StepResult> _completedSteps;
 List<StepResult> get completedSteps {
  if (_completedSteps is EqualUnmodifiableListView) return _completedSteps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_completedSteps);
}


/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FlowRunnerStateFlowCompletedCopyWith<FlowRunnerStateFlowCompleted> get copyWith => _$FlowRunnerStateFlowCompletedCopyWithImpl<FlowRunnerStateFlowCompleted>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowRunnerStateFlowCompleted&&(identical(other.flow, flow) || other.flow == flow)&&const DeepCollectionEquality().equals(other._completedSteps, _completedSteps));
}


@override
int get hashCode => Object.hash(runtimeType,flow,const DeepCollectionEquality().hash(_completedSteps));

@override
String toString() {
  return 'FlowRunnerState.flowCompleted(flow: $flow, completedSteps: $completedSteps)';
}


}

/// @nodoc
abstract mixin class $FlowRunnerStateFlowCompletedCopyWith<$Res> implements $FlowRunnerStateCopyWith<$Res> {
  factory $FlowRunnerStateFlowCompletedCopyWith(FlowRunnerStateFlowCompleted value, $Res Function(FlowRunnerStateFlowCompleted) _then) = _$FlowRunnerStateFlowCompletedCopyWithImpl;
@useResult
$Res call({
 FlowDefinition flow, List<StepResult> completedSteps
});


$FlowDefinitionCopyWith<$Res> get flow;

}
/// @nodoc
class _$FlowRunnerStateFlowCompletedCopyWithImpl<$Res>
    implements $FlowRunnerStateFlowCompletedCopyWith<$Res> {
  _$FlowRunnerStateFlowCompletedCopyWithImpl(this._self, this._then);

  final FlowRunnerStateFlowCompleted _self;
  final $Res Function(FlowRunnerStateFlowCompleted) _then;

/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? flow = null,Object? completedSteps = null,}) {
  return _then(FlowRunnerStateFlowCompleted(
flow: null == flow ? _self.flow : flow // ignore: cast_nullable_to_non_nullable
as FlowDefinition,completedSteps: null == completedSteps ? _self._completedSteps : completedSteps // ignore: cast_nullable_to_non_nullable
as List<StepResult>,
  ));
}

/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FlowDefinitionCopyWith<$Res> get flow {
  
  return $FlowDefinitionCopyWith<$Res>(_self.flow, (value) {
    return _then(_self.copyWith(flow: value));
  });
}
}

/// @nodoc


class FlowRunnerStateError implements FlowRunnerState {
  const FlowRunnerStateError({required this.flow, required this.failedStepIndex, required final  List<StepResult> completedSteps, required this.errorMessage}): _completedSteps = completedSteps;
  

 final  FlowDefinition flow;
 final  int failedStepIndex;
 final  List<StepResult> _completedSteps;
 List<StepResult> get completedSteps {
  if (_completedSteps is EqualUnmodifiableListView) return _completedSteps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_completedSteps);
}

 final  String errorMessage;

/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FlowRunnerStateErrorCopyWith<FlowRunnerStateError> get copyWith => _$FlowRunnerStateErrorCopyWithImpl<FlowRunnerStateError>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowRunnerStateError&&(identical(other.flow, flow) || other.flow == flow)&&(identical(other.failedStepIndex, failedStepIndex) || other.failedStepIndex == failedStepIndex)&&const DeepCollectionEquality().equals(other._completedSteps, _completedSteps)&&(identical(other.errorMessage, errorMessage) || other.errorMessage == errorMessage));
}


@override
int get hashCode => Object.hash(runtimeType,flow,failedStepIndex,const DeepCollectionEquality().hash(_completedSteps),errorMessage);

@override
String toString() {
  return 'FlowRunnerState.error(flow: $flow, failedStepIndex: $failedStepIndex, completedSteps: $completedSteps, errorMessage: $errorMessage)';
}


}

/// @nodoc
abstract mixin class $FlowRunnerStateErrorCopyWith<$Res> implements $FlowRunnerStateCopyWith<$Res> {
  factory $FlowRunnerStateErrorCopyWith(FlowRunnerStateError value, $Res Function(FlowRunnerStateError) _then) = _$FlowRunnerStateErrorCopyWithImpl;
@useResult
$Res call({
 FlowDefinition flow, int failedStepIndex, List<StepResult> completedSteps, String errorMessage
});


$FlowDefinitionCopyWith<$Res> get flow;

}
/// @nodoc
class _$FlowRunnerStateErrorCopyWithImpl<$Res>
    implements $FlowRunnerStateErrorCopyWith<$Res> {
  _$FlowRunnerStateErrorCopyWithImpl(this._self, this._then);

  final FlowRunnerStateError _self;
  final $Res Function(FlowRunnerStateError) _then;

/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') $Res call({Object? flow = null,Object? failedStepIndex = null,Object? completedSteps = null,Object? errorMessage = null,}) {
  return _then(FlowRunnerStateError(
flow: null == flow ? _self.flow : flow // ignore: cast_nullable_to_non_nullable
as FlowDefinition,failedStepIndex: null == failedStepIndex ? _self.failedStepIndex : failedStepIndex // ignore: cast_nullable_to_non_nullable
as int,completedSteps: null == completedSteps ? _self._completedSteps : completedSteps // ignore: cast_nullable_to_non_nullable
as List<StepResult>,errorMessage: null == errorMessage ? _self.errorMessage : errorMessage // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

/// Create a copy of FlowRunnerState
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FlowDefinitionCopyWith<$Res> get flow {
  
  return $FlowDefinitionCopyWith<$Res>(_self.flow, (value) {
    return _then(_self.copyWith(flow: value));
  });
}
}

// dart format on
