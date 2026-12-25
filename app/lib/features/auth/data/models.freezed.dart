// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$PortalUser {

 String get username; String get role; String get label; Map<String, dynamic>? get filter; List<String> get hiddenPages; String? get org; List<String> get ros; String get level; List<String> get salesAreas; bool get outlet; String? get sapCode;/// A Distributor (its own table; signs in on the Rohan Energy tab). The app shows it like the web does: as a read-only Rohan Regional Officer
/// of its area for the portal pages, plus its own Purchase Order pages.
 bool get distributor; List<String> get zones;/// The "Admin" account type: a Rohan Energy Super Admin who cannot delete (the server refuses every delete; the app does not offer them).
 bool get nodelete;
/// Create a copy of PortalUser
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PortalUserCopyWith<PortalUser> get copyWith => _$PortalUserCopyWithImpl<PortalUser>(this as PortalUser, _$identity);

  /// Serializes this PortalUser to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PortalUser;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PortalUser&&(identical(other.username, _this.username) || other.username == _this.username)&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.label, _this.label) || other.label == _this.label)&&const DeepCollectionEquality().equals(other.filter, _this.filter)&&const DeepCollectionEquality().equals(other.hiddenPages, _this.hiddenPages)&&(identical(other.org, _this.org) || other.org == _this.org)&&const DeepCollectionEquality().equals(other.ros, _this.ros)&&(identical(other.level, _this.level) || other.level == _this.level)&&const DeepCollectionEquality().equals(other.salesAreas, _this.salesAreas)&&(identical(other.outlet, _this.outlet) || other.outlet == _this.outlet)&&(identical(other.sapCode, _this.sapCode) || other.sapCode == _this.sapCode)&&(identical(other.distributor, _this.distributor) || other.distributor == _this.distributor)&&const DeepCollectionEquality().equals(other.zones, _this.zones)&&(identical(other.nodelete, _this.nodelete) || other.nodelete == _this.nodelete));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PortalUser;
  return Object.hash(runtimeType,_this.username,_this.role,_this.label,const DeepCollectionEquality().hash(_this.filter),const DeepCollectionEquality().hash(_this.hiddenPages),_this.org,const DeepCollectionEquality().hash(_this.ros),_this.level,const DeepCollectionEquality().hash(_this.salesAreas),_this.outlet,_this.sapCode,_this.distributor,const DeepCollectionEquality().hash(_this.zones),_this.nodelete);
}

@override
String toString() {
  final _this = this as PortalUser;
  return 'PortalUser(username: ${_this.username}, role: ${_this.role}, label: ${_this.label}, filter: ${_this.filter}, hiddenPages: ${_this.hiddenPages}, org: ${_this.org}, ros: ${_this.ros}, level: ${_this.level}, salesAreas: ${_this.salesAreas}, outlet: ${_this.outlet}, sapCode: ${_this.sapCode}, distributor: ${_this.distributor}, zones: ${_this.zones}, nodelete: ${_this.nodelete})';
}


}

/// @nodoc
abstract mixin class $PortalUserCopyWith<$Res>  {
  factory $PortalUserCopyWith(PortalUser value, $Res Function(PortalUser) _then) = _$PortalUserCopyWithImpl;
@useResult
$Res call({
 String username, String role, String label, Map<String, dynamic>? filter, List<String> hiddenPages, String? org, List<String> ros, String level, List<String> salesAreas, bool outlet, String? sapCode, bool distributor, List<String> zones, bool nodelete
});




}
/// @nodoc
class _$PortalUserCopyWithImpl<$Res>
    implements $PortalUserCopyWith<$Res> {
  _$PortalUserCopyWithImpl(this._self, this._then);

  final PortalUser _self;
  final $Res Function(PortalUser) _then;

/// Create a copy of PortalUser
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? username = null,Object? role = null,Object? label = null,Object? filter = freezed,Object? hiddenPages = null,Object? org = freezed,Object? ros = null,Object? level = null,Object? salesAreas = null,Object? outlet = null,Object? sapCode = freezed,Object? distributor = null,Object? zones = null,Object? nodelete = null,}) {
  return _then(PortalUser(
username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,filter: freezed == filter ? _self.filter : filter // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,hiddenPages: null == hiddenPages ? _self.hiddenPages : hiddenPages // ignore: cast_nullable_to_non_nullable
as List<String>,org: freezed == org ? _self.org : org // ignore: cast_nullable_to_non_nullable
as String?,ros: null == ros ? _self.ros : ros // ignore: cast_nullable_to_non_nullable
as List<String>,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as String,salesAreas: null == salesAreas ? _self.salesAreas : salesAreas // ignore: cast_nullable_to_non_nullable
as List<String>,outlet: null == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as bool,sapCode: freezed == sapCode ? _self.sapCode : sapCode // ignore: cast_nullable_to_non_nullable
as String?,distributor: null == distributor ? _self.distributor : distributor // ignore: cast_nullable_to_non_nullable
as bool,zones: null == zones ? _self.zones : zones // ignore: cast_nullable_to_non_nullable
as List<String>,nodelete: null == nodelete ? _self.nodelete : nodelete // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [PortalUser].
extension PortalUserPatterns on PortalUser {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PortalUser value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PortalUser() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PortalUser value)  $default,){
final _that = this;
switch (_that) {
case _PortalUser():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PortalUser value)?  $default,){
final _that = this;
switch (_that) {
case _PortalUser() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String username,  String role,  String label,  Map<String, dynamic>? filter,  List<String> hiddenPages,  String? org,  List<String> ros,  String level,  List<String> salesAreas,  bool outlet,  String? sapCode,  bool distributor,  List<String> zones,  bool nodelete)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PortalUser() when $default != null:
return $default(_that.username,_that.role,_that.label,_that.filter,_that.hiddenPages,_that.org,_that.ros,_that.level,_that.salesAreas,_that.outlet,_that.sapCode,_that.distributor,_that.zones,_that.nodelete);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String username,  String role,  String label,  Map<String, dynamic>? filter,  List<String> hiddenPages,  String? org,  List<String> ros,  String level,  List<String> salesAreas,  bool outlet,  String? sapCode,  bool distributor,  List<String> zones,  bool nodelete)  $default,) {final _that = this;
switch (_that) {
case _PortalUser():
return $default(_that.username,_that.role,_that.label,_that.filter,_that.hiddenPages,_that.org,_that.ros,_that.level,_that.salesAreas,_that.outlet,_that.sapCode,_that.distributor,_that.zones,_that.nodelete);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String username,  String role,  String label,  Map<String, dynamic>? filter,  List<String> hiddenPages,  String? org,  List<String> ros,  String level,  List<String> salesAreas,  bool outlet,  String? sapCode,  bool distributor,  List<String> zones,  bool nodelete)?  $default,) {final _that = this;
switch (_that) {
case _PortalUser() when $default != null:
return $default(_that.username,_that.role,_that.label,_that.filter,_that.hiddenPages,_that.org,_that.ros,_that.level,_that.salesAreas,_that.outlet,_that.sapCode,_that.distributor,_that.zones,_that.nodelete);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PortalUser implements PortalUser {
  const _PortalUser({required this.username, required this.role, required this.label,  Map<String, dynamic>? filter,  List<String> hiddenPages = const <String>[], this.org,  List<String> ros = const <String>[], this.level = '',  List<String> salesAreas = const <String>[], this.outlet = false, this.sapCode, this.distributor = false,  List<String> zones = const <String>[], this.nodelete = false}): _filter = filter,_hiddenPages = hiddenPages,_ros = ros,_salesAreas = salesAreas,_zones = zones;
  factory _PortalUser.fromJson(Map<String, dynamic> json) => _$PortalUserFromJson(json);

@override final  String username;
@override final  String role;
@override final  String label;
 final  Map<String, dynamic>? _filter;
@override Map<String, dynamic>? get filter {
  final value = _filter;
  if (value == null) return null;
  if (_filter is EqualUnmodifiableMapView) return _filter;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

 final  List<String> _hiddenPages;
@override@JsonKey() List<String> get hiddenPages {
  if (_hiddenPages is EqualUnmodifiableListView) return _hiddenPages;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_hiddenPages);
}

@override final  String? org;
 final  List<String> _ros;
@override@JsonKey() List<String> get ros {
  if (_ros is EqualUnmodifiableListView) return _ros;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ros);
}

@override@JsonKey() final  String level;
 final  List<String> _salesAreas;
@override@JsonKey() List<String> get salesAreas {
  if (_salesAreas is EqualUnmodifiableListView) return _salesAreas;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_salesAreas);
}

@override@JsonKey() final  bool outlet;
@override final  String? sapCode;
/// A Distributor (its own table; signs in on the Rohan Energy tab). The app shows it like the web does: as a read-only Rohan Regional Officer
/// of its area for the portal pages, plus its own Purchase Order pages.
@override@JsonKey() final  bool distributor;
 final  List<String> _zones;
@override@JsonKey() List<String> get zones {
  if (_zones is EqualUnmodifiableListView) return _zones;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_zones);
}

/// The "Admin" account type: a Rohan Energy Super Admin who cannot delete (the server refuses every delete; the app does not offer them).
@override@JsonKey() final  bool nodelete;

/// Create a copy of PortalUser
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PortalUserCopyWith<_PortalUser> get copyWith => __$PortalUserCopyWithImpl<_PortalUser>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PortalUserToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PortalUser&&(identical(other.username, username) || other.username == username)&&(identical(other.role, role) || other.role == role)&&(identical(other.label, label) || other.label == label)&&const DeepCollectionEquality().equals(other.filter, _filter)&&const DeepCollectionEquality().equals(other.hiddenPages, _hiddenPages)&&(identical(other.org, org) || other.org == org)&&const DeepCollectionEquality().equals(other.ros, _ros)&&(identical(other.level, level) || other.level == level)&&const DeepCollectionEquality().equals(other.salesAreas, _salesAreas)&&(identical(other.outlet, outlet) || other.outlet == outlet)&&(identical(other.sapCode, sapCode) || other.sapCode == sapCode)&&(identical(other.distributor, distributor) || other.distributor == distributor)&&const DeepCollectionEquality().equals(other.zones, _zones)&&(identical(other.nodelete, nodelete) || other.nodelete == nodelete));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,username,role,label,const DeepCollectionEquality().hash(_filter),const DeepCollectionEquality().hash(_hiddenPages),org,const DeepCollectionEquality().hash(_ros),level,const DeepCollectionEquality().hash(_salesAreas),outlet,sapCode,distributor,const DeepCollectionEquality().hash(_zones),nodelete);
}

@override
String toString() {
    return 'PortalUser(username: $username, role: $role, label: $label, filter: $filter, hiddenPages: $hiddenPages, org: $org, ros: $ros, level: $level, salesAreas: $salesAreas, outlet: $outlet, sapCode: $sapCode, distributor: $distributor, zones: $zones, nodelete: $nodelete)';
}


}

/// @nodoc
abstract mixin class _$PortalUserCopyWith<$Res> implements $PortalUserCopyWith<$Res> {
  factory _$PortalUserCopyWith(_PortalUser value, $Res Function(_PortalUser) _then) = __$PortalUserCopyWithImpl;
@override @useResult
$Res call({
 String username, String role, String label, Map<String, dynamic>? filter, List<String> hiddenPages, String? org, List<String> ros, String level, List<String> salesAreas, bool outlet, String? sapCode, bool distributor, List<String> zones, bool nodelete
});




}
/// @nodoc
class __$PortalUserCopyWithImpl<$Res>
    implements _$PortalUserCopyWith<$Res> {
  __$PortalUserCopyWithImpl(this._self, this._then);

  final _PortalUser _self;
  final $Res Function(_PortalUser) _then;

/// Create a copy of PortalUser
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? username = null,Object? role = null,Object? label = null,Object? filter = freezed,Object? hiddenPages = null,Object? org = freezed,Object? ros = null,Object? level = null,Object? salesAreas = null,Object? outlet = null,Object? sapCode = freezed,Object? distributor = null,Object? zones = null,Object? nodelete = null,}) {
  return _then(_PortalUser(
username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,filter: freezed == filter ? _self._filter : filter // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,hiddenPages: null == hiddenPages ? _self._hiddenPages : hiddenPages // ignore: cast_nullable_to_non_nullable
as List<String>,org: freezed == org ? _self.org : org // ignore: cast_nullable_to_non_nullable
as String?,ros: null == ros ? _self._ros : ros // ignore: cast_nullable_to_non_nullable
as List<String>,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as String,salesAreas: null == salesAreas ? _self._salesAreas : salesAreas // ignore: cast_nullable_to_non_nullable
as List<String>,outlet: null == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as bool,sapCode: freezed == sapCode ? _self.sapCode : sapCode // ignore: cast_nullable_to_non_nullable
as String?,distributor: null == distributor ? _self.distributor : distributor // ignore: cast_nullable_to_non_nullable
as bool,zones: null == zones ? _self._zones : zones // ignore: cast_nullable_to_non_nullable
as List<String>,nodelete: null == nodelete ? _self.nodelete : nodelete // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$AppPage {

 String get id; String get label;
/// Create a copy of AppPage
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppPageCopyWith<AppPage> get copyWith => _$AppPageCopyWithImpl<AppPage>(this as AppPage, _$identity);

  /// Serializes this AppPage to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as AppPage;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppPage&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.label, _this.label) || other.label == _this.label));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as AppPage;
  return Object.hash(runtimeType,_this.id,_this.label);
}

@override
String toString() {
  final _this = this as AppPage;
  return 'AppPage(id: ${_this.id}, label: ${_this.label})';
}


}

/// @nodoc
abstract mixin class $AppPageCopyWith<$Res>  {
  factory $AppPageCopyWith(AppPage value, $Res Function(AppPage) _then) = _$AppPageCopyWithImpl;
@useResult
$Res call({
 String id, String label
});




}
/// @nodoc
class _$AppPageCopyWithImpl<$Res>
    implements $AppPageCopyWith<$Res> {
  _$AppPageCopyWithImpl(this._self, this._then);

  final AppPage _self;
  final $Res Function(AppPage) _then;

/// Create a copy of AppPage
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? label = null,}) {
  return _then(AppPage(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [AppPage].
extension AppPagePatterns on AppPage {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AppPage value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AppPage() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AppPage value)  $default,){
final _that = this;
switch (_that) {
case _AppPage():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AppPage value)?  $default,){
final _that = this;
switch (_that) {
case _AppPage() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String label)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AppPage() when $default != null:
return $default(_that.id,_that.label);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String label)  $default,) {final _that = this;
switch (_that) {
case _AppPage():
return $default(_that.id,_that.label);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String label)?  $default,) {final _that = this;
switch (_that) {
case _AppPage() when $default != null:
return $default(_that.id,_that.label);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AppPage implements AppPage {
  const _AppPage({required this.id, required this.label});
  factory _AppPage.fromJson(Map<String, dynamic> json) => _$AppPageFromJson(json);

@override final  String id;
@override final  String label;

/// Create a copy of AppPage
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AppPageCopyWith<_AppPage> get copyWith => __$AppPageCopyWithImpl<_AppPage>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AppPageToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AppPage&&(identical(other.id, id) || other.id == id)&&(identical(other.label, label) || other.label == label));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,label);
}

@override
String toString() {
    return 'AppPage(id: $id, label: $label)';
}


}

/// @nodoc
abstract mixin class _$AppPageCopyWith<$Res> implements $AppPageCopyWith<$Res> {
  factory _$AppPageCopyWith(_AppPage value, $Res Function(_AppPage) _then) = __$AppPageCopyWithImpl;
@override @useResult
$Res call({
 String id, String label
});




}
/// @nodoc
class __$AppPageCopyWithImpl<$Res>
    implements _$AppPageCopyWith<$Res> {
  __$AppPageCopyWithImpl(this._self, this._then);

  final _AppPage _self;
  final $Res Function(_AppPage) _then;

/// Create a copy of AppPage
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? label = null,}) {
  return _then(_AppPage(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,label: null == label ? _self.label : label // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$SessionInfo {

 PortalUser get user; List<AppPage> get pages; bool get mustChangePassword;
/// Create a copy of SessionInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$SessionInfoCopyWith<SessionInfo> get copyWith => _$SessionInfoCopyWithImpl<SessionInfo>(this as SessionInfo, _$identity);

  /// Serializes this SessionInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as SessionInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is SessionInfo&&(identical(other.user, _this.user) || other.user == _this.user)&&const DeepCollectionEquality().equals(other.pages, _this.pages)&&(identical(other.mustChangePassword, _this.mustChangePassword) || other.mustChangePassword == _this.mustChangePassword));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as SessionInfo;
  return Object.hash(runtimeType,_this.user,const DeepCollectionEquality().hash(_this.pages),_this.mustChangePassword);
}

@override
String toString() {
  final _this = this as SessionInfo;
  return 'SessionInfo(user: ${_this.user}, pages: ${_this.pages}, mustChangePassword: ${_this.mustChangePassword})';
}


}

/// @nodoc
abstract mixin class $SessionInfoCopyWith<$Res>  {
  factory $SessionInfoCopyWith(SessionInfo value, $Res Function(SessionInfo) _then) = _$SessionInfoCopyWithImpl;
@useResult
$Res call({
 PortalUser user, List<AppPage> pages, bool mustChangePassword
});


$PortalUserCopyWith<$Res> get user;

}
/// @nodoc
class _$SessionInfoCopyWithImpl<$Res>
    implements $SessionInfoCopyWith<$Res> {
  _$SessionInfoCopyWithImpl(this._self, this._then);

  final SessionInfo _self;
  final $Res Function(SessionInfo) _then;

/// Create a copy of SessionInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? user = null,Object? pages = null,Object? mustChangePassword = null,}) {
  return _then(SessionInfo(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as PortalUser,pages: null == pages ? _self.pages : pages // ignore: cast_nullable_to_non_nullable
as List<AppPage>,mustChangePassword: null == mustChangePassword ? _self.mustChangePassword : mustChangePassword // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of SessionInfo
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PortalUserCopyWith<$Res> get user {
  
  return $PortalUserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// Adds pattern-matching-related methods to [SessionInfo].
extension SessionInfoPatterns on SessionInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _SessionInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _SessionInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _SessionInfo value)  $default,){
final _that = this;
switch (_that) {
case _SessionInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _SessionInfo value)?  $default,){
final _that = this;
switch (_that) {
case _SessionInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( PortalUser user,  List<AppPage> pages,  bool mustChangePassword)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _SessionInfo() when $default != null:
return $default(_that.user,_that.pages,_that.mustChangePassword);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( PortalUser user,  List<AppPage> pages,  bool mustChangePassword)  $default,) {final _that = this;
switch (_that) {
case _SessionInfo():
return $default(_that.user,_that.pages,_that.mustChangePassword);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( PortalUser user,  List<AppPage> pages,  bool mustChangePassword)?  $default,) {final _that = this;
switch (_that) {
case _SessionInfo() when $default != null:
return $default(_that.user,_that.pages,_that.mustChangePassword);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _SessionInfo implements SessionInfo {
  const _SessionInfo({required this.user,  List<AppPage> pages = const <AppPage>[], this.mustChangePassword = false}): _pages = pages;
  factory _SessionInfo.fromJson(Map<String, dynamic> json) => _$SessionInfoFromJson(json);

@override final  PortalUser user;
 final  List<AppPage> _pages;
@override@JsonKey() List<AppPage> get pages {
  if (_pages is EqualUnmodifiableListView) return _pages;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_pages);
}

@override@JsonKey() final  bool mustChangePassword;

/// Create a copy of SessionInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$SessionInfoCopyWith<_SessionInfo> get copyWith => __$SessionInfoCopyWithImpl<_SessionInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$SessionInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _SessionInfo&&(identical(other.user, user) || other.user == user)&&const DeepCollectionEquality().equals(other.pages, _pages)&&(identical(other.mustChangePassword, mustChangePassword) || other.mustChangePassword == mustChangePassword));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,user,const DeepCollectionEquality().hash(_pages),mustChangePassword);
}

@override
String toString() {
    return 'SessionInfo(user: $user, pages: $pages, mustChangePassword: $mustChangePassword)';
}


}

/// @nodoc
abstract mixin class _$SessionInfoCopyWith<$Res> implements $SessionInfoCopyWith<$Res> {
  factory _$SessionInfoCopyWith(_SessionInfo value, $Res Function(_SessionInfo) _then) = __$SessionInfoCopyWithImpl;
@override @useResult
$Res call({
 PortalUser user, List<AppPage> pages, bool mustChangePassword
});


@override $PortalUserCopyWith<$Res> get user;

}
/// @nodoc
class __$SessionInfoCopyWithImpl<$Res>
    implements _$SessionInfoCopyWith<$Res> {
  __$SessionInfoCopyWithImpl(this._self, this._then);

  final _SessionInfo _self;
  final $Res Function(_SessionInfo) _then;

/// Create a copy of SessionInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? user = null,Object? pages = null,Object? mustChangePassword = null,}) {
  return _then(_SessionInfo(
user: null == user ? _self.user : user // ignore: cast_nullable_to_non_nullable
as PortalUser,pages: null == pages ? _self._pages : pages // ignore: cast_nullable_to_non_nullable
as List<AppPage>,mustChangePassword: null == mustChangePassword ? _self.mustChangePassword : mustChangePassword // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of SessionInfo
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$PortalUserCopyWith<$Res> get user {
  
  return $PortalUserCopyWith<$Res>(_self.user, (value) {
    return _then(_self.copyWith(user: value));
  });
}
}


/// @nodoc
mixin _$AppVersionInfo {

 String get minAppVersion; String get latest; String get updateUrl; String get message;
/// Create a copy of AppVersionInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$AppVersionInfoCopyWith<AppVersionInfo> get copyWith => _$AppVersionInfoCopyWithImpl<AppVersionInfo>(this as AppVersionInfo, _$identity);

  /// Serializes this AppVersionInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as AppVersionInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is AppVersionInfo&&(identical(other.minAppVersion, _this.minAppVersion) || other.minAppVersion == _this.minAppVersion)&&(identical(other.latest, _this.latest) || other.latest == _this.latest)&&(identical(other.updateUrl, _this.updateUrl) || other.updateUrl == _this.updateUrl)&&(identical(other.message, _this.message) || other.message == _this.message));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as AppVersionInfo;
  return Object.hash(runtimeType,_this.minAppVersion,_this.latest,_this.updateUrl,_this.message);
}

@override
String toString() {
  final _this = this as AppVersionInfo;
  return 'AppVersionInfo(minAppVersion: ${_this.minAppVersion}, latest: ${_this.latest}, updateUrl: ${_this.updateUrl}, message: ${_this.message})';
}


}

/// @nodoc
abstract mixin class $AppVersionInfoCopyWith<$Res>  {
  factory $AppVersionInfoCopyWith(AppVersionInfo value, $Res Function(AppVersionInfo) _then) = _$AppVersionInfoCopyWithImpl;
@useResult
$Res call({
 String minAppVersion, String latest, String updateUrl, String message
});




}
/// @nodoc
class _$AppVersionInfoCopyWithImpl<$Res>
    implements $AppVersionInfoCopyWith<$Res> {
  _$AppVersionInfoCopyWithImpl(this._self, this._then);

  final AppVersionInfo _self;
  final $Res Function(AppVersionInfo) _then;

/// Create a copy of AppVersionInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? minAppVersion = null,Object? latest = null,Object? updateUrl = null,Object? message = null,}) {
  return _then(AppVersionInfo(
minAppVersion: null == minAppVersion ? _self.minAppVersion : minAppVersion // ignore: cast_nullable_to_non_nullable
as String,latest: null == latest ? _self.latest : latest // ignore: cast_nullable_to_non_nullable
as String,updateUrl: null == updateUrl ? _self.updateUrl : updateUrl // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [AppVersionInfo].
extension AppVersionInfoPatterns on AppVersionInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _AppVersionInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _AppVersionInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _AppVersionInfo value)  $default,){
final _that = this;
switch (_that) {
case _AppVersionInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _AppVersionInfo value)?  $default,){
final _that = this;
switch (_that) {
case _AppVersionInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String minAppVersion,  String latest,  String updateUrl,  String message)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _AppVersionInfo() when $default != null:
return $default(_that.minAppVersion,_that.latest,_that.updateUrl,_that.message);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String minAppVersion,  String latest,  String updateUrl,  String message)  $default,) {final _that = this;
switch (_that) {
case _AppVersionInfo():
return $default(_that.minAppVersion,_that.latest,_that.updateUrl,_that.message);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String minAppVersion,  String latest,  String updateUrl,  String message)?  $default,) {final _that = this;
switch (_that) {
case _AppVersionInfo() when $default != null:
return $default(_that.minAppVersion,_that.latest,_that.updateUrl,_that.message);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _AppVersionInfo implements AppVersionInfo {
  const _AppVersionInfo({required this.minAppVersion, required this.latest, this.updateUrl = '', this.message = ''});
  factory _AppVersionInfo.fromJson(Map<String, dynamic> json) => _$AppVersionInfoFromJson(json);

@override final  String minAppVersion;
@override final  String latest;
@override@JsonKey() final  String updateUrl;
@override@JsonKey() final  String message;

/// Create a copy of AppVersionInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$AppVersionInfoCopyWith<_AppVersionInfo> get copyWith => __$AppVersionInfoCopyWithImpl<_AppVersionInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$AppVersionInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _AppVersionInfo&&(identical(other.minAppVersion, minAppVersion) || other.minAppVersion == minAppVersion)&&(identical(other.latest, latest) || other.latest == latest)&&(identical(other.updateUrl, updateUrl) || other.updateUrl == updateUrl)&&(identical(other.message, message) || other.message == message));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,minAppVersion,latest,updateUrl,message);
}

@override
String toString() {
    return 'AppVersionInfo(minAppVersion: $minAppVersion, latest: $latest, updateUrl: $updateUrl, message: $message)';
}


}

/// @nodoc
abstract mixin class _$AppVersionInfoCopyWith<$Res> implements $AppVersionInfoCopyWith<$Res> {
  factory _$AppVersionInfoCopyWith(_AppVersionInfo value, $Res Function(_AppVersionInfo) _then) = __$AppVersionInfoCopyWithImpl;
@override @useResult
$Res call({
 String minAppVersion, String latest, String updateUrl, String message
});




}
/// @nodoc
class __$AppVersionInfoCopyWithImpl<$Res>
    implements _$AppVersionInfoCopyWith<$Res> {
  __$AppVersionInfoCopyWithImpl(this._self, this._then);

  final _AppVersionInfo _self;
  final $Res Function(_AppVersionInfo) _then;

/// Create a copy of AppVersionInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? minAppVersion = null,Object? latest = null,Object? updateUrl = null,Object? message = null,}) {
  return _then(_AppVersionInfo(
minAppVersion: null == minAppVersion ? _self.minAppVersion : minAppVersion // ignore: cast_nullable_to_non_nullable
as String,latest: null == latest ? _self.latest : latest // ignore: cast_nullable_to_non_nullable
as String,updateUrl: null == updateUrl ? _self.updateUrl : updateUrl // ignore: cast_nullable_to_non_nullable
as String,message: null == message ? _self.message : message // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
