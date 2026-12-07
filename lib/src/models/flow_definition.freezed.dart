// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'flow_definition.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$FlowDefinition {

 String get id; String get name; String get description;/// Feature taxonomy shared by API and UI flows (`checkout`, `settings`).
 String get domain;/// How the flow runs: API/handlers (`mw`) or live UI (`ui`).
 String get layer; bool get mutates;/// When true, Run All skips this flow. Still runnable individually.
 bool get excludeFromRunAll;/// Hidden from the list and Run All; still resolvable via ui.runFlow.
 bool get hidden; List<FlowStep> get steps;
/// Create a copy of FlowDefinition
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FlowDefinitionCopyWith<FlowDefinition> get copyWith => _$FlowDefinitionCopyWithImpl<FlowDefinition>(this as FlowDefinition, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowDefinition&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&(identical(other.domain, domain) || other.domain == domain)&&(identical(other.layer, layer) || other.layer == layer)&&(identical(other.mutates, mutates) || other.mutates == mutates)&&(identical(other.excludeFromRunAll, excludeFromRunAll) || other.excludeFromRunAll == excludeFromRunAll)&&(identical(other.hidden, hidden) || other.hidden == hidden)&&const DeepCollectionEquality().equals(other.steps, steps));
}


@override
int get hashCode => Object.hash(runtimeType,id,name,description,domain,layer,mutates,excludeFromRunAll,hidden,const DeepCollectionEquality().hash(steps));

@override
String toString() {
  return 'FlowDefinition(id: $id, name: $name, description: $description, domain: $domain, layer: $layer, mutates: $mutates, excludeFromRunAll: $excludeFromRunAll, hidden: $hidden, steps: $steps)';
}


}

/// @nodoc
abstract mixin class $FlowDefinitionCopyWith<$Res>  {
  factory $FlowDefinitionCopyWith(FlowDefinition value, $Res Function(FlowDefinition) _then) = _$FlowDefinitionCopyWithImpl;
@useResult
$Res call({
 String id, String name, String description, String domain, String layer, bool mutates, bool excludeFromRunAll, bool hidden, List<FlowStep> steps
});




}
/// @nodoc
class _$FlowDefinitionCopyWithImpl<$Res>
    implements $FlowDefinitionCopyWith<$Res> {
  _$FlowDefinitionCopyWithImpl(this._self, this._then);

  final FlowDefinition _self;
  final $Res Function(FlowDefinition) _then;

/// Create a copy of FlowDefinition
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? description = null,Object? domain = null,Object? layer = null,Object? mutates = null,Object? excludeFromRunAll = null,Object? hidden = null,Object? steps = null,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,domain: null == domain ? _self.domain : domain // ignore: cast_nullable_to_non_nullable
as String,layer: null == layer ? _self.layer : layer // ignore: cast_nullable_to_non_nullable
as String,mutates: null == mutates ? _self.mutates : mutates // ignore: cast_nullable_to_non_nullable
as bool,excludeFromRunAll: null == excludeFromRunAll ? _self.excludeFromRunAll : excludeFromRunAll // ignore: cast_nullable_to_non_nullable
as bool,hidden: null == hidden ? _self.hidden : hidden // ignore: cast_nullable_to_non_nullable
as bool,steps: null == steps ? _self.steps : steps // ignore: cast_nullable_to_non_nullable
as List<FlowStep>,
  ));
}

}


/// Adds pattern-matching-related methods to [FlowDefinition].
extension FlowDefinitionPatterns on FlowDefinition {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FlowDefinition value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FlowDefinition() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FlowDefinition value)  $default,){
final _that = this;
switch (_that) {
case _FlowDefinition():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FlowDefinition value)?  $default,){
final _that = this;
switch (_that) {
case _FlowDefinition() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String description,  String domain,  String layer,  bool mutates,  bool excludeFromRunAll,  bool hidden,  List<FlowStep> steps)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FlowDefinition() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.domain,_that.layer,_that.mutates,_that.excludeFromRunAll,_that.hidden,_that.steps);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String description,  String domain,  String layer,  bool mutates,  bool excludeFromRunAll,  bool hidden,  List<FlowStep> steps)  $default,) {final _that = this;
switch (_that) {
case _FlowDefinition():
return $default(_that.id,_that.name,_that.description,_that.domain,_that.layer,_that.mutates,_that.excludeFromRunAll,_that.hidden,_that.steps);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String description,  String domain,  String layer,  bool mutates,  bool excludeFromRunAll,  bool hidden,  List<FlowStep> steps)?  $default,) {final _that = this;
switch (_that) {
case _FlowDefinition() when $default != null:
return $default(_that.id,_that.name,_that.description,_that.domain,_that.layer,_that.mutates,_that.excludeFromRunAll,_that.hidden,_that.steps);case _:
  return null;

}
}

}

/// @nodoc


class _FlowDefinition implements FlowDefinition {
  const _FlowDefinition({required this.id, required this.name, this.description = '', this.domain = 'general', this.layer = FlowLayer.mw, this.mutates = false, this.excludeFromRunAll = false, this.hidden = false, required final  List<FlowStep> steps}): _steps = steps;
  

@override final  String id;
@override final  String name;
@override@JsonKey() final  String description;
/// Feature taxonomy shared by API and UI flows (`checkout`, `settings`).
@override@JsonKey() final  String domain;
/// How the flow runs: API/handlers (`mw`) or live UI (`ui`).
@override@JsonKey() final  String layer;
@override@JsonKey() final  bool mutates;
/// When true, Run All skips this flow. Still runnable individually.
@override@JsonKey() final  bool excludeFromRunAll;
/// Hidden from the list and Run All; still resolvable via ui.runFlow.
@override@JsonKey() final  bool hidden;
 final  List<FlowStep> _steps;
@override List<FlowStep> get steps {
  if (_steps is EqualUnmodifiableListView) return _steps;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_steps);
}


/// Create a copy of FlowDefinition
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FlowDefinitionCopyWith<_FlowDefinition> get copyWith => __$FlowDefinitionCopyWithImpl<_FlowDefinition>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FlowDefinition&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.description, description) || other.description == description)&&(identical(other.domain, domain) || other.domain == domain)&&(identical(other.layer, layer) || other.layer == layer)&&(identical(other.mutates, mutates) || other.mutates == mutates)&&(identical(other.excludeFromRunAll, excludeFromRunAll) || other.excludeFromRunAll == excludeFromRunAll)&&(identical(other.hidden, hidden) || other.hidden == hidden)&&const DeepCollectionEquality().equals(other._steps, _steps));
}


@override
int get hashCode => Object.hash(runtimeType,id,name,description,domain,layer,mutates,excludeFromRunAll,hidden,const DeepCollectionEquality().hash(_steps));

@override
String toString() {
  return 'FlowDefinition(id: $id, name: $name, description: $description, domain: $domain, layer: $layer, mutates: $mutates, excludeFromRunAll: $excludeFromRunAll, hidden: $hidden, steps: $steps)';
}


}

/// @nodoc
abstract mixin class _$FlowDefinitionCopyWith<$Res> implements $FlowDefinitionCopyWith<$Res> {
  factory _$FlowDefinitionCopyWith(_FlowDefinition value, $Res Function(_FlowDefinition) _then) = __$FlowDefinitionCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String description, String domain, String layer, bool mutates, bool excludeFromRunAll, bool hidden, List<FlowStep> steps
});




}
/// @nodoc
class __$FlowDefinitionCopyWithImpl<$Res>
    implements _$FlowDefinitionCopyWith<$Res> {
  __$FlowDefinitionCopyWithImpl(this._self, this._then);

  final _FlowDefinition _self;
  final $Res Function(_FlowDefinition) _then;

/// Create a copy of FlowDefinition
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? description = null,Object? domain = null,Object? layer = null,Object? mutates = null,Object? excludeFromRunAll = null,Object? hidden = null,Object? steps = null,}) {
  return _then(_FlowDefinition(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,domain: null == domain ? _self.domain : domain // ignore: cast_nullable_to_non_nullable
as String,layer: null == layer ? _self.layer : layer // ignore: cast_nullable_to_non_nullable
as String,mutates: null == mutates ? _self.mutates : mutates // ignore: cast_nullable_to_non_nullable
as bool,excludeFromRunAll: null == excludeFromRunAll ? _self.excludeFromRunAll : excludeFromRunAll // ignore: cast_nullable_to_non_nullable
as bool,hidden: null == hidden ? _self.hidden : hidden // ignore: cast_nullable_to_non_nullable
as bool,steps: null == steps ? _self._steps : steps // ignore: cast_nullable_to_non_nullable
as List<FlowStep>,
  ));
}


}

/// @nodoc
mixin _$FlowStepRequire {

 String get path; Object? get equals; bool? get notEmpty; num? get min; String? get contains; String? get message;
/// Create a copy of FlowStepRequire
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FlowStepRequireCopyWith<FlowStepRequire> get copyWith => _$FlowStepRequireCopyWithImpl<FlowStepRequire>(this as FlowStepRequire, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowStepRequire&&(identical(other.path, path) || other.path == path)&&const DeepCollectionEquality().equals(other.equals, equals)&&(identical(other.notEmpty, notEmpty) || other.notEmpty == notEmpty)&&(identical(other.min, min) || other.min == min)&&(identical(other.contains, contains) || other.contains == contains)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,path,const DeepCollectionEquality().hash(equals),notEmpty,min,contains,message);

@override
String toString() {
  return 'FlowStepRequire(path: $path, equals: $equals, notEmpty: $notEmpty, min: $min, contains: $contains, message: $message)';
}


}

/// @nodoc
abstract mixin class $FlowStepRequireCopyWith<$Res>  {
  factory $FlowStepRequireCopyWith(FlowStepRequire value, $Res Function(FlowStepRequire) _then) = _$FlowStepRequireCopyWithImpl;
@useResult
$Res call({
 String path, Object? equals, bool? notEmpty, num? min, String? contains, String? message
});




}
/// @nodoc
class _$FlowStepRequireCopyWithImpl<$Res>
    implements $FlowStepRequireCopyWith<$Res> {
  _$FlowStepRequireCopyWithImpl(this._self, this._then);

  final FlowStepRequire _self;
  final $Res Function(FlowStepRequire) _then;

/// Create a copy of FlowStepRequire
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? path = null,Object? equals = freezed,Object? notEmpty = freezed,Object? min = freezed,Object? contains = freezed,Object? message = freezed,}) {
  return _then(_self.copyWith(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,equals: freezed == equals ? _self.equals : equals ,notEmpty: freezed == notEmpty ? _self.notEmpty : notEmpty // ignore: cast_nullable_to_non_nullable
as bool?,min: freezed == min ? _self.min : min // ignore: cast_nullable_to_non_nullable
as num?,contains: freezed == contains ? _self.contains : contains // ignore: cast_nullable_to_non_nullable
as String?,message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [FlowStepRequire].
extension FlowStepRequirePatterns on FlowStepRequire {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FlowStepRequire value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FlowStepRequire() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FlowStepRequire value)  $default,){
final _that = this;
switch (_that) {
case _FlowStepRequire():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FlowStepRequire value)?  $default,){
final _that = this;
switch (_that) {
case _FlowStepRequire() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String path,  Object? equals,  bool? notEmpty,  num? min,  String? contains,  String? message)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FlowStepRequire() when $default != null:
return $default(_that.path,_that.equals,_that.notEmpty,_that.min,_that.contains,_that.message);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String path,  Object? equals,  bool? notEmpty,  num? min,  String? contains,  String? message)  $default,) {final _that = this;
switch (_that) {
case _FlowStepRequire():
return $default(_that.path,_that.equals,_that.notEmpty,_that.min,_that.contains,_that.message);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String path,  Object? equals,  bool? notEmpty,  num? min,  String? contains,  String? message)?  $default,) {final _that = this;
switch (_that) {
case _FlowStepRequire() when $default != null:
return $default(_that.path,_that.equals,_that.notEmpty,_that.min,_that.contains,_that.message);case _:
  return null;

}
}

}

/// @nodoc


class _FlowStepRequire implements FlowStepRequire {
  const _FlowStepRequire({required this.path, this.equals, this.notEmpty, this.min, this.contains, this.message});
  

@override final  String path;
@override final  Object? equals;
@override final  bool? notEmpty;
@override final  num? min;
@override final  String? contains;
@override final  String? message;

/// Create a copy of FlowStepRequire
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FlowStepRequireCopyWith<_FlowStepRequire> get copyWith => __$FlowStepRequireCopyWithImpl<_FlowStepRequire>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FlowStepRequire&&(identical(other.path, path) || other.path == path)&&const DeepCollectionEquality().equals(other.equals, equals)&&(identical(other.notEmpty, notEmpty) || other.notEmpty == notEmpty)&&(identical(other.min, min) || other.min == min)&&(identical(other.contains, contains) || other.contains == contains)&&(identical(other.message, message) || other.message == message));
}


@override
int get hashCode => Object.hash(runtimeType,path,const DeepCollectionEquality().hash(equals),notEmpty,min,contains,message);

@override
String toString() {
  return 'FlowStepRequire(path: $path, equals: $equals, notEmpty: $notEmpty, min: $min, contains: $contains, message: $message)';
}


}

/// @nodoc
abstract mixin class _$FlowStepRequireCopyWith<$Res> implements $FlowStepRequireCopyWith<$Res> {
  factory _$FlowStepRequireCopyWith(_FlowStepRequire value, $Res Function(_FlowStepRequire) _then) = __$FlowStepRequireCopyWithImpl;
@override @useResult
$Res call({
 String path, Object? equals, bool? notEmpty, num? min, String? contains, String? message
});




}
/// @nodoc
class __$FlowStepRequireCopyWithImpl<$Res>
    implements _$FlowStepRequireCopyWith<$Res> {
  __$FlowStepRequireCopyWithImpl(this._self, this._then);

  final _FlowStepRequire _self;
  final $Res Function(_FlowStepRequire) _then;

/// Create a copy of FlowStepRequire
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? path = null,Object? equals = freezed,Object? notEmpty = freezed,Object? min = freezed,Object? contains = freezed,Object? message = freezed,}) {
  return _then(_FlowStepRequire(
path: null == path ? _self.path : path // ignore: cast_nullable_to_non_nullable
as String,equals: freezed == equals ? _self.equals : equals ,notEmpty: freezed == notEmpty ? _self.notEmpty : notEmpty // ignore: cast_nullable_to_non_nullable
as bool?,min: freezed == min ? _self.min : min // ignore: cast_nullable_to_non_nullable
as num?,contains: freezed == contains ? _self.contains : contains // ignore: cast_nullable_to_non_nullable
as String?,message: freezed == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}

/// @nodoc
mixin _$FlowStepWhen {

/// Run only if this finder is visible.
 Map<String, dynamic>? get visible;/// Run only if this finder is not visible.
 Map<String, dynamic>? get notVisible;/// When the condition fails, also skip later steps that share [FlowStep.group].
 bool get skipGroup;/// Seconds to wait for the condition (0 = current frame only).
 int get timeoutSeconds;
/// Create a copy of FlowStepWhen
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FlowStepWhenCopyWith<FlowStepWhen> get copyWith => _$FlowStepWhenCopyWithImpl<FlowStepWhen>(this as FlowStepWhen, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowStepWhen&&const DeepCollectionEquality().equals(other.visible, visible)&&const DeepCollectionEquality().equals(other.notVisible, notVisible)&&(identical(other.skipGroup, skipGroup) || other.skipGroup == skipGroup)&&(identical(other.timeoutSeconds, timeoutSeconds) || other.timeoutSeconds == timeoutSeconds));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(visible),const DeepCollectionEquality().hash(notVisible),skipGroup,timeoutSeconds);

@override
String toString() {
  return 'FlowStepWhen(visible: $visible, notVisible: $notVisible, skipGroup: $skipGroup, timeoutSeconds: $timeoutSeconds)';
}


}

/// @nodoc
abstract mixin class $FlowStepWhenCopyWith<$Res>  {
  factory $FlowStepWhenCopyWith(FlowStepWhen value, $Res Function(FlowStepWhen) _then) = _$FlowStepWhenCopyWithImpl;
@useResult
$Res call({
 Map<String, dynamic>? visible, Map<String, dynamic>? notVisible, bool skipGroup, int timeoutSeconds
});




}
/// @nodoc
class _$FlowStepWhenCopyWithImpl<$Res>
    implements $FlowStepWhenCopyWith<$Res> {
  _$FlowStepWhenCopyWithImpl(this._self, this._then);

  final FlowStepWhen _self;
  final $Res Function(FlowStepWhen) _then;

/// Create a copy of FlowStepWhen
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? visible = freezed,Object? notVisible = freezed,Object? skipGroup = null,Object? timeoutSeconds = null,}) {
  return _then(_self.copyWith(
visible: freezed == visible ? _self.visible : visible // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,notVisible: freezed == notVisible ? _self.notVisible : notVisible // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,skipGroup: null == skipGroup ? _self.skipGroup : skipGroup // ignore: cast_nullable_to_non_nullable
as bool,timeoutSeconds: null == timeoutSeconds ? _self.timeoutSeconds : timeoutSeconds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [FlowStepWhen].
extension FlowStepWhenPatterns on FlowStepWhen {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FlowStepWhen value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FlowStepWhen() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FlowStepWhen value)  $default,){
final _that = this;
switch (_that) {
case _FlowStepWhen():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FlowStepWhen value)?  $default,){
final _that = this;
switch (_that) {
case _FlowStepWhen() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( Map<String, dynamic>? visible,  Map<String, dynamic>? notVisible,  bool skipGroup,  int timeoutSeconds)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FlowStepWhen() when $default != null:
return $default(_that.visible,_that.notVisible,_that.skipGroup,_that.timeoutSeconds);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( Map<String, dynamic>? visible,  Map<String, dynamic>? notVisible,  bool skipGroup,  int timeoutSeconds)  $default,) {final _that = this;
switch (_that) {
case _FlowStepWhen():
return $default(_that.visible,_that.notVisible,_that.skipGroup,_that.timeoutSeconds);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( Map<String, dynamic>? visible,  Map<String, dynamic>? notVisible,  bool skipGroup,  int timeoutSeconds)?  $default,) {final _that = this;
switch (_that) {
case _FlowStepWhen() when $default != null:
return $default(_that.visible,_that.notVisible,_that.skipGroup,_that.timeoutSeconds);case _:
  return null;

}
}

}

/// @nodoc


class _FlowStepWhen implements FlowStepWhen {
  const _FlowStepWhen({final  Map<String, dynamic>? visible, final  Map<String, dynamic>? notVisible, this.skipGroup = false, this.timeoutSeconds = 0}): _visible = visible,_notVisible = notVisible;
  

/// Run only if this finder is visible.
 final  Map<String, dynamic>? _visible;
/// Run only if this finder is visible.
@override Map<String, dynamic>? get visible {
  final value = _visible;
  if (value == null) return null;
  if (_visible is EqualUnmodifiableMapView) return _visible;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

/// Run only if this finder is not visible.
 final  Map<String, dynamic>? _notVisible;
/// Run only if this finder is not visible.
@override Map<String, dynamic>? get notVisible {
  final value = _notVisible;
  if (value == null) return null;
  if (_notVisible is EqualUnmodifiableMapView) return _notVisible;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

/// When the condition fails, also skip later steps that share [FlowStep.group].
@override@JsonKey() final  bool skipGroup;
/// Seconds to wait for the condition (0 = current frame only).
@override@JsonKey() final  int timeoutSeconds;

/// Create a copy of FlowStepWhen
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FlowStepWhenCopyWith<_FlowStepWhen> get copyWith => __$FlowStepWhenCopyWithImpl<_FlowStepWhen>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FlowStepWhen&&const DeepCollectionEquality().equals(other._visible, _visible)&&const DeepCollectionEquality().equals(other._notVisible, _notVisible)&&(identical(other.skipGroup, skipGroup) || other.skipGroup == skipGroup)&&(identical(other.timeoutSeconds, timeoutSeconds) || other.timeoutSeconds == timeoutSeconds));
}


@override
int get hashCode => Object.hash(runtimeType,const DeepCollectionEquality().hash(_visible),const DeepCollectionEquality().hash(_notVisible),skipGroup,timeoutSeconds);

@override
String toString() {
  return 'FlowStepWhen(visible: $visible, notVisible: $notVisible, skipGroup: $skipGroup, timeoutSeconds: $timeoutSeconds)';
}


}

/// @nodoc
abstract mixin class _$FlowStepWhenCopyWith<$Res> implements $FlowStepWhenCopyWith<$Res> {
  factory _$FlowStepWhenCopyWith(_FlowStepWhen value, $Res Function(_FlowStepWhen) _then) = __$FlowStepWhenCopyWithImpl;
@override @useResult
$Res call({
 Map<String, dynamic>? visible, Map<String, dynamic>? notVisible, bool skipGroup, int timeoutSeconds
});




}
/// @nodoc
class __$FlowStepWhenCopyWithImpl<$Res>
    implements _$FlowStepWhenCopyWith<$Res> {
  __$FlowStepWhenCopyWithImpl(this._self, this._then);

  final _FlowStepWhen _self;
  final $Res Function(_FlowStepWhen) _then;

/// Create a copy of FlowStepWhen
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? visible = freezed,Object? notVisible = freezed,Object? skipGroup = null,Object? timeoutSeconds = null,}) {
  return _then(_FlowStepWhen(
visible: freezed == visible ? _self._visible : visible // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,notVisible: freezed == notVisible ? _self._notVisible : notVisible // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,skipGroup: null == skipGroup ? _self.skipGroup : skipGroup // ignore: cast_nullable_to_non_nullable
as bool,timeoutSeconds: null == timeoutSeconds ? _self.timeoutSeconds : timeoutSeconds // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$FlowStepRepeat {

/// Fixed iteration count (N ≥ 1).
 int? get times;/// Keep running while this finder is visible.
 Map<String, dynamic>? get whileVisible;/// Cap for [whileVisible] loops.
 int get max;
/// Create a copy of FlowStepRepeat
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FlowStepRepeatCopyWith<FlowStepRepeat> get copyWith => _$FlowStepRepeatCopyWithImpl<FlowStepRepeat>(this as FlowStepRepeat, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowStepRepeat&&(identical(other.times, times) || other.times == times)&&const DeepCollectionEquality().equals(other.whileVisible, whileVisible)&&(identical(other.max, max) || other.max == max));
}


@override
int get hashCode => Object.hash(runtimeType,times,const DeepCollectionEquality().hash(whileVisible),max);

@override
String toString() {
  return 'FlowStepRepeat(times: $times, whileVisible: $whileVisible, max: $max)';
}


}

/// @nodoc
abstract mixin class $FlowStepRepeatCopyWith<$Res>  {
  factory $FlowStepRepeatCopyWith(FlowStepRepeat value, $Res Function(FlowStepRepeat) _then) = _$FlowStepRepeatCopyWithImpl;
@useResult
$Res call({
 int? times, Map<String, dynamic>? whileVisible, int max
});




}
/// @nodoc
class _$FlowStepRepeatCopyWithImpl<$Res>
    implements $FlowStepRepeatCopyWith<$Res> {
  _$FlowStepRepeatCopyWithImpl(this._self, this._then);

  final FlowStepRepeat _self;
  final $Res Function(FlowStepRepeat) _then;

/// Create a copy of FlowStepRepeat
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? times = freezed,Object? whileVisible = freezed,Object? max = null,}) {
  return _then(_self.copyWith(
times: freezed == times ? _self.times : times // ignore: cast_nullable_to_non_nullable
as int?,whileVisible: freezed == whileVisible ? _self.whileVisible : whileVisible // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,max: null == max ? _self.max : max // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [FlowStepRepeat].
extension FlowStepRepeatPatterns on FlowStepRepeat {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FlowStepRepeat value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FlowStepRepeat() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FlowStepRepeat value)  $default,){
final _that = this;
switch (_that) {
case _FlowStepRepeat():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FlowStepRepeat value)?  $default,){
final _that = this;
switch (_that) {
case _FlowStepRepeat() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int? times,  Map<String, dynamic>? whileVisible,  int max)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FlowStepRepeat() when $default != null:
return $default(_that.times,_that.whileVisible,_that.max);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int? times,  Map<String, dynamic>? whileVisible,  int max)  $default,) {final _that = this;
switch (_that) {
case _FlowStepRepeat():
return $default(_that.times,_that.whileVisible,_that.max);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int? times,  Map<String, dynamic>? whileVisible,  int max)?  $default,) {final _that = this;
switch (_that) {
case _FlowStepRepeat() when $default != null:
return $default(_that.times,_that.whileVisible,_that.max);case _:
  return null;

}
}

}

/// @nodoc


class _FlowStepRepeat implements FlowStepRepeat {
  const _FlowStepRepeat({this.times, final  Map<String, dynamic>? whileVisible, this.max = 20}): _whileVisible = whileVisible;
  

/// Fixed iteration count (N ≥ 1).
@override final  int? times;
/// Keep running while this finder is visible.
 final  Map<String, dynamic>? _whileVisible;
/// Keep running while this finder is visible.
@override Map<String, dynamic>? get whileVisible {
  final value = _whileVisible;
  if (value == null) return null;
  if (_whileVisible is EqualUnmodifiableMapView) return _whileVisible;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

/// Cap for [whileVisible] loops.
@override@JsonKey() final  int max;

/// Create a copy of FlowStepRepeat
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FlowStepRepeatCopyWith<_FlowStepRepeat> get copyWith => __$FlowStepRepeatCopyWithImpl<_FlowStepRepeat>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FlowStepRepeat&&(identical(other.times, times) || other.times == times)&&const DeepCollectionEquality().equals(other._whileVisible, _whileVisible)&&(identical(other.max, max) || other.max == max));
}


@override
int get hashCode => Object.hash(runtimeType,times,const DeepCollectionEquality().hash(_whileVisible),max);

@override
String toString() {
  return 'FlowStepRepeat(times: $times, whileVisible: $whileVisible, max: $max)';
}


}

/// @nodoc
abstract mixin class _$FlowStepRepeatCopyWith<$Res> implements $FlowStepRepeatCopyWith<$Res> {
  factory _$FlowStepRepeatCopyWith(_FlowStepRepeat value, $Res Function(_FlowStepRepeat) _then) = __$FlowStepRepeatCopyWithImpl;
@override @useResult
$Res call({
 int? times, Map<String, dynamic>? whileVisible, int max
});




}
/// @nodoc
class __$FlowStepRepeatCopyWithImpl<$Res>
    implements _$FlowStepRepeatCopyWith<$Res> {
  __$FlowStepRepeatCopyWithImpl(this._self, this._then);

  final _FlowStepRepeat _self;
  final $Res Function(_FlowStepRepeat) _then;

/// Create a copy of FlowStepRepeat
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? times = freezed,Object? whileVisible = freezed,Object? max = null,}) {
  return _then(_FlowStepRepeat(
times: freezed == times ? _self.times : times // ignore: cast_nullable_to_non_nullable
as int?,whileVisible: freezed == whileVisible ? _self._whileVisible : whileVisible // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,max: null == max ? _self.max : max // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}

/// @nodoc
mixin _$FlowStep {

 String get id; String get name; String get action; Map<String, dynamic> get params; Map<String, String> get extract; List<FlowStepRequire> get require; List<FlowStepRequire> get expect;/// When true, a blocked or failed outcome is recorded and the flow
/// continues with the next step.
 bool get continueOnFail;/// When true, this step still runs after Stop or a hard abort.
/// Other remaining steps are skipped.
 bool get alwaysRun;/// Extra attempts after the first failure (UI timing flakes).
/// A later success is recorded as [StepOutcome.flaky].
 int get retry;/// Filled by [FlowStepExpander] when inlining `ui.runFlow`.
/// HUD uses it to prefix step names with the parent subflow.
 String? get group;/// Skip this step (and optionally its group) when the condition fails.
 FlowStepWhen? get when;/// Run the handler multiple times within this step.
 FlowStepRepeat? get repeat;
/// Create a copy of FlowStep
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FlowStepCopyWith<FlowStep> get copyWith => _$FlowStepCopyWithImpl<FlowStep>(this as FlowStep, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FlowStep&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.action, action) || other.action == action)&&const DeepCollectionEquality().equals(other.params, params)&&const DeepCollectionEquality().equals(other.extract, extract)&&const DeepCollectionEquality().equals(other.require, require)&&const DeepCollectionEquality().equals(other.expect, expect)&&(identical(other.continueOnFail, continueOnFail) || other.continueOnFail == continueOnFail)&&(identical(other.alwaysRun, alwaysRun) || other.alwaysRun == alwaysRun)&&(identical(other.retry, retry) || other.retry == retry)&&(identical(other.group, group) || other.group == group)&&(identical(other.when, when) || other.when == when)&&(identical(other.repeat, repeat) || other.repeat == repeat));
}


@override
int get hashCode => Object.hash(runtimeType,id,name,action,const DeepCollectionEquality().hash(params),const DeepCollectionEquality().hash(extract),const DeepCollectionEquality().hash(require),const DeepCollectionEquality().hash(expect),continueOnFail,alwaysRun,retry,group,when,repeat);

@override
String toString() {
  return 'FlowStep(id: $id, name: $name, action: $action, params: $params, extract: $extract, require: $require, expect: $expect, continueOnFail: $continueOnFail, alwaysRun: $alwaysRun, retry: $retry, group: $group, when: $when, repeat: $repeat)';
}


}

/// @nodoc
abstract mixin class $FlowStepCopyWith<$Res>  {
  factory $FlowStepCopyWith(FlowStep value, $Res Function(FlowStep) _then) = _$FlowStepCopyWithImpl;
@useResult
$Res call({
 String id, String name, String action, Map<String, dynamic> params, Map<String, String> extract, List<FlowStepRequire> require, List<FlowStepRequire> expect, bool continueOnFail, bool alwaysRun, int retry, String? group, FlowStepWhen? when, FlowStepRepeat? repeat
});


$FlowStepWhenCopyWith<$Res>? get when;$FlowStepRepeatCopyWith<$Res>? get repeat;

}
/// @nodoc
class _$FlowStepCopyWithImpl<$Res>
    implements $FlowStepCopyWith<$Res> {
  _$FlowStepCopyWithImpl(this._self, this._then);

  final FlowStep _self;
  final $Res Function(FlowStep) _then;

/// Create a copy of FlowStep
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? name = null,Object? action = null,Object? params = null,Object? extract = null,Object? require = null,Object? expect = null,Object? continueOnFail = null,Object? alwaysRun = null,Object? retry = null,Object? group = freezed,Object? when = freezed,Object? repeat = freezed,}) {
  return _then(_self.copyWith(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,params: null == params ? _self.params : params // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,extract: null == extract ? _self.extract : extract // ignore: cast_nullable_to_non_nullable
as Map<String, String>,require: null == require ? _self.require : require // ignore: cast_nullable_to_non_nullable
as List<FlowStepRequire>,expect: null == expect ? _self.expect : expect // ignore: cast_nullable_to_non_nullable
as List<FlowStepRequire>,continueOnFail: null == continueOnFail ? _self.continueOnFail : continueOnFail // ignore: cast_nullable_to_non_nullable
as bool,alwaysRun: null == alwaysRun ? _self.alwaysRun : alwaysRun // ignore: cast_nullable_to_non_nullable
as bool,retry: null == retry ? _self.retry : retry // ignore: cast_nullable_to_non_nullable
as int,group: freezed == group ? _self.group : group // ignore: cast_nullable_to_non_nullable
as String?,when: freezed == when ? _self.when : when // ignore: cast_nullable_to_non_nullable
as FlowStepWhen?,repeat: freezed == repeat ? _self.repeat : repeat // ignore: cast_nullable_to_non_nullable
as FlowStepRepeat?,
  ));
}
/// Create a copy of FlowStep
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FlowStepWhenCopyWith<$Res>? get when {
    if (_self.when == null) {
    return null;
  }

  return $FlowStepWhenCopyWith<$Res>(_self.when!, (value) {
    return _then(_self.copyWith(when: value));
  });
}/// Create a copy of FlowStep
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FlowStepRepeatCopyWith<$Res>? get repeat {
    if (_self.repeat == null) {
    return null;
  }

  return $FlowStepRepeatCopyWith<$Res>(_self.repeat!, (value) {
    return _then(_self.copyWith(repeat: value));
  });
}
}


/// Adds pattern-matching-related methods to [FlowStep].
extension FlowStepPatterns on FlowStep {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FlowStep value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FlowStep() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FlowStep value)  $default,){
final _that = this;
switch (_that) {
case _FlowStep():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FlowStep value)?  $default,){
final _that = this;
switch (_that) {
case _FlowStep() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String name,  String action,  Map<String, dynamic> params,  Map<String, String> extract,  List<FlowStepRequire> require,  List<FlowStepRequire> expect,  bool continueOnFail,  bool alwaysRun,  int retry,  String? group,  FlowStepWhen? when,  FlowStepRepeat? repeat)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FlowStep() when $default != null:
return $default(_that.id,_that.name,_that.action,_that.params,_that.extract,_that.require,_that.expect,_that.continueOnFail,_that.alwaysRun,_that.retry,_that.group,_that.when,_that.repeat);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String name,  String action,  Map<String, dynamic> params,  Map<String, String> extract,  List<FlowStepRequire> require,  List<FlowStepRequire> expect,  bool continueOnFail,  bool alwaysRun,  int retry,  String? group,  FlowStepWhen? when,  FlowStepRepeat? repeat)  $default,) {final _that = this;
switch (_that) {
case _FlowStep():
return $default(_that.id,_that.name,_that.action,_that.params,_that.extract,_that.require,_that.expect,_that.continueOnFail,_that.alwaysRun,_that.retry,_that.group,_that.when,_that.repeat);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String name,  String action,  Map<String, dynamic> params,  Map<String, String> extract,  List<FlowStepRequire> require,  List<FlowStepRequire> expect,  bool continueOnFail,  bool alwaysRun,  int retry,  String? group,  FlowStepWhen? when,  FlowStepRepeat? repeat)?  $default,) {final _that = this;
switch (_that) {
case _FlowStep() when $default != null:
return $default(_that.id,_that.name,_that.action,_that.params,_that.extract,_that.require,_that.expect,_that.continueOnFail,_that.alwaysRun,_that.retry,_that.group,_that.when,_that.repeat);case _:
  return null;

}
}

}

/// @nodoc


class _FlowStep implements FlowStep {
  const _FlowStep({required this.id, required this.name, required this.action, required final  Map<String, dynamic> params, final  Map<String, String> extract = const {}, final  List<FlowStepRequire> require = const [], final  List<FlowStepRequire> expect = const [], this.continueOnFail = false, this.alwaysRun = false, this.retry = 0, this.group, this.when, this.repeat}): _params = params,_extract = extract,_require = require,_expect = expect;
  

@override final  String id;
@override final  String name;
@override final  String action;
 final  Map<String, dynamic> _params;
@override Map<String, dynamic> get params {
  if (_params is EqualUnmodifiableMapView) return _params;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_params);
}

 final  Map<String, String> _extract;
@override@JsonKey() Map<String, String> get extract {
  if (_extract is EqualUnmodifiableMapView) return _extract;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_extract);
}

 final  List<FlowStepRequire> _require;
@override@JsonKey() List<FlowStepRequire> get require {
  if (_require is EqualUnmodifiableListView) return _require;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_require);
}

 final  List<FlowStepRequire> _expect;
@override@JsonKey() List<FlowStepRequire> get expect {
  if (_expect is EqualUnmodifiableListView) return _expect;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_expect);
}

/// When true, a blocked or failed outcome is recorded and the flow
/// continues with the next step.
@override@JsonKey() final  bool continueOnFail;
/// When true, this step still runs after Stop or a hard abort.
/// Other remaining steps are skipped.
@override@JsonKey() final  bool alwaysRun;
/// Extra attempts after the first failure (UI timing flakes).
/// A later success is recorded as [StepOutcome.flaky].
@override@JsonKey() final  int retry;
/// Filled by [FlowStepExpander] when inlining `ui.runFlow`.
/// HUD uses it to prefix step names with the parent subflow.
@override final  String? group;
/// Skip this step (and optionally its group) when the condition fails.
@override final  FlowStepWhen? when;
/// Run the handler multiple times within this step.
@override final  FlowStepRepeat? repeat;

/// Create a copy of FlowStep
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FlowStepCopyWith<_FlowStep> get copyWith => __$FlowStepCopyWithImpl<_FlowStep>(this, _$identity);



@override
bool operator ==(Object other) {
  return identical(this, other) || (other.runtimeType == runtimeType&&other is _FlowStep&&(identical(other.id, id) || other.id == id)&&(identical(other.name, name) || other.name == name)&&(identical(other.action, action) || other.action == action)&&const DeepCollectionEquality().equals(other._params, _params)&&const DeepCollectionEquality().equals(other._extract, _extract)&&const DeepCollectionEquality().equals(other._require, _require)&&const DeepCollectionEquality().equals(other._expect, _expect)&&(identical(other.continueOnFail, continueOnFail) || other.continueOnFail == continueOnFail)&&(identical(other.alwaysRun, alwaysRun) || other.alwaysRun == alwaysRun)&&(identical(other.retry, retry) || other.retry == retry)&&(identical(other.group, group) || other.group == group)&&(identical(other.when, when) || other.when == when)&&(identical(other.repeat, repeat) || other.repeat == repeat));
}


@override
int get hashCode => Object.hash(runtimeType,id,name,action,const DeepCollectionEquality().hash(_params),const DeepCollectionEquality().hash(_extract),const DeepCollectionEquality().hash(_require),const DeepCollectionEquality().hash(_expect),continueOnFail,alwaysRun,retry,group,when,repeat);

@override
String toString() {
  return 'FlowStep(id: $id, name: $name, action: $action, params: $params, extract: $extract, require: $require, expect: $expect, continueOnFail: $continueOnFail, alwaysRun: $alwaysRun, retry: $retry, group: $group, when: $when, repeat: $repeat)';
}


}

/// @nodoc
abstract mixin class _$FlowStepCopyWith<$Res> implements $FlowStepCopyWith<$Res> {
  factory _$FlowStepCopyWith(_FlowStep value, $Res Function(_FlowStep) _then) = __$FlowStepCopyWithImpl;
@override @useResult
$Res call({
 String id, String name, String action, Map<String, dynamic> params, Map<String, String> extract, List<FlowStepRequire> require, List<FlowStepRequire> expect, bool continueOnFail, bool alwaysRun, int retry, String? group, FlowStepWhen? when, FlowStepRepeat? repeat
});


@override $FlowStepWhenCopyWith<$Res>? get when;@override $FlowStepRepeatCopyWith<$Res>? get repeat;

}
/// @nodoc
class __$FlowStepCopyWithImpl<$Res>
    implements _$FlowStepCopyWith<$Res> {
  __$FlowStepCopyWithImpl(this._self, this._then);

  final _FlowStep _self;
  final $Res Function(_FlowStep) _then;

/// Create a copy of FlowStep
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? name = null,Object? action = null,Object? params = null,Object? extract = null,Object? require = null,Object? expect = null,Object? continueOnFail = null,Object? alwaysRun = null,Object? retry = null,Object? group = freezed,Object? when = freezed,Object? repeat = freezed,}) {
  return _then(_FlowStep(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,params: null == params ? _self._params : params // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,extract: null == extract ? _self._extract : extract // ignore: cast_nullable_to_non_nullable
as Map<String, String>,require: null == require ? _self._require : require // ignore: cast_nullable_to_non_nullable
as List<FlowStepRequire>,expect: null == expect ? _self._expect : expect // ignore: cast_nullable_to_non_nullable
as List<FlowStepRequire>,continueOnFail: null == continueOnFail ? _self.continueOnFail : continueOnFail // ignore: cast_nullable_to_non_nullable
as bool,alwaysRun: null == alwaysRun ? _self.alwaysRun : alwaysRun // ignore: cast_nullable_to_non_nullable
as bool,retry: null == retry ? _self.retry : retry // ignore: cast_nullable_to_non_nullable
as int,group: freezed == group ? _self.group : group // ignore: cast_nullable_to_non_nullable
as String?,when: freezed == when ? _self.when : when // ignore: cast_nullable_to_non_nullable
as FlowStepWhen?,repeat: freezed == repeat ? _self.repeat : repeat // ignore: cast_nullable_to_non_nullable
as FlowStepRepeat?,
  ));
}

/// Create a copy of FlowStep
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FlowStepWhenCopyWith<$Res>? get when {
    if (_self.when == null) {
    return null;
  }

  return $FlowStepWhenCopyWith<$Res>(_self.when!, (value) {
    return _then(_self.copyWith(when: value));
  });
}/// Create a copy of FlowStep
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FlowStepRepeatCopyWith<$Res>? get repeat {
    if (_self.repeat == null) {
    return null;
  }

  return $FlowStepRepeatCopyWith<$Res>(_self.repeat!, (value) {
    return _then(_self.copyWith(repeat: value));
  });
}
}

// dart format on
