// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'share.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$Share {

 String get id; String get label; String get createdAt; String get expiresAt; List<String> get trips;/// "Ảnh chia sẻ": anyone holding the link sees the photos switched to "Chia sẻ".
 bool get pins;/// Anyone holding the link can open the bag.
 bool get bag;/// "Nhận lời nhắn": anyone holding the link can send you a note (a push, never stored), and you can reply live
/// while their page is open (travel-heatmap chapter 31).
 bool get notes;/// "Gọi cho tôi": anyone holding the link can ring your phone while they have it open (travel-heatmap chapter 35).
 bool get calls;/// The 6-digit PIN anyone opening the link must type (only the owner is told it); sent along with the link.
 String get pin;/// Stopped for good after too many wrong PINs: it can only be revoked.
 bool get locked;
/// Create a copy of Share
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ShareCopyWith<Share> get copyWith => _$ShareCopyWithImpl<Share>(this as Share, _$identity);

  /// Serializes this Share to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Share;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Share&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.label, _this.label) || other.label == _this.label)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.expiresAt, _this.expiresAt) || other.expiresAt == _this.expiresAt)&&const DeepCollectionEquality().equals(other.trips, _this.trips)&&(identical(other.pins, _this.pins) || other.pins == _this.pins)&&(identical(other.bag, _this.bag) || other.bag == _this.bag)&&(identical(other.notes, _this.notes) || other.notes == _this.notes)&&(identical(other.calls, _this.calls) || other.calls == _this.calls)&&(identical(other.pin, _this.pin) || other.pin == _this.pin)&&(identical(other.locked, _this.locked) || other.locked == _this.locked));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Share;
  return Object.hash(runtimeType,_this.id,_this.label,_this.createdAt,_this.expiresAt,const DeepCollectionEquality().hash(_this.trips),_this.pins,_this.bag,_this.notes,_this.calls,_this.pin,_this.locked);
}

@override
String toString() {
  final _this = this as Share;
  return 'Share(id: ${_this.id}, label: ${_this.label}, createdAt: ${_this.createdAt}, expiresAt: ${_this.expiresAt}, trips: ${_this.trips}, pins: ${_this.pins}, bag: ${_this.bag}, notes: ${_this.notes}, calls: ${_this.calls}, pin: ${_this.pin}, locked: ${_this.locked})';
}


}

/// @nodoc
abstract mixin class $ShareCopyWith<$Res>  {
  factory $ShareCopyWith(Share value, $Res Function(Share) _then) = _$ShareCopyWithImpl;
@useResult
$Res call({
 String id, String label, String createdAt, String expiresAt, List<String> trips, bool pins, bool bag, bool notes, bool calls, String pin, bool locked
});




}
/// @nodoc
class _$ShareCopyWithImpl<$Res>
    implements $ShareCopyWith<$Res> {
  _$ShareCopyWithImpl(this._self, this._then);

  final Share _self;
  final $Res Function(Share) _then;

/// Create a copy of Share
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? label = null,Object? createdAt = null,Object? expiresAt = null,Object? trips = null,Object? pins = null,Object? bag = null,Object? notes = null,Object? calls = null,Object? pin = null,Object? locked = null,}) {
  return _then(Share(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as String,trips: null == trips ? _self.trips : trips // ignore: cast_nullable_to_non_nullable
as List<String>,pins: null == pins ? _self.pins : pins // ignore: cast_nullable_to_non_nullable
as bool,bag: null == bag ? _self.bag : bag // ignore: cast_nullable_to_non_nullable
as bool,notes: null == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as bool,calls: null == calls ? _self.calls : calls // ignore: cast_nullable_to_non_nullable
as bool,pin: null == pin ? _self.pin : pin // ignore: cast_nullable_to_non_nullable
as String,locked: null == locked ? _self.locked : locked // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [Share].
extension SharePatterns on Share {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Share value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Share() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Share value)  $default,){
final _that = this;
switch (_that) {
case _Share():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Share value)?  $default,){
final _that = this;
switch (_that) {
case _Share() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String label,  String createdAt,  String expiresAt,  List<String> trips,  bool pins,  bool bag,  bool notes,  bool calls,  String pin,  bool locked)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Share() when $default != null:
return $default(_that.id,_that.label,_that.createdAt,_that.expiresAt,_that.trips,_that.pins,_that.bag,_that.notes,_that.calls,_that.pin,_that.locked);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String label,  String createdAt,  String expiresAt,  List<String> trips,  bool pins,  bool bag,  bool notes,  bool calls,  String pin,  bool locked)  $default,) {final _that = this;
switch (_that) {
case _Share():
return $default(_that.id,_that.label,_that.createdAt,_that.expiresAt,_that.trips,_that.pins,_that.bag,_that.notes,_that.calls,_that.pin,_that.locked);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String label,  String createdAt,  String expiresAt,  List<String> trips,  bool pins,  bool bag,  bool notes,  bool calls,  String pin,  bool locked)?  $default,) {final _that = this;
switch (_that) {
case _Share() when $default != null:
return $default(_that.id,_that.label,_that.createdAt,_that.expiresAt,_that.trips,_that.pins,_that.bag,_that.notes,_that.calls,_that.pin,_that.locked);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Share extends Share {
  const _Share({required this.id, required this.label, required this.createdAt, required this.expiresAt,  List<String> trips = const <String>[], this.pins = false, this.bag = false, this.notes = false, this.calls = false, this.pin = '', this.locked = false}): _trips = trips,super._();
  factory _Share.fromJson(Map<String, dynamic> json) => _$ShareFromJson(json);

@override final  String id;
@override final  String label;
@override final  String createdAt;
@override final  String expiresAt;
 final  List<String> _trips;
@override@JsonKey() List<String> get trips {
  if (_trips is EqualUnmodifiableListView) return _trips;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_trips);
}

/// "Ảnh chia sẻ": anyone holding the link sees the photos switched to "Chia sẻ".
@override@JsonKey() final  bool pins;
/// Anyone holding the link can open the bag.
@override@JsonKey() final  bool bag;
/// "Nhận lời nhắn": anyone holding the link can send you a note (a push, never stored), and you can reply live
/// while their page is open (travel-heatmap chapter 31).
@override@JsonKey() final  bool notes;
/// "Gọi cho tôi": anyone holding the link can ring your phone while they have it open (travel-heatmap chapter 35).
@override@JsonKey() final  bool calls;
/// The 6-digit PIN anyone opening the link must type (only the owner is told it); sent along with the link.
@override@JsonKey() final  String pin;
/// Stopped for good after too many wrong PINs: it can only be revoked.
@override@JsonKey() final  bool locked;

/// Create a copy of Share
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ShareCopyWith<_Share> get copyWith => __$ShareCopyWithImpl<_Share>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ShareToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Share&&(identical(other.id, id) || other.id == id)&&(identical(other.label, label) || other.label == label)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.expiresAt, expiresAt) || other.expiresAt == expiresAt)&&const DeepCollectionEquality().equals(other.trips, _trips)&&(identical(other.pins, pins) || other.pins == pins)&&(identical(other.bag, bag) || other.bag == bag)&&(identical(other.notes, notes) || other.notes == notes)&&(identical(other.calls, calls) || other.calls == calls)&&(identical(other.pin, pin) || other.pin == pin)&&(identical(other.locked, locked) || other.locked == locked));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,label,createdAt,expiresAt,const DeepCollectionEquality().hash(_trips),pins,bag,notes,calls,pin,locked);
}

@override
String toString() {
    return 'Share(id: $id, label: $label, createdAt: $createdAt, expiresAt: $expiresAt, trips: $trips, pins: $pins, bag: $bag, notes: $notes, calls: $calls, pin: $pin, locked: $locked)';
}


}

/// @nodoc
abstract mixin class _$ShareCopyWith<$Res> implements $ShareCopyWith<$Res> {
  factory _$ShareCopyWith(_Share value, $Res Function(_Share) _then) = __$ShareCopyWithImpl;
@override @useResult
$Res call({
 String id, String label, String createdAt, String expiresAt, List<String> trips, bool pins, bool bag, bool notes, bool calls, String pin, bool locked
});




}
/// @nodoc
class __$ShareCopyWithImpl<$Res>
    implements _$ShareCopyWith<$Res> {
  __$ShareCopyWithImpl(this._self, this._then);

  final _Share _self;
  final $Res Function(_Share) _then;

/// Create a copy of Share
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? label = null,Object? createdAt = null,Object? expiresAt = null,Object? trips = null,Object? pins = null,Object? bag = null,Object? notes = null,Object? calls = null,Object? pin = null,Object? locked = null,}) {
  return _then(_Share(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,expiresAt: null == expiresAt ? _self.expiresAt : expiresAt // ignore: cast_nullable_to_non_nullable
as String,trips: null == trips ? _self._trips : trips // ignore: cast_nullable_to_non_nullable
as List<String>,pins: null == pins ? _self.pins : pins // ignore: cast_nullable_to_non_nullable
as bool,bag: null == bag ? _self.bag : bag // ignore: cast_nullable_to_non_nullable
as bool,notes: null == notes ? _self.notes : notes // ignore: cast_nullable_to_non_nullable
as bool,calls: null == calls ? _self.calls : calls // ignore: cast_nullable_to_non_nullable
as bool,pin: null == pin ? _self.pin : pin // ignore: cast_nullable_to_non_nullable
as String,locked: null == locked ? _self.locked : locked // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
