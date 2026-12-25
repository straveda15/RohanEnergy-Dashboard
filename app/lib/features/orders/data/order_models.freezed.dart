// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'order_models.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;

/// @nodoc
mixin _$OrdersMeta {

 MetaMe get me; List<ProductInfo> get products; List<PriceInfo> get prices; List<StockInfo> get stock; bool get stockEnabled; Map<String, dynamic> get zones; MetaPerms get perms; MetaCount get awaiting;/// orders per status among those this user sees; the web's My Orders badge is counts.pending
 MetaCounts get counts; FileRule get pod; FileRule get receipt; MetaReturns get ret;/// what the app offers on New Order, by the server's rules (the web's "Set prices" and "Bulk order" buttons)
 MetaAppCaps get appCaps;/// May this user change the FOC page? (Rohan Super Admin / Admin always, Rohan Zone / Regional Officers when Permissions allows; everybody else only views it.)
 bool get focEdit;/// May this user change the Rate / GST % and the FOC of each line while placing an order? (Rohan officers always, HPCL by the Permissions switches.)
 bool get rateFoc;/// The last change of the FOC scheme ({v, at}): the "FOC scheme has changed" banner.
 FocAnn? get focAnn;
/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrdersMetaCopyWith<OrdersMeta> get copyWith => _$OrdersMetaCopyWithImpl<OrdersMeta>(this as OrdersMeta, _$identity);

  /// Serializes this OrdersMeta to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as OrdersMeta;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OrdersMeta&&(identical(other.me, _this.me) || other.me == _this.me)&&const DeepCollectionEquality().equals(other.products, _this.products)&&const DeepCollectionEquality().equals(other.prices, _this.prices)&&const DeepCollectionEquality().equals(other.stock, _this.stock)&&(identical(other.stockEnabled, _this.stockEnabled) || other.stockEnabled == _this.stockEnabled)&&const DeepCollectionEquality().equals(other.zones, _this.zones)&&(identical(other.perms, _this.perms) || other.perms == _this.perms)&&(identical(other.awaiting, _this.awaiting) || other.awaiting == _this.awaiting)&&(identical(other.counts, _this.counts) || other.counts == _this.counts)&&(identical(other.pod, _this.pod) || other.pod == _this.pod)&&(identical(other.receipt, _this.receipt) || other.receipt == _this.receipt)&&(identical(other.ret, _this.ret) || other.ret == _this.ret)&&(identical(other.appCaps, _this.appCaps) || other.appCaps == _this.appCaps)&&(identical(other.focEdit, _this.focEdit) || other.focEdit == _this.focEdit)&&(identical(other.rateFoc, _this.rateFoc) || other.rateFoc == _this.rateFoc)&&(identical(other.focAnn, _this.focAnn) || other.focAnn == _this.focAnn));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OrdersMeta;
  return Object.hash(runtimeType,_this.me,const DeepCollectionEquality().hash(_this.products),const DeepCollectionEquality().hash(_this.prices),const DeepCollectionEquality().hash(_this.stock),_this.stockEnabled,const DeepCollectionEquality().hash(_this.zones),_this.perms,_this.awaiting,_this.counts,_this.pod,_this.receipt,_this.ret,_this.appCaps,_this.focEdit,_this.rateFoc,_this.focAnn);
}

@override
String toString() {
  final _this = this as OrdersMeta;
  return 'OrdersMeta(me: ${_this.me}, products: ${_this.products}, prices: ${_this.prices}, stock: ${_this.stock}, stockEnabled: ${_this.stockEnabled}, zones: ${_this.zones}, perms: ${_this.perms}, awaiting: ${_this.awaiting}, counts: ${_this.counts}, pod: ${_this.pod}, receipt: ${_this.receipt}, ret: ${_this.ret}, appCaps: ${_this.appCaps}, focEdit: ${_this.focEdit}, rateFoc: ${_this.rateFoc}, focAnn: ${_this.focAnn})';
}


}

/// @nodoc
abstract mixin class $OrdersMetaCopyWith<$Res>  {
  factory $OrdersMetaCopyWith(OrdersMeta value, $Res Function(OrdersMeta) _then) = _$OrdersMetaCopyWithImpl;
@useResult
$Res call({
 MetaMe me, List<ProductInfo> products, List<PriceInfo> prices, List<StockInfo> stock, bool stockEnabled, Map<String, dynamic> zones, MetaPerms perms, MetaCount awaiting, MetaCounts counts, FileRule pod, FileRule receipt, MetaReturns ret, MetaAppCaps appCaps, bool focEdit, bool rateFoc, FocAnn? focAnn
});


$MetaMeCopyWith<$Res> get me;$MetaPermsCopyWith<$Res> get perms;$MetaCountCopyWith<$Res> get awaiting;$MetaCountsCopyWith<$Res> get counts;$FileRuleCopyWith<$Res> get pod;$FileRuleCopyWith<$Res> get receipt;$MetaReturnsCopyWith<$Res> get ret;$MetaAppCapsCopyWith<$Res> get appCaps;$FocAnnCopyWith<$Res>? get focAnn;

}
/// @nodoc
class _$OrdersMetaCopyWithImpl<$Res>
    implements $OrdersMetaCopyWith<$Res> {
  _$OrdersMetaCopyWithImpl(this._self, this._then);

  final OrdersMeta _self;
  final $Res Function(OrdersMeta) _then;

/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? me = null,Object? products = null,Object? prices = null,Object? stock = null,Object? stockEnabled = null,Object? zones = null,Object? perms = null,Object? awaiting = null,Object? counts = null,Object? pod = null,Object? receipt = null,Object? ret = null,Object? appCaps = null,Object? focEdit = null,Object? rateFoc = null,Object? focAnn = freezed,}) {
  return _then(OrdersMeta(
me: null == me ? _self.me : me // ignore: cast_nullable_to_non_nullable
as MetaMe,products: null == products ? _self.products : products // ignore: cast_nullable_to_non_nullable
as List<ProductInfo>,prices: null == prices ? _self.prices : prices // ignore: cast_nullable_to_non_nullable
as List<PriceInfo>,stock: null == stock ? _self.stock : stock // ignore: cast_nullable_to_non_nullable
as List<StockInfo>,stockEnabled: null == stockEnabled ? _self.stockEnabled : stockEnabled // ignore: cast_nullable_to_non_nullable
as bool,zones: null == zones ? _self.zones : zones // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,perms: null == perms ? _self.perms : perms // ignore: cast_nullable_to_non_nullable
as MetaPerms,awaiting: null == awaiting ? _self.awaiting : awaiting // ignore: cast_nullable_to_non_nullable
as MetaCount,counts: null == counts ? _self.counts : counts // ignore: cast_nullable_to_non_nullable
as MetaCounts,pod: null == pod ? _self.pod : pod // ignore: cast_nullable_to_non_nullable
as FileRule,receipt: null == receipt ? _self.receipt : receipt // ignore: cast_nullable_to_non_nullable
as FileRule,ret: null == ret ? _self.ret : ret // ignore: cast_nullable_to_non_nullable
as MetaReturns,appCaps: null == appCaps ? _self.appCaps : appCaps // ignore: cast_nullable_to_non_nullable
as MetaAppCaps,focEdit: null == focEdit ? _self.focEdit : focEdit // ignore: cast_nullable_to_non_nullable
as bool,rateFoc: null == rateFoc ? _self.rateFoc : rateFoc // ignore: cast_nullable_to_non_nullable
as bool,focAnn: freezed == focAnn ? _self.focAnn : focAnn // ignore: cast_nullable_to_non_nullable
as FocAnn?,
  ));
}
/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaMeCopyWith<$Res> get me {
  
  return $MetaMeCopyWith<$Res>(_self.me, (value) {
    return _then(_self.copyWith(me: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaPermsCopyWith<$Res> get perms {
  
  return $MetaPermsCopyWith<$Res>(_self.perms, (value) {
    return _then(_self.copyWith(perms: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaCountCopyWith<$Res> get awaiting {
  
  return $MetaCountCopyWith<$Res>(_self.awaiting, (value) {
    return _then(_self.copyWith(awaiting: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaCountsCopyWith<$Res> get counts {
  
  return $MetaCountsCopyWith<$Res>(_self.counts, (value) {
    return _then(_self.copyWith(counts: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FileRuleCopyWith<$Res> get pod {
  
  return $FileRuleCopyWith<$Res>(_self.pod, (value) {
    return _then(_self.copyWith(pod: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FileRuleCopyWith<$Res> get receipt {
  
  return $FileRuleCopyWith<$Res>(_self.receipt, (value) {
    return _then(_self.copyWith(receipt: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaReturnsCopyWith<$Res> get ret {
  
  return $MetaReturnsCopyWith<$Res>(_self.ret, (value) {
    return _then(_self.copyWith(ret: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaAppCapsCopyWith<$Res> get appCaps {
  
  return $MetaAppCapsCopyWith<$Res>(_self.appCaps, (value) {
    return _then(_self.copyWith(appCaps: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FocAnnCopyWith<$Res>? get focAnn {
    if (_self.focAnn == null) {
    return null;
  }

  return $FocAnnCopyWith<$Res>(_self.focAnn!, (value) {
    return _then(_self.copyWith(focAnn: value));
  });
}
}


/// Adds pattern-matching-related methods to [OrdersMeta].
extension OrdersMetaPatterns on OrdersMeta {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OrdersMeta value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OrdersMeta() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OrdersMeta value)  $default,){
final _that = this;
switch (_that) {
case _OrdersMeta():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OrdersMeta value)?  $default,){
final _that = this;
switch (_that) {
case _OrdersMeta() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( MetaMe me,  List<ProductInfo> products,  List<PriceInfo> prices,  List<StockInfo> stock,  bool stockEnabled,  Map<String, dynamic> zones,  MetaPerms perms,  MetaCount awaiting,  MetaCounts counts,  FileRule pod,  FileRule receipt,  MetaReturns ret,  MetaAppCaps appCaps,  bool focEdit,  bool rateFoc,  FocAnn? focAnn)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OrdersMeta() when $default != null:
return $default(_that.me,_that.products,_that.prices,_that.stock,_that.stockEnabled,_that.zones,_that.perms,_that.awaiting,_that.counts,_that.pod,_that.receipt,_that.ret,_that.appCaps,_that.focEdit,_that.rateFoc,_that.focAnn);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( MetaMe me,  List<ProductInfo> products,  List<PriceInfo> prices,  List<StockInfo> stock,  bool stockEnabled,  Map<String, dynamic> zones,  MetaPerms perms,  MetaCount awaiting,  MetaCounts counts,  FileRule pod,  FileRule receipt,  MetaReturns ret,  MetaAppCaps appCaps,  bool focEdit,  bool rateFoc,  FocAnn? focAnn)  $default,) {final _that = this;
switch (_that) {
case _OrdersMeta():
return $default(_that.me,_that.products,_that.prices,_that.stock,_that.stockEnabled,_that.zones,_that.perms,_that.awaiting,_that.counts,_that.pod,_that.receipt,_that.ret,_that.appCaps,_that.focEdit,_that.rateFoc,_that.focAnn);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( MetaMe me,  List<ProductInfo> products,  List<PriceInfo> prices,  List<StockInfo> stock,  bool stockEnabled,  Map<String, dynamic> zones,  MetaPerms perms,  MetaCount awaiting,  MetaCounts counts,  FileRule pod,  FileRule receipt,  MetaReturns ret,  MetaAppCaps appCaps,  bool focEdit,  bool rateFoc,  FocAnn? focAnn)?  $default,) {final _that = this;
switch (_that) {
case _OrdersMeta() when $default != null:
return $default(_that.me,_that.products,_that.prices,_that.stock,_that.stockEnabled,_that.zones,_that.perms,_that.awaiting,_that.counts,_that.pod,_that.receipt,_that.ret,_that.appCaps,_that.focEdit,_that.rateFoc,_that.focAnn);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OrdersMeta implements OrdersMeta {
  const _OrdersMeta({required this.me,  List<ProductInfo> products = const <ProductInfo>[],  List<PriceInfo> prices = const <PriceInfo>[],  List<StockInfo> stock = const <StockInfo>[], this.stockEnabled = false,  Map<String, dynamic> zones = const <String, dynamic>{}, this.perms = const MetaPerms(), this.awaiting = const MetaCount(), this.counts = const MetaCounts(), this.pod = const FileRule(), this.receipt = const FileRule(), this.ret = const MetaReturns(), this.appCaps = const MetaAppCaps(), this.focEdit = false, this.rateFoc = false, this.focAnn}): _products = products,_prices = prices,_stock = stock,_zones = zones;
  factory _OrdersMeta.fromJson(Map<String, dynamic> json) => _$OrdersMetaFromJson(json);

@override final  MetaMe me;
 final  List<ProductInfo> _products;
@override@JsonKey() List<ProductInfo> get products {
  if (_products is EqualUnmodifiableListView) return _products;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_products);
}

 final  List<PriceInfo> _prices;
@override@JsonKey() List<PriceInfo> get prices {
  if (_prices is EqualUnmodifiableListView) return _prices;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_prices);
}

 final  List<StockInfo> _stock;
@override@JsonKey() List<StockInfo> get stock {
  if (_stock is EqualUnmodifiableListView) return _stock;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_stock);
}

@override@JsonKey() final  bool stockEnabled;
 final  Map<String, dynamic> _zones;
@override@JsonKey() Map<String, dynamic> get zones {
  if (_zones is EqualUnmodifiableMapView) return _zones;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_zones);
}

@override@JsonKey() final  MetaPerms perms;
@override@JsonKey() final  MetaCount awaiting;
/// orders per status among those this user sees; the web's My Orders badge is counts.pending
@override@JsonKey() final  MetaCounts counts;
@override@JsonKey() final  FileRule pod;
@override@JsonKey() final  FileRule receipt;
@override@JsonKey() final  MetaReturns ret;
/// what the app offers on New Order, by the server's rules (the web's "Set prices" and "Bulk order" buttons)
@override@JsonKey() final  MetaAppCaps appCaps;
/// May this user change the FOC page? (Rohan Super Admin / Admin always, Rohan Zone / Regional Officers when Permissions allows; everybody else only views it.)
@override@JsonKey() final  bool focEdit;
/// May this user change the Rate / GST % and the FOC of each line while placing an order? (Rohan officers always, HPCL by the Permissions switches.)
@override@JsonKey() final  bool rateFoc;
/// The last change of the FOC scheme ({v, at}): the "FOC scheme has changed" banner.
@override final  FocAnn? focAnn;

/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrdersMetaCopyWith<_OrdersMeta> get copyWith => __$OrdersMetaCopyWithImpl<_OrdersMeta>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OrdersMetaToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OrdersMeta&&(identical(other.me, me) || other.me == me)&&const DeepCollectionEquality().equals(other.products, _products)&&const DeepCollectionEquality().equals(other.prices, _prices)&&const DeepCollectionEquality().equals(other.stock, _stock)&&(identical(other.stockEnabled, stockEnabled) || other.stockEnabled == stockEnabled)&&const DeepCollectionEquality().equals(other.zones, _zones)&&(identical(other.perms, perms) || other.perms == perms)&&(identical(other.awaiting, awaiting) || other.awaiting == awaiting)&&(identical(other.counts, counts) || other.counts == counts)&&(identical(other.pod, pod) || other.pod == pod)&&(identical(other.receipt, receipt) || other.receipt == receipt)&&(identical(other.ret, ret) || other.ret == ret)&&(identical(other.appCaps, appCaps) || other.appCaps == appCaps)&&(identical(other.focEdit, focEdit) || other.focEdit == focEdit)&&(identical(other.rateFoc, rateFoc) || other.rateFoc == rateFoc)&&(identical(other.focAnn, focAnn) || other.focAnn == focAnn));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,me,const DeepCollectionEquality().hash(_products),const DeepCollectionEquality().hash(_prices),const DeepCollectionEquality().hash(_stock),stockEnabled,const DeepCollectionEquality().hash(_zones),perms,awaiting,counts,pod,receipt,ret,appCaps,focEdit,rateFoc,focAnn);
}

@override
String toString() {
    return 'OrdersMeta(me: $me, products: $products, prices: $prices, stock: $stock, stockEnabled: $stockEnabled, zones: $zones, perms: $perms, awaiting: $awaiting, counts: $counts, pod: $pod, receipt: $receipt, ret: $ret, appCaps: $appCaps, focEdit: $focEdit, rateFoc: $rateFoc, focAnn: $focAnn)';
}


}

/// @nodoc
abstract mixin class _$OrdersMetaCopyWith<$Res> implements $OrdersMetaCopyWith<$Res> {
  factory _$OrdersMetaCopyWith(_OrdersMeta value, $Res Function(_OrdersMeta) _then) = __$OrdersMetaCopyWithImpl;
@override @useResult
$Res call({
 MetaMe me, List<ProductInfo> products, List<PriceInfo> prices, List<StockInfo> stock, bool stockEnabled, Map<String, dynamic> zones, MetaPerms perms, MetaCount awaiting, MetaCounts counts, FileRule pod, FileRule receipt, MetaReturns ret, MetaAppCaps appCaps, bool focEdit, bool rateFoc, FocAnn? focAnn
});


@override $MetaMeCopyWith<$Res> get me;@override $MetaPermsCopyWith<$Res> get perms;@override $MetaCountCopyWith<$Res> get awaiting;@override $MetaCountsCopyWith<$Res> get counts;@override $FileRuleCopyWith<$Res> get pod;@override $FileRuleCopyWith<$Res> get receipt;@override $MetaReturnsCopyWith<$Res> get ret;@override $MetaAppCapsCopyWith<$Res> get appCaps;@override $FocAnnCopyWith<$Res>? get focAnn;

}
/// @nodoc
class __$OrdersMetaCopyWithImpl<$Res>
    implements _$OrdersMetaCopyWith<$Res> {
  __$OrdersMetaCopyWithImpl(this._self, this._then);

  final _OrdersMeta _self;
  final $Res Function(_OrdersMeta) _then;

/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? me = null,Object? products = null,Object? prices = null,Object? stock = null,Object? stockEnabled = null,Object? zones = null,Object? perms = null,Object? awaiting = null,Object? counts = null,Object? pod = null,Object? receipt = null,Object? ret = null,Object? appCaps = null,Object? focEdit = null,Object? rateFoc = null,Object? focAnn = freezed,}) {
  return _then(_OrdersMeta(
me: null == me ? _self.me : me // ignore: cast_nullable_to_non_nullable
as MetaMe,products: null == products ? _self._products : products // ignore: cast_nullable_to_non_nullable
as List<ProductInfo>,prices: null == prices ? _self._prices : prices // ignore: cast_nullable_to_non_nullable
as List<PriceInfo>,stock: null == stock ? _self._stock : stock // ignore: cast_nullable_to_non_nullable
as List<StockInfo>,stockEnabled: null == stockEnabled ? _self.stockEnabled : stockEnabled // ignore: cast_nullable_to_non_nullable
as bool,zones: null == zones ? _self._zones : zones // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,perms: null == perms ? _self.perms : perms // ignore: cast_nullable_to_non_nullable
as MetaPerms,awaiting: null == awaiting ? _self.awaiting : awaiting // ignore: cast_nullable_to_non_nullable
as MetaCount,counts: null == counts ? _self.counts : counts // ignore: cast_nullable_to_non_nullable
as MetaCounts,pod: null == pod ? _self.pod : pod // ignore: cast_nullable_to_non_nullable
as FileRule,receipt: null == receipt ? _self.receipt : receipt // ignore: cast_nullable_to_non_nullable
as FileRule,ret: null == ret ? _self.ret : ret // ignore: cast_nullable_to_non_nullable
as MetaReturns,appCaps: null == appCaps ? _self.appCaps : appCaps // ignore: cast_nullable_to_non_nullable
as MetaAppCaps,focEdit: null == focEdit ? _self.focEdit : focEdit // ignore: cast_nullable_to_non_nullable
as bool,rateFoc: null == rateFoc ? _self.rateFoc : rateFoc // ignore: cast_nullable_to_non_nullable
as bool,focAnn: freezed == focAnn ? _self.focAnn : focAnn // ignore: cast_nullable_to_non_nullable
as FocAnn?,
  ));
}

/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaMeCopyWith<$Res> get me {
  
  return $MetaMeCopyWith<$Res>(_self.me, (value) {
    return _then(_self.copyWith(me: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaPermsCopyWith<$Res> get perms {
  
  return $MetaPermsCopyWith<$Res>(_self.perms, (value) {
    return _then(_self.copyWith(perms: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaCountCopyWith<$Res> get awaiting {
  
  return $MetaCountCopyWith<$Res>(_self.awaiting, (value) {
    return _then(_self.copyWith(awaiting: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaCountsCopyWith<$Res> get counts {
  
  return $MetaCountsCopyWith<$Res>(_self.counts, (value) {
    return _then(_self.copyWith(counts: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FileRuleCopyWith<$Res> get pod {
  
  return $FileRuleCopyWith<$Res>(_self.pod, (value) {
    return _then(_self.copyWith(pod: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FileRuleCopyWith<$Res> get receipt {
  
  return $FileRuleCopyWith<$Res>(_self.receipt, (value) {
    return _then(_self.copyWith(receipt: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaReturnsCopyWith<$Res> get ret {
  
  return $MetaReturnsCopyWith<$Res>(_self.ret, (value) {
    return _then(_self.copyWith(ret: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaAppCapsCopyWith<$Res> get appCaps {
  
  return $MetaAppCapsCopyWith<$Res>(_self.appCaps, (value) {
    return _then(_self.copyWith(appCaps: value));
  });
}/// Create a copy of OrdersMeta
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$FocAnnCopyWith<$Res>? get focAnn {
    if (_self.focAnn == null) {
    return null;
  }

  return $FocAnnCopyWith<$Res>(_self.focAnn!, (value) {
    return _then(_self.copyWith(focAnn: value));
  });
}
}


/// @nodoc
mixin _$FocAnn {

 int get v; String get at;
/// Create a copy of FocAnn
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FocAnnCopyWith<FocAnn> get copyWith => _$FocAnnCopyWithImpl<FocAnn>(this as FocAnn, _$identity);

  /// Serializes this FocAnn to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as FocAnn;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FocAnn&&(identical(other.v, _this.v) || other.v == _this.v)&&(identical(other.at, _this.at) || other.at == _this.at));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as FocAnn;
  return Object.hash(runtimeType,_this.v,_this.at);
}

@override
String toString() {
  final _this = this as FocAnn;
  return 'FocAnn(v: ${_this.v}, at: ${_this.at})';
}


}

/// @nodoc
abstract mixin class $FocAnnCopyWith<$Res>  {
  factory $FocAnnCopyWith(FocAnn value, $Res Function(FocAnn) _then) = _$FocAnnCopyWithImpl;
@useResult
$Res call({
 int v, String at
});




}
/// @nodoc
class _$FocAnnCopyWithImpl<$Res>
    implements $FocAnnCopyWith<$Res> {
  _$FocAnnCopyWithImpl(this._self, this._then);

  final FocAnn _self;
  final $Res Function(FocAnn) _then;

/// Create a copy of FocAnn
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? v = null,Object? at = null,}) {
  return _then(FocAnn(
v: null == v ? _self.v : v // ignore: cast_nullable_to_non_nullable
as int,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [FocAnn].
extension FocAnnPatterns on FocAnn {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FocAnn value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FocAnn() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FocAnn value)  $default,){
final _that = this;
switch (_that) {
case _FocAnn():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FocAnn value)?  $default,){
final _that = this;
switch (_that) {
case _FocAnn() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int v,  String at)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FocAnn() when $default != null:
return $default(_that.v,_that.at);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int v,  String at)  $default,) {final _that = this;
switch (_that) {
case _FocAnn():
return $default(_that.v,_that.at);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int v,  String at)?  $default,) {final _that = this;
switch (_that) {
case _FocAnn() when $default != null:
return $default(_that.v,_that.at);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FocAnn implements FocAnn {
  const _FocAnn({this.v = 0, this.at = ''});
  factory _FocAnn.fromJson(Map<String, dynamic> json) => _$FocAnnFromJson(json);

@override@JsonKey() final  int v;
@override@JsonKey() final  String at;

/// Create a copy of FocAnn
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FocAnnCopyWith<_FocAnn> get copyWith => __$FocAnnCopyWithImpl<_FocAnn>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FocAnnToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FocAnn&&(identical(other.v, v) || other.v == v)&&(identical(other.at, at) || other.at == at));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,v,at);
}

@override
String toString() {
    return 'FocAnn(v: $v, at: $at)';
}


}

/// @nodoc
abstract mixin class _$FocAnnCopyWith<$Res> implements $FocAnnCopyWith<$Res> {
  factory _$FocAnnCopyWith(_FocAnn value, $Res Function(_FocAnn) _then) = __$FocAnnCopyWithImpl;
@override @useResult
$Res call({
 int v, String at
});




}
/// @nodoc
class __$FocAnnCopyWithImpl<$Res>
    implements _$FocAnnCopyWith<$Res> {
  __$FocAnnCopyWithImpl(this._self, this._then);

  final _FocAnn _self;
  final $Res Function(_FocAnn) _then;

/// Create a copy of FocAnn
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? v = null,Object? at = null,}) {
  return _then(_FocAnn(
v: null == v ? _self.v : v // ignore: cast_nullable_to_non_nullable
as int,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$MetaPerms {

 bool get paymentStep; bool get autoInvoice;
/// Create a copy of MetaPerms
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MetaPermsCopyWith<MetaPerms> get copyWith => _$MetaPermsCopyWithImpl<MetaPerms>(this as MetaPerms, _$identity);

  /// Serializes this MetaPerms to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MetaPerms;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MetaPerms&&(identical(other.paymentStep, _this.paymentStep) || other.paymentStep == _this.paymentStep)&&(identical(other.autoInvoice, _this.autoInvoice) || other.autoInvoice == _this.autoInvoice));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MetaPerms;
  return Object.hash(runtimeType,_this.paymentStep,_this.autoInvoice);
}

@override
String toString() {
  final _this = this as MetaPerms;
  return 'MetaPerms(paymentStep: ${_this.paymentStep}, autoInvoice: ${_this.autoInvoice})';
}


}

/// @nodoc
abstract mixin class $MetaPermsCopyWith<$Res>  {
  factory $MetaPermsCopyWith(MetaPerms value, $Res Function(MetaPerms) _then) = _$MetaPermsCopyWithImpl;
@useResult
$Res call({
 bool paymentStep, bool autoInvoice
});




}
/// @nodoc
class _$MetaPermsCopyWithImpl<$Res>
    implements $MetaPermsCopyWith<$Res> {
  _$MetaPermsCopyWithImpl(this._self, this._then);

  final MetaPerms _self;
  final $Res Function(MetaPerms) _then;

/// Create a copy of MetaPerms
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? paymentStep = null,Object? autoInvoice = null,}) {
  return _then(MetaPerms(
paymentStep: null == paymentStep ? _self.paymentStep : paymentStep // ignore: cast_nullable_to_non_nullable
as bool,autoInvoice: null == autoInvoice ? _self.autoInvoice : autoInvoice // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [MetaPerms].
extension MetaPermsPatterns on MetaPerms {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MetaPerms value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MetaPerms() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MetaPerms value)  $default,){
final _that = this;
switch (_that) {
case _MetaPerms():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MetaPerms value)?  $default,){
final _that = this;
switch (_that) {
case _MetaPerms() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool paymentStep,  bool autoInvoice)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MetaPerms() when $default != null:
return $default(_that.paymentStep,_that.autoInvoice);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool paymentStep,  bool autoInvoice)  $default,) {final _that = this;
switch (_that) {
case _MetaPerms():
return $default(_that.paymentStep,_that.autoInvoice);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool paymentStep,  bool autoInvoice)?  $default,) {final _that = this;
switch (_that) {
case _MetaPerms() when $default != null:
return $default(_that.paymentStep,_that.autoInvoice);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MetaPerms implements MetaPerms {
  const _MetaPerms({this.paymentStep = true, this.autoInvoice = true});
  factory _MetaPerms.fromJson(Map<String, dynamic> json) => _$MetaPermsFromJson(json);

@override@JsonKey() final  bool paymentStep;
@override@JsonKey() final  bool autoInvoice;

/// Create a copy of MetaPerms
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MetaPermsCopyWith<_MetaPerms> get copyWith => __$MetaPermsCopyWithImpl<_MetaPerms>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MetaPermsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MetaPerms&&(identical(other.paymentStep, paymentStep) || other.paymentStep == paymentStep)&&(identical(other.autoInvoice, autoInvoice) || other.autoInvoice == autoInvoice));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,paymentStep,autoInvoice);
}

@override
String toString() {
    return 'MetaPerms(paymentStep: $paymentStep, autoInvoice: $autoInvoice)';
}


}

/// @nodoc
abstract mixin class _$MetaPermsCopyWith<$Res> implements $MetaPermsCopyWith<$Res> {
  factory _$MetaPermsCopyWith(_MetaPerms value, $Res Function(_MetaPerms) _then) = __$MetaPermsCopyWithImpl;
@override @useResult
$Res call({
 bool paymentStep, bool autoInvoice
});




}
/// @nodoc
class __$MetaPermsCopyWithImpl<$Res>
    implements _$MetaPermsCopyWith<$Res> {
  __$MetaPermsCopyWithImpl(this._self, this._then);

  final _MetaPerms _self;
  final $Res Function(_MetaPerms) _then;

/// Create a copy of MetaPerms
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? paymentStep = null,Object? autoInvoice = null,}) {
  return _then(_MetaPerms(
paymentStep: null == paymentStep ? _self.paymentStep : paymentStep // ignore: cast_nullable_to_non_nullable
as bool,autoInvoice: null == autoInvoice ? _self.autoInvoice : autoInvoice // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$FileRule {

 int get maxBytes; List<String> get types;
/// Create a copy of FileRule
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$FileRuleCopyWith<FileRule> get copyWith => _$FileRuleCopyWithImpl<FileRule>(this as FileRule, _$identity);

  /// Serializes this FileRule to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as FileRule;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is FileRule&&(identical(other.maxBytes, _this.maxBytes) || other.maxBytes == _this.maxBytes)&&const DeepCollectionEquality().equals(other.types, _this.types));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as FileRule;
  return Object.hash(runtimeType,_this.maxBytes,const DeepCollectionEquality().hash(_this.types));
}

@override
String toString() {
  final _this = this as FileRule;
  return 'FileRule(maxBytes: ${_this.maxBytes}, types: ${_this.types})';
}


}

/// @nodoc
abstract mixin class $FileRuleCopyWith<$Res>  {
  factory $FileRuleCopyWith(FileRule value, $Res Function(FileRule) _then) = _$FileRuleCopyWithImpl;
@useResult
$Res call({
 int maxBytes, List<String> types
});




}
/// @nodoc
class _$FileRuleCopyWithImpl<$Res>
    implements $FileRuleCopyWith<$Res> {
  _$FileRuleCopyWithImpl(this._self, this._then);

  final FileRule _self;
  final $Res Function(FileRule) _then;

/// Create a copy of FileRule
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? maxBytes = null,Object? types = null,}) {
  return _then(FileRule(
maxBytes: null == maxBytes ? _self.maxBytes : maxBytes // ignore: cast_nullable_to_non_nullable
as int,types: null == types ? _self.types : types // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [FileRule].
extension FileRulePatterns on FileRule {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _FileRule value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _FileRule() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _FileRule value)  $default,){
final _that = this;
switch (_that) {
case _FileRule():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _FileRule value)?  $default,){
final _that = this;
switch (_that) {
case _FileRule() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int maxBytes,  List<String> types)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _FileRule() when $default != null:
return $default(_that.maxBytes,_that.types);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int maxBytes,  List<String> types)  $default,) {final _that = this;
switch (_that) {
case _FileRule():
return $default(_that.maxBytes,_that.types);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int maxBytes,  List<String> types)?  $default,) {final _that = this;
switch (_that) {
case _FileRule() when $default != null:
return $default(_that.maxBytes,_that.types);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _FileRule implements FileRule {
  const _FileRule({this.maxBytes = 10485760,  List<String> types = const <String>['pdf']}): _types = types;
  factory _FileRule.fromJson(Map<String, dynamic> json) => _$FileRuleFromJson(json);

@override@JsonKey() final  int maxBytes;
 final  List<String> _types;
@override@JsonKey() List<String> get types {
  if (_types is EqualUnmodifiableListView) return _types;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_types);
}


/// Create a copy of FileRule
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$FileRuleCopyWith<_FileRule> get copyWith => __$FileRuleCopyWithImpl<_FileRule>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$FileRuleToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _FileRule&&(identical(other.maxBytes, maxBytes) || other.maxBytes == maxBytes)&&const DeepCollectionEquality().equals(other.types, _types));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,maxBytes,const DeepCollectionEquality().hash(_types));
}

@override
String toString() {
    return 'FileRule(maxBytes: $maxBytes, types: $types)';
}


}

/// @nodoc
abstract mixin class _$FileRuleCopyWith<$Res> implements $FileRuleCopyWith<$Res> {
  factory _$FileRuleCopyWith(_FileRule value, $Res Function(_FileRule) _then) = __$FileRuleCopyWithImpl;
@override @useResult
$Res call({
 int maxBytes, List<String> types
});




}
/// @nodoc
class __$FileRuleCopyWithImpl<$Res>
    implements _$FileRuleCopyWith<$Res> {
  __$FileRuleCopyWithImpl(this._self, this._then);

  final _FileRule _self;
  final $Res Function(_FileRule) _then;

/// Create a copy of FileRule
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? maxBytes = null,Object? types = null,}) {
  return _then(_FileRule(
maxBytes: null == maxBytes ? _self.maxBytes : maxBytes // ignore: cast_nullable_to_non_nullable
as int,types: null == types ? _self._types : types // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$MetaAppCaps {

 bool get setPrices; bool get bulk;
/// Create a copy of MetaAppCaps
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MetaAppCapsCopyWith<MetaAppCaps> get copyWith => _$MetaAppCapsCopyWithImpl<MetaAppCaps>(this as MetaAppCaps, _$identity);

  /// Serializes this MetaAppCaps to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MetaAppCaps;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MetaAppCaps&&(identical(other.setPrices, _this.setPrices) || other.setPrices == _this.setPrices)&&(identical(other.bulk, _this.bulk) || other.bulk == _this.bulk));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MetaAppCaps;
  return Object.hash(runtimeType,_this.setPrices,_this.bulk);
}

@override
String toString() {
  final _this = this as MetaAppCaps;
  return 'MetaAppCaps(setPrices: ${_this.setPrices}, bulk: ${_this.bulk})';
}


}

/// @nodoc
abstract mixin class $MetaAppCapsCopyWith<$Res>  {
  factory $MetaAppCapsCopyWith(MetaAppCaps value, $Res Function(MetaAppCaps) _then) = _$MetaAppCapsCopyWithImpl;
@useResult
$Res call({
 bool setPrices, bool bulk
});




}
/// @nodoc
class _$MetaAppCapsCopyWithImpl<$Res>
    implements $MetaAppCapsCopyWith<$Res> {
  _$MetaAppCapsCopyWithImpl(this._self, this._then);

  final MetaAppCaps _self;
  final $Res Function(MetaAppCaps) _then;

/// Create a copy of MetaAppCaps
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? setPrices = null,Object? bulk = null,}) {
  return _then(MetaAppCaps(
setPrices: null == setPrices ? _self.setPrices : setPrices // ignore: cast_nullable_to_non_nullable
as bool,bulk: null == bulk ? _self.bulk : bulk // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [MetaAppCaps].
extension MetaAppCapsPatterns on MetaAppCaps {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MetaAppCaps value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MetaAppCaps() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MetaAppCaps value)  $default,){
final _that = this;
switch (_that) {
case _MetaAppCaps():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MetaAppCaps value)?  $default,){
final _that = this;
switch (_that) {
case _MetaAppCaps() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool setPrices,  bool bulk)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MetaAppCaps() when $default != null:
return $default(_that.setPrices,_that.bulk);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool setPrices,  bool bulk)  $default,) {final _that = this;
switch (_that) {
case _MetaAppCaps():
return $default(_that.setPrices,_that.bulk);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool setPrices,  bool bulk)?  $default,) {final _that = this;
switch (_that) {
case _MetaAppCaps() when $default != null:
return $default(_that.setPrices,_that.bulk);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MetaAppCaps implements MetaAppCaps {
  const _MetaAppCaps({this.setPrices = false, this.bulk = false});
  factory _MetaAppCaps.fromJson(Map<String, dynamic> json) => _$MetaAppCapsFromJson(json);

@override@JsonKey() final  bool setPrices;
@override@JsonKey() final  bool bulk;

/// Create a copy of MetaAppCaps
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MetaAppCapsCopyWith<_MetaAppCaps> get copyWith => __$MetaAppCapsCopyWithImpl<_MetaAppCaps>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MetaAppCapsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MetaAppCaps&&(identical(other.setPrices, setPrices) || other.setPrices == setPrices)&&(identical(other.bulk, bulk) || other.bulk == bulk));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,setPrices,bulk);
}

@override
String toString() {
    return 'MetaAppCaps(setPrices: $setPrices, bulk: $bulk)';
}


}

/// @nodoc
abstract mixin class _$MetaAppCapsCopyWith<$Res> implements $MetaAppCapsCopyWith<$Res> {
  factory _$MetaAppCapsCopyWith(_MetaAppCaps value, $Res Function(_MetaAppCaps) _then) = __$MetaAppCapsCopyWithImpl;
@override @useResult
$Res call({
 bool setPrices, bool bulk
});




}
/// @nodoc
class __$MetaAppCapsCopyWithImpl<$Res>
    implements _$MetaAppCapsCopyWith<$Res> {
  __$MetaAppCapsCopyWithImpl(this._self, this._then);

  final _MetaAppCaps _self;
  final $Res Function(_MetaAppCaps) _then;

/// Create a copy of MetaAppCaps
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? setPrices = null,Object? bulk = null,}) {
  return _then(_MetaAppCaps(
setPrices: null == setPrices ? _self.setPrices : setPrices // ignore: cast_nullable_to_non_nullable
as bool,bulk: null == bulk ? _self.bulk : bulk // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$MetaReturns {

 bool get canDecide; int get awaiting;
/// Create a copy of MetaReturns
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MetaReturnsCopyWith<MetaReturns> get copyWith => _$MetaReturnsCopyWithImpl<MetaReturns>(this as MetaReturns, _$identity);

  /// Serializes this MetaReturns to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MetaReturns;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MetaReturns&&(identical(other.canDecide, _this.canDecide) || other.canDecide == _this.canDecide)&&(identical(other.awaiting, _this.awaiting) || other.awaiting == _this.awaiting));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MetaReturns;
  return Object.hash(runtimeType,_this.canDecide,_this.awaiting);
}

@override
String toString() {
  final _this = this as MetaReturns;
  return 'MetaReturns(canDecide: ${_this.canDecide}, awaiting: ${_this.awaiting})';
}


}

/// @nodoc
abstract mixin class $MetaReturnsCopyWith<$Res>  {
  factory $MetaReturnsCopyWith(MetaReturns value, $Res Function(MetaReturns) _then) = _$MetaReturnsCopyWithImpl;
@useResult
$Res call({
 bool canDecide, int awaiting
});




}
/// @nodoc
class _$MetaReturnsCopyWithImpl<$Res>
    implements $MetaReturnsCopyWith<$Res> {
  _$MetaReturnsCopyWithImpl(this._self, this._then);

  final MetaReturns _self;
  final $Res Function(MetaReturns) _then;

/// Create a copy of MetaReturns
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? canDecide = null,Object? awaiting = null,}) {
  return _then(MetaReturns(
canDecide: null == canDecide ? _self.canDecide : canDecide // ignore: cast_nullable_to_non_nullable
as bool,awaiting: null == awaiting ? _self.awaiting : awaiting // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [MetaReturns].
extension MetaReturnsPatterns on MetaReturns {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MetaReturns value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MetaReturns() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MetaReturns value)  $default,){
final _that = this;
switch (_that) {
case _MetaReturns():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MetaReturns value)?  $default,){
final _that = this;
switch (_that) {
case _MetaReturns() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool canDecide,  int awaiting)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MetaReturns() when $default != null:
return $default(_that.canDecide,_that.awaiting);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool canDecide,  int awaiting)  $default,) {final _that = this;
switch (_that) {
case _MetaReturns():
return $default(_that.canDecide,_that.awaiting);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool canDecide,  int awaiting)?  $default,) {final _that = this;
switch (_that) {
case _MetaReturns() when $default != null:
return $default(_that.canDecide,_that.awaiting);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MetaReturns implements MetaReturns {
  const _MetaReturns({this.canDecide = false, this.awaiting = 0});
  factory _MetaReturns.fromJson(Map<String, dynamic> json) => _$MetaReturnsFromJson(json);

@override@JsonKey() final  bool canDecide;
@override@JsonKey() final  int awaiting;

/// Create a copy of MetaReturns
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MetaReturnsCopyWith<_MetaReturns> get copyWith => __$MetaReturnsCopyWithImpl<_MetaReturns>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MetaReturnsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MetaReturns&&(identical(other.canDecide, canDecide) || other.canDecide == canDecide)&&(identical(other.awaiting, awaiting) || other.awaiting == awaiting));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,canDecide,awaiting);
}

@override
String toString() {
    return 'MetaReturns(canDecide: $canDecide, awaiting: $awaiting)';
}


}

/// @nodoc
abstract mixin class _$MetaReturnsCopyWith<$Res> implements $MetaReturnsCopyWith<$Res> {
  factory _$MetaReturnsCopyWith(_MetaReturns value, $Res Function(_MetaReturns) _then) = __$MetaReturnsCopyWithImpl;
@override @useResult
$Res call({
 bool canDecide, int awaiting
});




}
/// @nodoc
class __$MetaReturnsCopyWithImpl<$Res>
    implements _$MetaReturnsCopyWith<$Res> {
  __$MetaReturnsCopyWithImpl(this._self, this._then);

  final _MetaReturns _self;
  final $Res Function(_MetaReturns) _then;

/// Create a copy of MetaReturns
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? canDecide = null,Object? awaiting = null,}) {
  return _then(_MetaReturns(
canDecide: null == canDecide ? _self.canDecide : canDecide // ignore: cast_nullable_to_non_nullable
as bool,awaiting: null == awaiting ? _self.awaiting : awaiting // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$MetaCounts {

 MetaCount get pending;
/// Create a copy of MetaCounts
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MetaCountsCopyWith<MetaCounts> get copyWith => _$MetaCountsCopyWithImpl<MetaCounts>(this as MetaCounts, _$identity);

  /// Serializes this MetaCounts to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MetaCounts;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MetaCounts&&(identical(other.pending, _this.pending) || other.pending == _this.pending));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MetaCounts;
  return Object.hash(runtimeType,_this.pending);
}

@override
String toString() {
  final _this = this as MetaCounts;
  return 'MetaCounts(pending: ${_this.pending})';
}


}

/// @nodoc
abstract mixin class $MetaCountsCopyWith<$Res>  {
  factory $MetaCountsCopyWith(MetaCounts value, $Res Function(MetaCounts) _then) = _$MetaCountsCopyWithImpl;
@useResult
$Res call({
 MetaCount pending
});


$MetaCountCopyWith<$Res> get pending;

}
/// @nodoc
class _$MetaCountsCopyWithImpl<$Res>
    implements $MetaCountsCopyWith<$Res> {
  _$MetaCountsCopyWithImpl(this._self, this._then);

  final MetaCounts _self;
  final $Res Function(MetaCounts) _then;

/// Create a copy of MetaCounts
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? pending = null,}) {
  return _then(MetaCounts(
pending: null == pending ? _self.pending : pending // ignore: cast_nullable_to_non_nullable
as MetaCount,
  ));
}
/// Create a copy of MetaCounts
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaCountCopyWith<$Res> get pending {
  
  return $MetaCountCopyWith<$Res>(_self.pending, (value) {
    return _then(_self.copyWith(pending: value));
  });
}
}


/// Adds pattern-matching-related methods to [MetaCounts].
extension MetaCountsPatterns on MetaCounts {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MetaCounts value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MetaCounts() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MetaCounts value)  $default,){
final _that = this;
switch (_that) {
case _MetaCounts():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MetaCounts value)?  $default,){
final _that = this;
switch (_that) {
case _MetaCounts() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( MetaCount pending)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MetaCounts() when $default != null:
return $default(_that.pending);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( MetaCount pending)  $default,) {final _that = this;
switch (_that) {
case _MetaCounts():
return $default(_that.pending);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( MetaCount pending)?  $default,) {final _that = this;
switch (_that) {
case _MetaCounts() when $default != null:
return $default(_that.pending);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MetaCounts implements MetaCounts {
  const _MetaCounts({this.pending = const MetaCount()});
  factory _MetaCounts.fromJson(Map<String, dynamic> json) => _$MetaCountsFromJson(json);

@override@JsonKey() final  MetaCount pending;

/// Create a copy of MetaCounts
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MetaCountsCopyWith<_MetaCounts> get copyWith => __$MetaCountsCopyWithImpl<_MetaCounts>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MetaCountsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MetaCounts&&(identical(other.pending, pending) || other.pending == pending));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,pending);
}

@override
String toString() {
    return 'MetaCounts(pending: $pending)';
}


}

/// @nodoc
abstract mixin class _$MetaCountsCopyWith<$Res> implements $MetaCountsCopyWith<$Res> {
  factory _$MetaCountsCopyWith(_MetaCounts value, $Res Function(_MetaCounts) _then) = __$MetaCountsCopyWithImpl;
@override @useResult
$Res call({
 MetaCount pending
});


@override $MetaCountCopyWith<$Res> get pending;

}
/// @nodoc
class __$MetaCountsCopyWithImpl<$Res>
    implements _$MetaCountsCopyWith<$Res> {
  __$MetaCountsCopyWithImpl(this._self, this._then);

  final _MetaCounts _self;
  final $Res Function(_MetaCounts) _then;

/// Create a copy of MetaCounts
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? pending = null,}) {
  return _then(_MetaCounts(
pending: null == pending ? _self.pending : pending // ignore: cast_nullable_to_non_nullable
as MetaCount,
  ));
}

/// Create a copy of MetaCounts
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$MetaCountCopyWith<$Res> get pending {
  
  return $MetaCountCopyWith<$Res>(_self.pending, (value) {
    return _then(_self.copyWith(pending: value));
  });
}
}


/// @nodoc
mixin _$MetaCount {

 int get count;
/// Create a copy of MetaCount
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MetaCountCopyWith<MetaCount> get copyWith => _$MetaCountCopyWithImpl<MetaCount>(this as MetaCount, _$identity);

  /// Serializes this MetaCount to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MetaCount;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MetaCount&&(identical(other.count, _this.count) || other.count == _this.count));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MetaCount;
  return Object.hash(runtimeType,_this.count);
}

@override
String toString() {
  final _this = this as MetaCount;
  return 'MetaCount(count: ${_this.count})';
}


}

/// @nodoc
abstract mixin class $MetaCountCopyWith<$Res>  {
  factory $MetaCountCopyWith(MetaCount value, $Res Function(MetaCount) _then) = _$MetaCountCopyWithImpl;
@useResult
$Res call({
 int count
});




}
/// @nodoc
class _$MetaCountCopyWithImpl<$Res>
    implements $MetaCountCopyWith<$Res> {
  _$MetaCountCopyWithImpl(this._self, this._then);

  final MetaCount _self;
  final $Res Function(MetaCount) _then;

/// Create a copy of MetaCount
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? count = null,}) {
  return _then(MetaCount(
count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [MetaCount].
extension MetaCountPatterns on MetaCount {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MetaCount value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MetaCount() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MetaCount value)  $default,){
final _that = this;
switch (_that) {
case _MetaCount():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MetaCount value)?  $default,){
final _that = this;
switch (_that) {
case _MetaCount() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int count)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MetaCount() when $default != null:
return $default(_that.count);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int count)  $default,) {final _that = this;
switch (_that) {
case _MetaCount():
return $default(_that.count);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int count)?  $default,) {final _that = this;
switch (_that) {
case _MetaCount() when $default != null:
return $default(_that.count);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MetaCount implements MetaCount {
  const _MetaCount({this.count = 0});
  factory _MetaCount.fromJson(Map<String, dynamic> json) => _$MetaCountFromJson(json);

@override@JsonKey() final  int count;

/// Create a copy of MetaCount
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MetaCountCopyWith<_MetaCount> get copyWith => __$MetaCountCopyWithImpl<_MetaCount>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MetaCountToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MetaCount&&(identical(other.count, count) || other.count == count));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,count);
}

@override
String toString() {
    return 'MetaCount(count: $count)';
}


}

/// @nodoc
abstract mixin class _$MetaCountCopyWith<$Res> implements $MetaCountCopyWith<$Res> {
  factory _$MetaCountCopyWith(_MetaCount value, $Res Function(_MetaCount) _then) = __$MetaCountCopyWithImpl;
@override @useResult
$Res call({
 int count
});




}
/// @nodoc
class __$MetaCountCopyWithImpl<$Res>
    implements _$MetaCountCopyWith<$Res> {
  __$MetaCountCopyWithImpl(this._self, this._then);

  final _MetaCount _self;
  final $Res Function(_MetaCount) _then;

/// Create a copy of MetaCount
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? count = null,}) {
  return _then(_MetaCount(
count: null == count ? _self.count : count // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$MetaMe {

 String get username; String get kind; String get level; List<String> get zones; bool get hsuper; String get sapCode; List<String> get ros; List<String> get ast;
/// Create a copy of MetaMe
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$MetaMeCopyWith<MetaMe> get copyWith => _$MetaMeCopyWithImpl<MetaMe>(this as MetaMe, _$identity);

  /// Serializes this MetaMe to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as MetaMe;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is MetaMe&&(identical(other.username, _this.username) || other.username == _this.username)&&(identical(other.kind, _this.kind) || other.kind == _this.kind)&&(identical(other.level, _this.level) || other.level == _this.level)&&const DeepCollectionEquality().equals(other.zones, _this.zones)&&(identical(other.hsuper, _this.hsuper) || other.hsuper == _this.hsuper)&&(identical(other.sapCode, _this.sapCode) || other.sapCode == _this.sapCode)&&const DeepCollectionEquality().equals(other.ros, _this.ros)&&const DeepCollectionEquality().equals(other.ast, _this.ast));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as MetaMe;
  return Object.hash(runtimeType,_this.username,_this.kind,_this.level,const DeepCollectionEquality().hash(_this.zones),_this.hsuper,_this.sapCode,const DeepCollectionEquality().hash(_this.ros),const DeepCollectionEquality().hash(_this.ast));
}

@override
String toString() {
  final _this = this as MetaMe;
  return 'MetaMe(username: ${_this.username}, kind: ${_this.kind}, level: ${_this.level}, zones: ${_this.zones}, hsuper: ${_this.hsuper}, sapCode: ${_this.sapCode}, ros: ${_this.ros}, ast: ${_this.ast})';
}


}

/// @nodoc
abstract mixin class $MetaMeCopyWith<$Res>  {
  factory $MetaMeCopyWith(MetaMe value, $Res Function(MetaMe) _then) = _$MetaMeCopyWithImpl;
@useResult
$Res call({
 String username, String kind, String level, List<String> zones, bool hsuper, String sapCode, List<String> ros, List<String> ast
});




}
/// @nodoc
class _$MetaMeCopyWithImpl<$Res>
    implements $MetaMeCopyWith<$Res> {
  _$MetaMeCopyWithImpl(this._self, this._then);

  final MetaMe _self;
  final $Res Function(MetaMe) _then;

/// Create a copy of MetaMe
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? username = null,Object? kind = null,Object? level = null,Object? zones = null,Object? hsuper = null,Object? sapCode = null,Object? ros = null,Object? ast = null,}) {
  return _then(MetaMe(
username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as String,zones: null == zones ? _self.zones : zones // ignore: cast_nullable_to_non_nullable
as List<String>,hsuper: null == hsuper ? _self.hsuper : hsuper // ignore: cast_nullable_to_non_nullable
as bool,sapCode: null == sapCode ? _self.sapCode : sapCode // ignore: cast_nullable_to_non_nullable
as String,ros: null == ros ? _self.ros : ros // ignore: cast_nullable_to_non_nullable
as List<String>,ast: null == ast ? _self.ast : ast // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}

}


/// Adds pattern-matching-related methods to [MetaMe].
extension MetaMePatterns on MetaMe {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _MetaMe value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _MetaMe() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _MetaMe value)  $default,){
final _that = this;
switch (_that) {
case _MetaMe():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _MetaMe value)?  $default,){
final _that = this;
switch (_that) {
case _MetaMe() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String username,  String kind,  String level,  List<String> zones,  bool hsuper,  String sapCode,  List<String> ros,  List<String> ast)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _MetaMe() when $default != null:
return $default(_that.username,_that.kind,_that.level,_that.zones,_that.hsuper,_that.sapCode,_that.ros,_that.ast);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String username,  String kind,  String level,  List<String> zones,  bool hsuper,  String sapCode,  List<String> ros,  List<String> ast)  $default,) {final _that = this;
switch (_that) {
case _MetaMe():
return $default(_that.username,_that.kind,_that.level,_that.zones,_that.hsuper,_that.sapCode,_that.ros,_that.ast);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String username,  String kind,  String level,  List<String> zones,  bool hsuper,  String sapCode,  List<String> ros,  List<String> ast)?  $default,) {final _that = this;
switch (_that) {
case _MetaMe() when $default != null:
return $default(_that.username,_that.kind,_that.level,_that.zones,_that.hsuper,_that.sapCode,_that.ros,_that.ast);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _MetaMe implements MetaMe {
  const _MetaMe({required this.username, required this.kind, this.level = 'zone',  List<String> zones = const <String>[], this.hsuper = false, this.sapCode = '',  List<String> ros = const <String>[],  List<String> ast = const <String>[]}): _zones = zones,_ros = ros,_ast = ast;
  factory _MetaMe.fromJson(Map<String, dynamic> json) => _$MetaMeFromJson(json);

@override final  String username;
@override final  String kind;
@override@JsonKey() final  String level;
 final  List<String> _zones;
@override@JsonKey() List<String> get zones {
  if (_zones is EqualUnmodifiableListView) return _zones;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_zones);
}

@override@JsonKey() final  bool hsuper;
@override@JsonKey() final  String sapCode;
 final  List<String> _ros;
@override@JsonKey() List<String> get ros {
  if (_ros is EqualUnmodifiableListView) return _ros;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ros);
}

 final  List<String> _ast;
@override@JsonKey() List<String> get ast {
  if (_ast is EqualUnmodifiableListView) return _ast;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_ast);
}


/// Create a copy of MetaMe
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$MetaMeCopyWith<_MetaMe> get copyWith => __$MetaMeCopyWithImpl<_MetaMe>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$MetaMeToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _MetaMe&&(identical(other.username, username) || other.username == username)&&(identical(other.kind, kind) || other.kind == kind)&&(identical(other.level, level) || other.level == level)&&const DeepCollectionEquality().equals(other.zones, _zones)&&(identical(other.hsuper, hsuper) || other.hsuper == hsuper)&&(identical(other.sapCode, sapCode) || other.sapCode == sapCode)&&const DeepCollectionEquality().equals(other.ros, _ros)&&const DeepCollectionEquality().equals(other.ast, _ast));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,username,kind,level,const DeepCollectionEquality().hash(_zones),hsuper,sapCode,const DeepCollectionEquality().hash(_ros),const DeepCollectionEquality().hash(_ast));
}

@override
String toString() {
    return 'MetaMe(username: $username, kind: $kind, level: $level, zones: $zones, hsuper: $hsuper, sapCode: $sapCode, ros: $ros, ast: $ast)';
}


}

/// @nodoc
abstract mixin class _$MetaMeCopyWith<$Res> implements $MetaMeCopyWith<$Res> {
  factory _$MetaMeCopyWith(_MetaMe value, $Res Function(_MetaMe) _then) = __$MetaMeCopyWithImpl;
@override @useResult
$Res call({
 String username, String kind, String level, List<String> zones, bool hsuper, String sapCode, List<String> ros, List<String> ast
});




}
/// @nodoc
class __$MetaMeCopyWithImpl<$Res>
    implements _$MetaMeCopyWith<$Res> {
  __$MetaMeCopyWithImpl(this._self, this._then);

  final _MetaMe _self;
  final $Res Function(_MetaMe) _then;

/// Create a copy of MetaMe
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? username = null,Object? kind = null,Object? level = null,Object? zones = null,Object? hsuper = null,Object? sapCode = null,Object? ros = null,Object? ast = null,}) {
  return _then(_MetaMe(
username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,kind: null == kind ? _self.kind : kind // ignore: cast_nullable_to_non_nullable
as String,level: null == level ? _self.level : level // ignore: cast_nullable_to_non_nullable
as String,zones: null == zones ? _self._zones : zones // ignore: cast_nullable_to_non_nullable
as List<String>,hsuper: null == hsuper ? _self.hsuper : hsuper // ignore: cast_nullable_to_non_nullable
as bool,sapCode: null == sapCode ? _self.sapCode : sapCode // ignore: cast_nullable_to_non_nullable
as String,ros: null == ros ? _self._ros : ros // ignore: cast_nullable_to_non_nullable
as List<String>,ast: null == ast ? _self._ast : ast // ignore: cast_nullable_to_non_nullable
as List<String>,
  ));
}


}


/// @nodoc
mixin _$ProductInfo {

 String get name; String get brand; String get brandName; int get perCarton; int get litres;
/// Create a copy of ProductInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$ProductInfoCopyWith<ProductInfo> get copyWith => _$ProductInfoCopyWithImpl<ProductInfo>(this as ProductInfo, _$identity);

  /// Serializes this ProductInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as ProductInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is ProductInfo&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.brand, _this.brand) || other.brand == _this.brand)&&(identical(other.brandName, _this.brandName) || other.brandName == _this.brandName)&&(identical(other.perCarton, _this.perCarton) || other.perCarton == _this.perCarton)&&(identical(other.litres, _this.litres) || other.litres == _this.litres));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as ProductInfo;
  return Object.hash(runtimeType,_this.name,_this.brand,_this.brandName,_this.perCarton,_this.litres);
}

@override
String toString() {
  final _this = this as ProductInfo;
  return 'ProductInfo(name: ${_this.name}, brand: ${_this.brand}, brandName: ${_this.brandName}, perCarton: ${_this.perCarton}, litres: ${_this.litres})';
}


}

/// @nodoc
abstract mixin class $ProductInfoCopyWith<$Res>  {
  factory $ProductInfoCopyWith(ProductInfo value, $Res Function(ProductInfo) _then) = _$ProductInfoCopyWithImpl;
@useResult
$Res call({
 String name, String brand, String brandName, int perCarton, int litres
});




}
/// @nodoc
class _$ProductInfoCopyWithImpl<$Res>
    implements $ProductInfoCopyWith<$Res> {
  _$ProductInfoCopyWithImpl(this._self, this._then);

  final ProductInfo _self;
  final $Res Function(ProductInfo) _then;

/// Create a copy of ProductInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? brand = null,Object? brandName = null,Object? perCarton = null,Object? litres = null,}) {
  return _then(ProductInfo(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,brand: null == brand ? _self.brand : brand // ignore: cast_nullable_to_non_nullable
as String,brandName: null == brandName ? _self.brandName : brandName // ignore: cast_nullable_to_non_nullable
as String,perCarton: null == perCarton ? _self.perCarton : perCarton // ignore: cast_nullable_to_non_nullable
as int,litres: null == litres ? _self.litres : litres // ignore: cast_nullable_to_non_nullable
as int,
  ));
}

}


/// Adds pattern-matching-related methods to [ProductInfo].
extension ProductInfoPatterns on ProductInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _ProductInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _ProductInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _ProductInfo value)  $default,){
final _that = this;
switch (_that) {
case _ProductInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _ProductInfo value)?  $default,){
final _that = this;
switch (_that) {
case _ProductInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  String brand,  String brandName,  int perCarton,  int litres)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _ProductInfo() when $default != null:
return $default(_that.name,_that.brand,_that.brandName,_that.perCarton,_that.litres);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  String brand,  String brandName,  int perCarton,  int litres)  $default,) {final _that = this;
switch (_that) {
case _ProductInfo():
return $default(_that.name,_that.brand,_that.brandName,_that.perCarton,_that.litres);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  String brand,  String brandName,  int perCarton,  int litres)?  $default,) {final _that = this;
switch (_that) {
case _ProductInfo() when $default != null:
return $default(_that.name,_that.brand,_that.brandName,_that.perCarton,_that.litres);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _ProductInfo implements ProductInfo {
  const _ProductInfo({required this.name, this.brand = '', this.brandName = '', this.perCarton = 1, this.litres = 20});
  factory _ProductInfo.fromJson(Map<String, dynamic> json) => _$ProductInfoFromJson(json);

@override final  String name;
@override@JsonKey() final  String brand;
@override@JsonKey() final  String brandName;
@override@JsonKey() final  int perCarton;
@override@JsonKey() final  int litres;

/// Create a copy of ProductInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$ProductInfoCopyWith<_ProductInfo> get copyWith => __$ProductInfoCopyWithImpl<_ProductInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$ProductInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _ProductInfo&&(identical(other.name, name) || other.name == name)&&(identical(other.brand, brand) || other.brand == brand)&&(identical(other.brandName, brandName) || other.brandName == brandName)&&(identical(other.perCarton, perCarton) || other.perCarton == perCarton)&&(identical(other.litres, litres) || other.litres == litres));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,name,brand,brandName,perCarton,litres);
}

@override
String toString() {
    return 'ProductInfo(name: $name, brand: $brand, brandName: $brandName, perCarton: $perCarton, litres: $litres)';
}


}

/// @nodoc
abstract mixin class _$ProductInfoCopyWith<$Res> implements $ProductInfoCopyWith<$Res> {
  factory _$ProductInfoCopyWith(_ProductInfo value, $Res Function(_ProductInfo) _then) = __$ProductInfoCopyWithImpl;
@override @useResult
$Res call({
 String name, String brand, String brandName, int perCarton, int litres
});




}
/// @nodoc
class __$ProductInfoCopyWithImpl<$Res>
    implements _$ProductInfoCopyWith<$Res> {
  __$ProductInfoCopyWithImpl(this._self, this._then);

  final _ProductInfo _self;
  final $Res Function(_ProductInfo) _then;

/// Create a copy of ProductInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? brand = null,Object? brandName = null,Object? perCarton = null,Object? litres = null,}) {
  return _then(_ProductInfo(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,brand: null == brand ? _self.brand : brand // ignore: cast_nullable_to_non_nullable
as String,brandName: null == brandName ? _self.brandName : brandName // ignore: cast_nullable_to_non_nullable
as String,perCarton: null == perCarton ? _self.perCarton : perCarton // ignore: cast_nullable_to_non_nullable
as int,litres: null == litres ? _self.litres : litres // ignore: cast_nullable_to_non_nullable
as int,
  ));
}


}


/// @nodoc
mixin _$PriceInfo {

 String get item; double? get rate; bool get gstSet;
/// Create a copy of PriceInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$PriceInfoCopyWith<PriceInfo> get copyWith => _$PriceInfoCopyWithImpl<PriceInfo>(this as PriceInfo, _$identity);

  /// Serializes this PriceInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as PriceInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is PriceInfo&&(identical(other.item, _this.item) || other.item == _this.item)&&(identical(other.rate, _this.rate) || other.rate == _this.rate)&&(identical(other.gstSet, _this.gstSet) || other.gstSet == _this.gstSet));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as PriceInfo;
  return Object.hash(runtimeType,_this.item,_this.rate,_this.gstSet);
}

@override
String toString() {
  final _this = this as PriceInfo;
  return 'PriceInfo(item: ${_this.item}, rate: ${_this.rate}, gstSet: ${_this.gstSet})';
}


}

/// @nodoc
abstract mixin class $PriceInfoCopyWith<$Res>  {
  factory $PriceInfoCopyWith(PriceInfo value, $Res Function(PriceInfo) _then) = _$PriceInfoCopyWithImpl;
@useResult
$Res call({
 String item, double? rate, bool gstSet
});




}
/// @nodoc
class _$PriceInfoCopyWithImpl<$Res>
    implements $PriceInfoCopyWith<$Res> {
  _$PriceInfoCopyWithImpl(this._self, this._then);

  final PriceInfo _self;
  final $Res Function(PriceInfo) _then;

/// Create a copy of PriceInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? item = null,Object? rate = freezed,Object? gstSet = null,}) {
  return _then(PriceInfo(
item: null == item ? _self.item : item // ignore: cast_nullable_to_non_nullable
as String,rate: freezed == rate ? _self.rate : rate // ignore: cast_nullable_to_non_nullable
as double?,gstSet: null == gstSet ? _self.gstSet : gstSet // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [PriceInfo].
extension PriceInfoPatterns on PriceInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _PriceInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _PriceInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _PriceInfo value)  $default,){
final _that = this;
switch (_that) {
case _PriceInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _PriceInfo value)?  $default,){
final _that = this;
switch (_that) {
case _PriceInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String item,  double? rate,  bool gstSet)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _PriceInfo() when $default != null:
return $default(_that.item,_that.rate,_that.gstSet);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String item,  double? rate,  bool gstSet)  $default,) {final _that = this;
switch (_that) {
case _PriceInfo():
return $default(_that.item,_that.rate,_that.gstSet);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String item,  double? rate,  bool gstSet)?  $default,) {final _that = this;
switch (_that) {
case _PriceInfo() when $default != null:
return $default(_that.item,_that.rate,_that.gstSet);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _PriceInfo implements PriceInfo {
  const _PriceInfo({required this.item, this.rate, this.gstSet = false});
  factory _PriceInfo.fromJson(Map<String, dynamic> json) => _$PriceInfoFromJson(json);

@override final  String item;
@override final  double? rate;
@override@JsonKey() final  bool gstSet;

/// Create a copy of PriceInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$PriceInfoCopyWith<_PriceInfo> get copyWith => __$PriceInfoCopyWithImpl<_PriceInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$PriceInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _PriceInfo&&(identical(other.item, item) || other.item == item)&&(identical(other.rate, rate) || other.rate == rate)&&(identical(other.gstSet, gstSet) || other.gstSet == gstSet));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,item,rate,gstSet);
}

@override
String toString() {
    return 'PriceInfo(item: $item, rate: $rate, gstSet: $gstSet)';
}


}

/// @nodoc
abstract mixin class _$PriceInfoCopyWith<$Res> implements $PriceInfoCopyWith<$Res> {
  factory _$PriceInfoCopyWith(_PriceInfo value, $Res Function(_PriceInfo) _then) = __$PriceInfoCopyWithImpl;
@override @useResult
$Res call({
 String item, double? rate, bool gstSet
});




}
/// @nodoc
class __$PriceInfoCopyWithImpl<$Res>
    implements _$PriceInfoCopyWith<$Res> {
  __$PriceInfoCopyWithImpl(this._self, this._then);

  final _PriceInfo _self;
  final $Res Function(_PriceInfo) _then;

/// Create a copy of PriceInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? item = null,Object? rate = freezed,Object? gstSet = null,}) {
  return _then(_PriceInfo(
item: null == item ? _self.item : item // ignore: cast_nullable_to_non_nullable
as String,rate: freezed == rate ? _self.rate : rate // ignore: cast_nullable_to_non_nullable
as double?,gstSet: null == gstSet ? _self.gstSet : gstSet // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$StockInfo {

 String get item; int? get ea;
/// Create a copy of StockInfo
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$StockInfoCopyWith<StockInfo> get copyWith => _$StockInfoCopyWithImpl<StockInfo>(this as StockInfo, _$identity);

  /// Serializes this StockInfo to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as StockInfo;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is StockInfo&&(identical(other.item, _this.item) || other.item == _this.item)&&(identical(other.ea, _this.ea) || other.ea == _this.ea));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as StockInfo;
  return Object.hash(runtimeType,_this.item,_this.ea);
}

@override
String toString() {
  final _this = this as StockInfo;
  return 'StockInfo(item: ${_this.item}, ea: ${_this.ea})';
}


}

/// @nodoc
abstract mixin class $StockInfoCopyWith<$Res>  {
  factory $StockInfoCopyWith(StockInfo value, $Res Function(StockInfo) _then) = _$StockInfoCopyWithImpl;
@useResult
$Res call({
 String item, int? ea
});




}
/// @nodoc
class _$StockInfoCopyWithImpl<$Res>
    implements $StockInfoCopyWith<$Res> {
  _$StockInfoCopyWithImpl(this._self, this._then);

  final StockInfo _self;
  final $Res Function(StockInfo) _then;

/// Create a copy of StockInfo
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? item = null,Object? ea = freezed,}) {
  return _then(StockInfo(
item: null == item ? _self.item : item // ignore: cast_nullable_to_non_nullable
as String,ea: freezed == ea ? _self.ea : ea // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}

}


/// Adds pattern-matching-related methods to [StockInfo].
extension StockInfoPatterns on StockInfo {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _StockInfo value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _StockInfo() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _StockInfo value)  $default,){
final _that = this;
switch (_that) {
case _StockInfo():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _StockInfo value)?  $default,){
final _that = this;
switch (_that) {
case _StockInfo() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String item,  int? ea)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _StockInfo() when $default != null:
return $default(_that.item,_that.ea);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String item,  int? ea)  $default,) {final _that = this;
switch (_that) {
case _StockInfo():
return $default(_that.item,_that.ea);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String item,  int? ea)?  $default,) {final _that = this;
switch (_that) {
case _StockInfo() when $default != null:
return $default(_that.item,_that.ea);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _StockInfo implements StockInfo {
  const _StockInfo({required this.item, this.ea});
  factory _StockInfo.fromJson(Map<String, dynamic> json) => _$StockInfoFromJson(json);

@override final  String item;
@override final  int? ea;

/// Create a copy of StockInfo
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$StockInfoCopyWith<_StockInfo> get copyWith => __$StockInfoCopyWithImpl<_StockInfo>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$StockInfoToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _StockInfo&&(identical(other.item, item) || other.item == item)&&(identical(other.ea, ea) || other.ea == ea));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,item,ea);
}

@override
String toString() {
    return 'StockInfo(item: $item, ea: $ea)';
}


}

/// @nodoc
abstract mixin class _$StockInfoCopyWith<$Res> implements $StockInfoCopyWith<$Res> {
  factory _$StockInfoCopyWith(_StockInfo value, $Res Function(_StockInfo) _then) = __$StockInfoCopyWithImpl;
@override @useResult
$Res call({
 String item, int? ea
});




}
/// @nodoc
class __$StockInfoCopyWithImpl<$Res>
    implements _$StockInfoCopyWith<$Res> {
  __$StockInfoCopyWithImpl(this._self, this._then);

  final _StockInfo _self;
  final $Res Function(_StockInfo) _then;

/// Create a copy of StockInfo
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? item = null,Object? ea = freezed,}) {
  return _then(_StockInfo(
item: null == item ? _self.item : item // ignore: cast_nullable_to_non_nullable
as String,ea: freezed == ea ? _self.ea : ea // ignore: cast_nullable_to_non_nullable
as int?,
  ));
}


}


/// @nodoc
mixin _$Quote {

 String get date; bool get dateEditable; String? get dateError; bool get sapFixed; QuoteOutlet? get outlet; String? get sapError; List<QuoteLine> get lines; QuoteTotals get totals; Map<String, String> get submitErrors; bool get canSubmit; String get approversText; bool get finalOnSubmit; bool get rateFoc;
/// Create a copy of Quote
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$QuoteCopyWith<Quote> get copyWith => _$QuoteCopyWithImpl<Quote>(this as Quote, _$identity);

  /// Serializes this Quote to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Quote;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Quote&&(identical(other.date, _this.date) || other.date == _this.date)&&(identical(other.dateEditable, _this.dateEditable) || other.dateEditable == _this.dateEditable)&&(identical(other.dateError, _this.dateError) || other.dateError == _this.dateError)&&(identical(other.sapFixed, _this.sapFixed) || other.sapFixed == _this.sapFixed)&&(identical(other.outlet, _this.outlet) || other.outlet == _this.outlet)&&(identical(other.sapError, _this.sapError) || other.sapError == _this.sapError)&&const DeepCollectionEquality().equals(other.lines, _this.lines)&&(identical(other.totals, _this.totals) || other.totals == _this.totals)&&const DeepCollectionEquality().equals(other.submitErrors, _this.submitErrors)&&(identical(other.canSubmit, _this.canSubmit) || other.canSubmit == _this.canSubmit)&&(identical(other.approversText, _this.approversText) || other.approversText == _this.approversText)&&(identical(other.finalOnSubmit, _this.finalOnSubmit) || other.finalOnSubmit == _this.finalOnSubmit)&&(identical(other.rateFoc, _this.rateFoc) || other.rateFoc == _this.rateFoc));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Quote;
  return Object.hash(runtimeType,_this.date,_this.dateEditable,_this.dateError,_this.sapFixed,_this.outlet,_this.sapError,const DeepCollectionEquality().hash(_this.lines),_this.totals,const DeepCollectionEquality().hash(_this.submitErrors),_this.canSubmit,_this.approversText,_this.finalOnSubmit,_this.rateFoc);
}

@override
String toString() {
  final _this = this as Quote;
  return 'Quote(date: ${_this.date}, dateEditable: ${_this.dateEditable}, dateError: ${_this.dateError}, sapFixed: ${_this.sapFixed}, outlet: ${_this.outlet}, sapError: ${_this.sapError}, lines: ${_this.lines}, totals: ${_this.totals}, submitErrors: ${_this.submitErrors}, canSubmit: ${_this.canSubmit}, approversText: ${_this.approversText}, finalOnSubmit: ${_this.finalOnSubmit}, rateFoc: ${_this.rateFoc})';
}


}

/// @nodoc
abstract mixin class $QuoteCopyWith<$Res>  {
  factory $QuoteCopyWith(Quote value, $Res Function(Quote) _then) = _$QuoteCopyWithImpl;
@useResult
$Res call({
 String date, bool dateEditable, String? dateError, bool sapFixed, QuoteOutlet? outlet, String? sapError, List<QuoteLine> lines, QuoteTotals totals, Map<String, String> submitErrors, bool canSubmit, String approversText, bool finalOnSubmit, bool rateFoc
});


$QuoteOutletCopyWith<$Res>? get outlet;$QuoteTotalsCopyWith<$Res> get totals;

}
/// @nodoc
class _$QuoteCopyWithImpl<$Res>
    implements $QuoteCopyWith<$Res> {
  _$QuoteCopyWithImpl(this._self, this._then);

  final Quote _self;
  final $Res Function(Quote) _then;

/// Create a copy of Quote
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? date = null,Object? dateEditable = null,Object? dateError = freezed,Object? sapFixed = null,Object? outlet = freezed,Object? sapError = freezed,Object? lines = null,Object? totals = null,Object? submitErrors = null,Object? canSubmit = null,Object? approversText = null,Object? finalOnSubmit = null,Object? rateFoc = null,}) {
  return _then(Quote(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,dateEditable: null == dateEditable ? _self.dateEditable : dateEditable // ignore: cast_nullable_to_non_nullable
as bool,dateError: freezed == dateError ? _self.dateError : dateError // ignore: cast_nullable_to_non_nullable
as String?,sapFixed: null == sapFixed ? _self.sapFixed : sapFixed // ignore: cast_nullable_to_non_nullable
as bool,outlet: freezed == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as QuoteOutlet?,sapError: freezed == sapError ? _self.sapError : sapError // ignore: cast_nullable_to_non_nullable
as String?,lines: null == lines ? _self.lines : lines // ignore: cast_nullable_to_non_nullable
as List<QuoteLine>,totals: null == totals ? _self.totals : totals // ignore: cast_nullable_to_non_nullable
as QuoteTotals,submitErrors: null == submitErrors ? _self.submitErrors : submitErrors // ignore: cast_nullable_to_non_nullable
as Map<String, String>,canSubmit: null == canSubmit ? _self.canSubmit : canSubmit // ignore: cast_nullable_to_non_nullable
as bool,approversText: null == approversText ? _self.approversText : approversText // ignore: cast_nullable_to_non_nullable
as String,finalOnSubmit: null == finalOnSubmit ? _self.finalOnSubmit : finalOnSubmit // ignore: cast_nullable_to_non_nullable
as bool,rateFoc: null == rateFoc ? _self.rateFoc : rateFoc // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}
/// Create a copy of Quote
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$QuoteOutletCopyWith<$Res>? get outlet {
    if (_self.outlet == null) {
    return null;
  }

  return $QuoteOutletCopyWith<$Res>(_self.outlet!, (value) {
    return _then(_self.copyWith(outlet: value));
  });
}/// Create a copy of Quote
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$QuoteTotalsCopyWith<$Res> get totals {
  
  return $QuoteTotalsCopyWith<$Res>(_self.totals, (value) {
    return _then(_self.copyWith(totals: value));
  });
}
}


/// Adds pattern-matching-related methods to [Quote].
extension QuotePatterns on Quote {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Quote value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Quote() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Quote value)  $default,){
final _that = this;
switch (_that) {
case _Quote():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Quote value)?  $default,){
final _that = this;
switch (_that) {
case _Quote() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String date,  bool dateEditable,  String? dateError,  bool sapFixed,  QuoteOutlet? outlet,  String? sapError,  List<QuoteLine> lines,  QuoteTotals totals,  Map<String, String> submitErrors,  bool canSubmit,  String approversText,  bool finalOnSubmit,  bool rateFoc)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Quote() when $default != null:
return $default(_that.date,_that.dateEditable,_that.dateError,_that.sapFixed,_that.outlet,_that.sapError,_that.lines,_that.totals,_that.submitErrors,_that.canSubmit,_that.approversText,_that.finalOnSubmit,_that.rateFoc);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String date,  bool dateEditable,  String? dateError,  bool sapFixed,  QuoteOutlet? outlet,  String? sapError,  List<QuoteLine> lines,  QuoteTotals totals,  Map<String, String> submitErrors,  bool canSubmit,  String approversText,  bool finalOnSubmit,  bool rateFoc)  $default,) {final _that = this;
switch (_that) {
case _Quote():
return $default(_that.date,_that.dateEditable,_that.dateError,_that.sapFixed,_that.outlet,_that.sapError,_that.lines,_that.totals,_that.submitErrors,_that.canSubmit,_that.approversText,_that.finalOnSubmit,_that.rateFoc);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String date,  bool dateEditable,  String? dateError,  bool sapFixed,  QuoteOutlet? outlet,  String? sapError,  List<QuoteLine> lines,  QuoteTotals totals,  Map<String, String> submitErrors,  bool canSubmit,  String approversText,  bool finalOnSubmit,  bool rateFoc)?  $default,) {final _that = this;
switch (_that) {
case _Quote() when $default != null:
return $default(_that.date,_that.dateEditable,_that.dateError,_that.sapFixed,_that.outlet,_that.sapError,_that.lines,_that.totals,_that.submitErrors,_that.canSubmit,_that.approversText,_that.finalOnSubmit,_that.rateFoc);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Quote implements Quote {
  const _Quote({required this.date, this.dateEditable = false, this.dateError, this.sapFixed = false, this.outlet, this.sapError,  List<QuoteLine> lines = const <QuoteLine>[], required this.totals,  Map<String, String> submitErrors = const <String, String>{}, this.canSubmit = false, this.approversText = '', this.finalOnSubmit = false, this.rateFoc = false}): _lines = lines,_submitErrors = submitErrors;
  factory _Quote.fromJson(Map<String, dynamic> json) => _$QuoteFromJson(json);

@override final  String date;
@override@JsonKey() final  bool dateEditable;
@override final  String? dateError;
@override@JsonKey() final  bool sapFixed;
@override final  QuoteOutlet? outlet;
@override final  String? sapError;
 final  List<QuoteLine> _lines;
@override@JsonKey() List<QuoteLine> get lines {
  if (_lines is EqualUnmodifiableListView) return _lines;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_lines);
}

@override final  QuoteTotals totals;
 final  Map<String, String> _submitErrors;
@override@JsonKey() Map<String, String> get submitErrors {
  if (_submitErrors is EqualUnmodifiableMapView) return _submitErrors;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_submitErrors);
}

@override@JsonKey() final  bool canSubmit;
@override@JsonKey() final  String approversText;
@override@JsonKey() final  bool finalOnSubmit;
@override@JsonKey() final  bool rateFoc;

/// Create a copy of Quote
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$QuoteCopyWith<_Quote> get copyWith => __$QuoteCopyWithImpl<_Quote>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$QuoteToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Quote&&(identical(other.date, date) || other.date == date)&&(identical(other.dateEditable, dateEditable) || other.dateEditable == dateEditable)&&(identical(other.dateError, dateError) || other.dateError == dateError)&&(identical(other.sapFixed, sapFixed) || other.sapFixed == sapFixed)&&(identical(other.outlet, outlet) || other.outlet == outlet)&&(identical(other.sapError, sapError) || other.sapError == sapError)&&const DeepCollectionEquality().equals(other.lines, _lines)&&(identical(other.totals, totals) || other.totals == totals)&&const DeepCollectionEquality().equals(other.submitErrors, _submitErrors)&&(identical(other.canSubmit, canSubmit) || other.canSubmit == canSubmit)&&(identical(other.approversText, approversText) || other.approversText == approversText)&&(identical(other.finalOnSubmit, finalOnSubmit) || other.finalOnSubmit == finalOnSubmit)&&(identical(other.rateFoc, rateFoc) || other.rateFoc == rateFoc));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,date,dateEditable,dateError,sapFixed,outlet,sapError,const DeepCollectionEquality().hash(_lines),totals,const DeepCollectionEquality().hash(_submitErrors),canSubmit,approversText,finalOnSubmit,rateFoc);
}

@override
String toString() {
    return 'Quote(date: $date, dateEditable: $dateEditable, dateError: $dateError, sapFixed: $sapFixed, outlet: $outlet, sapError: $sapError, lines: $lines, totals: $totals, submitErrors: $submitErrors, canSubmit: $canSubmit, approversText: $approversText, finalOnSubmit: $finalOnSubmit, rateFoc: $rateFoc)';
}


}

/// @nodoc
abstract mixin class _$QuoteCopyWith<$Res> implements $QuoteCopyWith<$Res> {
  factory _$QuoteCopyWith(_Quote value, $Res Function(_Quote) _then) = __$QuoteCopyWithImpl;
@override @useResult
$Res call({
 String date, bool dateEditable, String? dateError, bool sapFixed, QuoteOutlet? outlet, String? sapError, List<QuoteLine> lines, QuoteTotals totals, Map<String, String> submitErrors, bool canSubmit, String approversText, bool finalOnSubmit, bool rateFoc
});


@override $QuoteOutletCopyWith<$Res>? get outlet;@override $QuoteTotalsCopyWith<$Res> get totals;

}
/// @nodoc
class __$QuoteCopyWithImpl<$Res>
    implements _$QuoteCopyWith<$Res> {
  __$QuoteCopyWithImpl(this._self, this._then);

  final _Quote _self;
  final $Res Function(_Quote) _then;

/// Create a copy of Quote
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? date = null,Object? dateEditable = null,Object? dateError = freezed,Object? sapFixed = null,Object? outlet = freezed,Object? sapError = freezed,Object? lines = null,Object? totals = null,Object? submitErrors = null,Object? canSubmit = null,Object? approversText = null,Object? finalOnSubmit = null,Object? rateFoc = null,}) {
  return _then(_Quote(
date: null == date ? _self.date : date // ignore: cast_nullable_to_non_nullable
as String,dateEditable: null == dateEditable ? _self.dateEditable : dateEditable // ignore: cast_nullable_to_non_nullable
as bool,dateError: freezed == dateError ? _self.dateError : dateError // ignore: cast_nullable_to_non_nullable
as String?,sapFixed: null == sapFixed ? _self.sapFixed : sapFixed // ignore: cast_nullable_to_non_nullable
as bool,outlet: freezed == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as QuoteOutlet?,sapError: freezed == sapError ? _self.sapError : sapError // ignore: cast_nullable_to_non_nullable
as String?,lines: null == lines ? _self._lines : lines // ignore: cast_nullable_to_non_nullable
as List<QuoteLine>,totals: null == totals ? _self.totals : totals // ignore: cast_nullable_to_non_nullable
as QuoteTotals,submitErrors: null == submitErrors ? _self._submitErrors : submitErrors // ignore: cast_nullable_to_non_nullable
as Map<String, String>,canSubmit: null == canSubmit ? _self.canSubmit : canSubmit // ignore: cast_nullable_to_non_nullable
as bool,approversText: null == approversText ? _self.approversText : approversText // ignore: cast_nullable_to_non_nullable
as String,finalOnSubmit: null == finalOnSubmit ? _self.finalOnSubmit : finalOnSubmit // ignore: cast_nullable_to_non_nullable
as bool,rateFoc: null == rateFoc ? _self.rateFoc : rateFoc // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

/// Create a copy of Quote
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$QuoteOutletCopyWith<$Res>? get outlet {
    if (_self.outlet == null) {
    return null;
  }

  return $QuoteOutletCopyWith<$Res>(_self.outlet!, (value) {
    return _then(_self.copyWith(outlet: value));
  });
}/// Create a copy of Quote
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$QuoteTotalsCopyWith<$Res> get totals {
  
  return $QuoteTotalsCopyWith<$Res>(_self.totals, (value) {
    return _then(_self.copyWith(totals: value));
  });
}
}


/// @nodoc
mixin _$QuoteOutlet {

 String get sapCode; String get zone; String get state; String get ro; String get outlet; String get district; String get salesArea; String get address; String get phone; String get pincode; String get gstin;
/// Create a copy of QuoteOutlet
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$QuoteOutletCopyWith<QuoteOutlet> get copyWith => _$QuoteOutletCopyWithImpl<QuoteOutlet>(this as QuoteOutlet, _$identity);

  /// Serializes this QuoteOutlet to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as QuoteOutlet;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is QuoteOutlet&&(identical(other.sapCode, _this.sapCode) || other.sapCode == _this.sapCode)&&(identical(other.zone, _this.zone) || other.zone == _this.zone)&&(identical(other.state, _this.state) || other.state == _this.state)&&(identical(other.ro, _this.ro) || other.ro == _this.ro)&&(identical(other.outlet, _this.outlet) || other.outlet == _this.outlet)&&(identical(other.district, _this.district) || other.district == _this.district)&&(identical(other.salesArea, _this.salesArea) || other.salesArea == _this.salesArea)&&(identical(other.address, _this.address) || other.address == _this.address)&&(identical(other.phone, _this.phone) || other.phone == _this.phone)&&(identical(other.pincode, _this.pincode) || other.pincode == _this.pincode)&&(identical(other.gstin, _this.gstin) || other.gstin == _this.gstin));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as QuoteOutlet;
  return Object.hash(runtimeType,_this.sapCode,_this.zone,_this.state,_this.ro,_this.outlet,_this.district,_this.salesArea,_this.address,_this.phone,_this.pincode,_this.gstin);
}

@override
String toString() {
  final _this = this as QuoteOutlet;
  return 'QuoteOutlet(sapCode: ${_this.sapCode}, zone: ${_this.zone}, state: ${_this.state}, ro: ${_this.ro}, outlet: ${_this.outlet}, district: ${_this.district}, salesArea: ${_this.salesArea}, address: ${_this.address}, phone: ${_this.phone}, pincode: ${_this.pincode}, gstin: ${_this.gstin})';
}


}

/// @nodoc
abstract mixin class $QuoteOutletCopyWith<$Res>  {
  factory $QuoteOutletCopyWith(QuoteOutlet value, $Res Function(QuoteOutlet) _then) = _$QuoteOutletCopyWithImpl;
@useResult
$Res call({
 String sapCode, String zone, String state, String ro, String outlet, String district, String salesArea, String address, String phone, String pincode, String gstin
});




}
/// @nodoc
class _$QuoteOutletCopyWithImpl<$Res>
    implements $QuoteOutletCopyWith<$Res> {
  _$QuoteOutletCopyWithImpl(this._self, this._then);

  final QuoteOutlet _self;
  final $Res Function(QuoteOutlet) _then;

/// Create a copy of QuoteOutlet
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? sapCode = null,Object? zone = null,Object? state = null,Object? ro = null,Object? outlet = null,Object? district = null,Object? salesArea = null,Object? address = null,Object? phone = null,Object? pincode = null,Object? gstin = null,}) {
  return _then(QuoteOutlet(
sapCode: null == sapCode ? _self.sapCode : sapCode // ignore: cast_nullable_to_non_nullable
as String,zone: null == zone ? _self.zone : zone // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,ro: null == ro ? _self.ro : ro // ignore: cast_nullable_to_non_nullable
as String,outlet: null == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as String,district: null == district ? _self.district : district // ignore: cast_nullable_to_non_nullable
as String,salesArea: null == salesArea ? _self.salesArea : salesArea // ignore: cast_nullable_to_non_nullable
as String,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,phone: null == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String,pincode: null == pincode ? _self.pincode : pincode // ignore: cast_nullable_to_non_nullable
as String,gstin: null == gstin ? _self.gstin : gstin // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [QuoteOutlet].
extension QuoteOutletPatterns on QuoteOutlet {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _QuoteOutlet value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _QuoteOutlet() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _QuoteOutlet value)  $default,){
final _that = this;
switch (_that) {
case _QuoteOutlet():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _QuoteOutlet value)?  $default,){
final _that = this;
switch (_that) {
case _QuoteOutlet() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String sapCode,  String zone,  String state,  String ro,  String outlet,  String district,  String salesArea,  String address,  String phone,  String pincode,  String gstin)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _QuoteOutlet() when $default != null:
return $default(_that.sapCode,_that.zone,_that.state,_that.ro,_that.outlet,_that.district,_that.salesArea,_that.address,_that.phone,_that.pincode,_that.gstin);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String sapCode,  String zone,  String state,  String ro,  String outlet,  String district,  String salesArea,  String address,  String phone,  String pincode,  String gstin)  $default,) {final _that = this;
switch (_that) {
case _QuoteOutlet():
return $default(_that.sapCode,_that.zone,_that.state,_that.ro,_that.outlet,_that.district,_that.salesArea,_that.address,_that.phone,_that.pincode,_that.gstin);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String sapCode,  String zone,  String state,  String ro,  String outlet,  String district,  String salesArea,  String address,  String phone,  String pincode,  String gstin)?  $default,) {final _that = this;
switch (_that) {
case _QuoteOutlet() when $default != null:
return $default(_that.sapCode,_that.zone,_that.state,_that.ro,_that.outlet,_that.district,_that.salesArea,_that.address,_that.phone,_that.pincode,_that.gstin);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _QuoteOutlet implements QuoteOutlet {
  const _QuoteOutlet({required this.sapCode, this.zone = '', this.state = '', this.ro = '', this.outlet = '', this.district = '', this.salesArea = '', this.address = '', this.phone = '', this.pincode = '', this.gstin = ''});
  factory _QuoteOutlet.fromJson(Map<String, dynamic> json) => _$QuoteOutletFromJson(json);

@override final  String sapCode;
@override@JsonKey() final  String zone;
@override@JsonKey() final  String state;
@override@JsonKey() final  String ro;
@override@JsonKey() final  String outlet;
@override@JsonKey() final  String district;
@override@JsonKey() final  String salesArea;
@override@JsonKey() final  String address;
@override@JsonKey() final  String phone;
@override@JsonKey() final  String pincode;
@override@JsonKey() final  String gstin;

/// Create a copy of QuoteOutlet
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$QuoteOutletCopyWith<_QuoteOutlet> get copyWith => __$QuoteOutletCopyWithImpl<_QuoteOutlet>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$QuoteOutletToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _QuoteOutlet&&(identical(other.sapCode, sapCode) || other.sapCode == sapCode)&&(identical(other.zone, zone) || other.zone == zone)&&(identical(other.state, state) || other.state == state)&&(identical(other.ro, ro) || other.ro == ro)&&(identical(other.outlet, outlet) || other.outlet == outlet)&&(identical(other.district, district) || other.district == district)&&(identical(other.salesArea, salesArea) || other.salesArea == salesArea)&&(identical(other.address, address) || other.address == address)&&(identical(other.phone, phone) || other.phone == phone)&&(identical(other.pincode, pincode) || other.pincode == pincode)&&(identical(other.gstin, gstin) || other.gstin == gstin));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,sapCode,zone,state,ro,outlet,district,salesArea,address,phone,pincode,gstin);
}

@override
String toString() {
    return 'QuoteOutlet(sapCode: $sapCode, zone: $zone, state: $state, ro: $ro, outlet: $outlet, district: $district, salesArea: $salesArea, address: $address, phone: $phone, pincode: $pincode, gstin: $gstin)';
}


}

/// @nodoc
abstract mixin class _$QuoteOutletCopyWith<$Res> implements $QuoteOutletCopyWith<$Res> {
  factory _$QuoteOutletCopyWith(_QuoteOutlet value, $Res Function(_QuoteOutlet) _then) = __$QuoteOutletCopyWithImpl;
@override @useResult
$Res call({
 String sapCode, String zone, String state, String ro, String outlet, String district, String salesArea, String address, String phone, String pincode, String gstin
});




}
/// @nodoc
class __$QuoteOutletCopyWithImpl<$Res>
    implements _$QuoteOutletCopyWith<$Res> {
  __$QuoteOutletCopyWithImpl(this._self, this._then);

  final _QuoteOutlet _self;
  final $Res Function(_QuoteOutlet) _then;

/// Create a copy of QuoteOutlet
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? sapCode = null,Object? zone = null,Object? state = null,Object? ro = null,Object? outlet = null,Object? district = null,Object? salesArea = null,Object? address = null,Object? phone = null,Object? pincode = null,Object? gstin = null,}) {
  return _then(_QuoteOutlet(
sapCode: null == sapCode ? _self.sapCode : sapCode // ignore: cast_nullable_to_non_nullable
as String,zone: null == zone ? _self.zone : zone // ignore: cast_nullable_to_non_nullable
as String,state: null == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String,ro: null == ro ? _self.ro : ro // ignore: cast_nullable_to_non_nullable
as String,outlet: null == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as String,district: null == district ? _self.district : district // ignore: cast_nullable_to_non_nullable
as String,salesArea: null == salesArea ? _self.salesArea : salesArea // ignore: cast_nullable_to_non_nullable
as String,address: null == address ? _self.address : address // ignore: cast_nullable_to_non_nullable
as String,phone: null == phone ? _self.phone : phone // ignore: cast_nullable_to_non_nullable
as String,pincode: null == pincode ? _self.pincode : pincode // ignore: cast_nullable_to_non_nullable
as String,gstin: null == gstin ? _self.gstin : gstin // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$QuoteLine {

 String get item; String get unit; int get perCarton; int get litresPerEa; int? get qty; int get paid; int get foc; int get ea; int get vol; double? get dlp; double? get amount; int get min; int? get available; String? get error; String? get minError;/// Rate / FOC typed on the line (users who may: meta.rate_foc). All worked out by the server.
 bool get focEditable; bool get manualFoc;@JsonKey(name: 'final') String? get finalRate; String? get gst; Map<String, dynamic> get save;
/// Create a copy of QuoteLine
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$QuoteLineCopyWith<QuoteLine> get copyWith => _$QuoteLineCopyWithImpl<QuoteLine>(this as QuoteLine, _$identity);

  /// Serializes this QuoteLine to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as QuoteLine;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is QuoteLine&&(identical(other.item, _this.item) || other.item == _this.item)&&(identical(other.unit, _this.unit) || other.unit == _this.unit)&&(identical(other.perCarton, _this.perCarton) || other.perCarton == _this.perCarton)&&(identical(other.litresPerEa, _this.litresPerEa) || other.litresPerEa == _this.litresPerEa)&&(identical(other.qty, _this.qty) || other.qty == _this.qty)&&(identical(other.paid, _this.paid) || other.paid == _this.paid)&&(identical(other.foc, _this.foc) || other.foc == _this.foc)&&(identical(other.ea, _this.ea) || other.ea == _this.ea)&&(identical(other.vol, _this.vol) || other.vol == _this.vol)&&(identical(other.dlp, _this.dlp) || other.dlp == _this.dlp)&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&(identical(other.min, _this.min) || other.min == _this.min)&&(identical(other.available, _this.available) || other.available == _this.available)&&(identical(other.error, _this.error) || other.error == _this.error)&&(identical(other.minError, _this.minError) || other.minError == _this.minError)&&(identical(other.focEditable, _this.focEditable) || other.focEditable == _this.focEditable)&&(identical(other.manualFoc, _this.manualFoc) || other.manualFoc == _this.manualFoc)&&(identical(other.finalRate, _this.finalRate) || other.finalRate == _this.finalRate)&&(identical(other.gst, _this.gst) || other.gst == _this.gst)&&const DeepCollectionEquality().equals(other.save, _this.save));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as QuoteLine;
  return Object.hashAll([runtimeType,_this.item,_this.unit,_this.perCarton,_this.litresPerEa,_this.qty,_this.paid,_this.foc,_this.ea,_this.vol,_this.dlp,_this.amount,_this.min,_this.available,_this.error,_this.minError,_this.focEditable,_this.manualFoc,_this.finalRate,_this.gst,const DeepCollectionEquality().hash(_this.save)]);
}

@override
String toString() {
  final _this = this as QuoteLine;
  return 'QuoteLine(item: ${_this.item}, unit: ${_this.unit}, perCarton: ${_this.perCarton}, litresPerEa: ${_this.litresPerEa}, qty: ${_this.qty}, paid: ${_this.paid}, foc: ${_this.foc}, ea: ${_this.ea}, vol: ${_this.vol}, dlp: ${_this.dlp}, amount: ${_this.amount}, min: ${_this.min}, available: ${_this.available}, error: ${_this.error}, minError: ${_this.minError}, focEditable: ${_this.focEditable}, manualFoc: ${_this.manualFoc}, finalRate: ${_this.finalRate}, gst: ${_this.gst}, save: ${_this.save})';
}


}

/// @nodoc
abstract mixin class $QuoteLineCopyWith<$Res>  {
  factory $QuoteLineCopyWith(QuoteLine value, $Res Function(QuoteLine) _then) = _$QuoteLineCopyWithImpl;
@useResult
$Res call({
 String item, String unit, int perCarton, int litresPerEa, int? qty, int paid, int foc, int ea, int vol, double? dlp, double? amount, int min, int? available, String? error, String? minError, bool focEditable, bool manualFoc,@JsonKey(name: 'final') String? finalRate, String? gst, Map<String, dynamic> save
});




}
/// @nodoc
class _$QuoteLineCopyWithImpl<$Res>
    implements $QuoteLineCopyWith<$Res> {
  _$QuoteLineCopyWithImpl(this._self, this._then);

  final QuoteLine _self;
  final $Res Function(QuoteLine) _then;

/// Create a copy of QuoteLine
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? item = null,Object? unit = null,Object? perCarton = null,Object? litresPerEa = null,Object? qty = freezed,Object? paid = null,Object? foc = null,Object? ea = null,Object? vol = null,Object? dlp = freezed,Object? amount = freezed,Object? min = null,Object? available = freezed,Object? error = freezed,Object? minError = freezed,Object? focEditable = null,Object? manualFoc = null,Object? finalRate = freezed,Object? gst = freezed,Object? save = null,}) {
  return _then(QuoteLine(
item: null == item ? _self.item : item // ignore: cast_nullable_to_non_nullable
as String,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as String,perCarton: null == perCarton ? _self.perCarton : perCarton // ignore: cast_nullable_to_non_nullable
as int,litresPerEa: null == litresPerEa ? _self.litresPerEa : litresPerEa // ignore: cast_nullable_to_non_nullable
as int,qty: freezed == qty ? _self.qty : qty // ignore: cast_nullable_to_non_nullable
as int?,paid: null == paid ? _self.paid : paid // ignore: cast_nullable_to_non_nullable
as int,foc: null == foc ? _self.foc : foc // ignore: cast_nullable_to_non_nullable
as int,ea: null == ea ? _self.ea : ea // ignore: cast_nullable_to_non_nullable
as int,vol: null == vol ? _self.vol : vol // ignore: cast_nullable_to_non_nullable
as int,dlp: freezed == dlp ? _self.dlp : dlp // ignore: cast_nullable_to_non_nullable
as double?,amount: freezed == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as double?,min: null == min ? _self.min : min // ignore: cast_nullable_to_non_nullable
as int,available: freezed == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as int?,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,minError: freezed == minError ? _self.minError : minError // ignore: cast_nullable_to_non_nullable
as String?,focEditable: null == focEditable ? _self.focEditable : focEditable // ignore: cast_nullable_to_non_nullable
as bool,manualFoc: null == manualFoc ? _self.manualFoc : manualFoc // ignore: cast_nullable_to_non_nullable
as bool,finalRate: freezed == finalRate ? _self.finalRate : finalRate // ignore: cast_nullable_to_non_nullable
as String?,gst: freezed == gst ? _self.gst : gst // ignore: cast_nullable_to_non_nullable
as String?,save: null == save ? _self.save : save // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}

}


/// Adds pattern-matching-related methods to [QuoteLine].
extension QuoteLinePatterns on QuoteLine {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _QuoteLine value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _QuoteLine() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _QuoteLine value)  $default,){
final _that = this;
switch (_that) {
case _QuoteLine():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _QuoteLine value)?  $default,){
final _that = this;
switch (_that) {
case _QuoteLine() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String item,  String unit,  int perCarton,  int litresPerEa,  int? qty,  int paid,  int foc,  int ea,  int vol,  double? dlp,  double? amount,  int min,  int? available,  String? error,  String? minError,  bool focEditable,  bool manualFoc, @JsonKey(name: 'final')  String? finalRate,  String? gst,  Map<String, dynamic> save)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _QuoteLine() when $default != null:
return $default(_that.item,_that.unit,_that.perCarton,_that.litresPerEa,_that.qty,_that.paid,_that.foc,_that.ea,_that.vol,_that.dlp,_that.amount,_that.min,_that.available,_that.error,_that.minError,_that.focEditable,_that.manualFoc,_that.finalRate,_that.gst,_that.save);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String item,  String unit,  int perCarton,  int litresPerEa,  int? qty,  int paid,  int foc,  int ea,  int vol,  double? dlp,  double? amount,  int min,  int? available,  String? error,  String? minError,  bool focEditable,  bool manualFoc, @JsonKey(name: 'final')  String? finalRate,  String? gst,  Map<String, dynamic> save)  $default,) {final _that = this;
switch (_that) {
case _QuoteLine():
return $default(_that.item,_that.unit,_that.perCarton,_that.litresPerEa,_that.qty,_that.paid,_that.foc,_that.ea,_that.vol,_that.dlp,_that.amount,_that.min,_that.available,_that.error,_that.minError,_that.focEditable,_that.manualFoc,_that.finalRate,_that.gst,_that.save);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String item,  String unit,  int perCarton,  int litresPerEa,  int? qty,  int paid,  int foc,  int ea,  int vol,  double? dlp,  double? amount,  int min,  int? available,  String? error,  String? minError,  bool focEditable,  bool manualFoc, @JsonKey(name: 'final')  String? finalRate,  String? gst,  Map<String, dynamic> save)?  $default,) {final _that = this;
switch (_that) {
case _QuoteLine() when $default != null:
return $default(_that.item,_that.unit,_that.perCarton,_that.litresPerEa,_that.qty,_that.paid,_that.foc,_that.ea,_that.vol,_that.dlp,_that.amount,_that.min,_that.available,_that.error,_that.minError,_that.focEditable,_that.manualFoc,_that.finalRate,_that.gst,_that.save);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _QuoteLine implements QuoteLine {
  const _QuoteLine({required this.item, this.unit = 'EA', this.perCarton = 1, this.litresPerEa = 20, this.qty, this.paid = 0, this.foc = 0, this.ea = 0, this.vol = 0, this.dlp, this.amount, this.min = 0, this.available, this.error, this.minError, this.focEditable = false, this.manualFoc = false, @JsonKey(name: 'final') this.finalRate, this.gst,  Map<String, dynamic> save = const <String, dynamic>{}}): _save = save;
  factory _QuoteLine.fromJson(Map<String, dynamic> json) => _$QuoteLineFromJson(json);

@override final  String item;
@override@JsonKey() final  String unit;
@override@JsonKey() final  int perCarton;
@override@JsonKey() final  int litresPerEa;
@override final  int? qty;
@override@JsonKey() final  int paid;
@override@JsonKey() final  int foc;
@override@JsonKey() final  int ea;
@override@JsonKey() final  int vol;
@override final  double? dlp;
@override final  double? amount;
@override@JsonKey() final  int min;
@override final  int? available;
@override final  String? error;
@override final  String? minError;
/// Rate / FOC typed on the line (users who may: meta.rate_foc). All worked out by the server.
@override@JsonKey() final  bool focEditable;
@override@JsonKey() final  bool manualFoc;
@override@JsonKey(name: 'final') final  String? finalRate;
@override final  String? gst;
 final  Map<String, dynamic> _save;
@override@JsonKey() Map<String, dynamic> get save {
  if (_save is EqualUnmodifiableMapView) return _save;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(_save);
}


/// Create a copy of QuoteLine
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$QuoteLineCopyWith<_QuoteLine> get copyWith => __$QuoteLineCopyWithImpl<_QuoteLine>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$QuoteLineToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _QuoteLine&&(identical(other.item, item) || other.item == item)&&(identical(other.unit, unit) || other.unit == unit)&&(identical(other.perCarton, perCarton) || other.perCarton == perCarton)&&(identical(other.litresPerEa, litresPerEa) || other.litresPerEa == litresPerEa)&&(identical(other.qty, qty) || other.qty == qty)&&(identical(other.paid, paid) || other.paid == paid)&&(identical(other.foc, foc) || other.foc == foc)&&(identical(other.ea, ea) || other.ea == ea)&&(identical(other.vol, vol) || other.vol == vol)&&(identical(other.dlp, dlp) || other.dlp == dlp)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.min, min) || other.min == min)&&(identical(other.available, available) || other.available == available)&&(identical(other.error, error) || other.error == error)&&(identical(other.minError, minError) || other.minError == minError)&&(identical(other.focEditable, focEditable) || other.focEditable == focEditable)&&(identical(other.manualFoc, manualFoc) || other.manualFoc == manualFoc)&&(identical(other.finalRate, finalRate) || other.finalRate == finalRate)&&(identical(other.gst, gst) || other.gst == gst)&&const DeepCollectionEquality().equals(other.save, _save));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,item,unit,perCarton,litresPerEa,qty,paid,foc,ea,vol,dlp,amount,min,available,error,minError,focEditable,manualFoc,finalRate,gst,const DeepCollectionEquality().hash(_save)]);
}

@override
String toString() {
    return 'QuoteLine(item: $item, unit: $unit, perCarton: $perCarton, litresPerEa: $litresPerEa, qty: $qty, paid: $paid, foc: $foc, ea: $ea, vol: $vol, dlp: $dlp, amount: $amount, min: $min, available: $available, error: $error, minError: $minError, focEditable: $focEditable, manualFoc: $manualFoc, finalRate: $finalRate, gst: $gst, save: $save)';
}


}

/// @nodoc
abstract mixin class _$QuoteLineCopyWith<$Res> implements $QuoteLineCopyWith<$Res> {
  factory _$QuoteLineCopyWith(_QuoteLine value, $Res Function(_QuoteLine) _then) = __$QuoteLineCopyWithImpl;
@override @useResult
$Res call({
 String item, String unit, int perCarton, int litresPerEa, int? qty, int paid, int foc, int ea, int vol, double? dlp, double? amount, int min, int? available, String? error, String? minError, bool focEditable, bool manualFoc,@JsonKey(name: 'final') String? finalRate, String? gst, Map<String, dynamic> save
});




}
/// @nodoc
class __$QuoteLineCopyWithImpl<$Res>
    implements _$QuoteLineCopyWith<$Res> {
  __$QuoteLineCopyWithImpl(this._self, this._then);

  final _QuoteLine _self;
  final $Res Function(_QuoteLine) _then;

/// Create a copy of QuoteLine
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? item = null,Object? unit = null,Object? perCarton = null,Object? litresPerEa = null,Object? qty = freezed,Object? paid = null,Object? foc = null,Object? ea = null,Object? vol = null,Object? dlp = freezed,Object? amount = freezed,Object? min = null,Object? available = freezed,Object? error = freezed,Object? minError = freezed,Object? focEditable = null,Object? manualFoc = null,Object? finalRate = freezed,Object? gst = freezed,Object? save = null,}) {
  return _then(_QuoteLine(
item: null == item ? _self.item : item // ignore: cast_nullable_to_non_nullable
as String,unit: null == unit ? _self.unit : unit // ignore: cast_nullable_to_non_nullable
as String,perCarton: null == perCarton ? _self.perCarton : perCarton // ignore: cast_nullable_to_non_nullable
as int,litresPerEa: null == litresPerEa ? _self.litresPerEa : litresPerEa // ignore: cast_nullable_to_non_nullable
as int,qty: freezed == qty ? _self.qty : qty // ignore: cast_nullable_to_non_nullable
as int?,paid: null == paid ? _self.paid : paid // ignore: cast_nullable_to_non_nullable
as int,foc: null == foc ? _self.foc : foc // ignore: cast_nullable_to_non_nullable
as int,ea: null == ea ? _self.ea : ea // ignore: cast_nullable_to_non_nullable
as int,vol: null == vol ? _self.vol : vol // ignore: cast_nullable_to_non_nullable
as int,dlp: freezed == dlp ? _self.dlp : dlp // ignore: cast_nullable_to_non_nullable
as double?,amount: freezed == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as double?,min: null == min ? _self.min : min // ignore: cast_nullable_to_non_nullable
as int,available: freezed == available ? _self.available : available // ignore: cast_nullable_to_non_nullable
as int?,error: freezed == error ? _self.error : error // ignore: cast_nullable_to_non_nullable
as String?,minError: freezed == minError ? _self.minError : minError // ignore: cast_nullable_to_non_nullable
as String?,focEditable: null == focEditable ? _self.focEditable : focEditable // ignore: cast_nullable_to_non_nullable
as bool,manualFoc: null == manualFoc ? _self.manualFoc : manualFoc // ignore: cast_nullable_to_non_nullable
as bool,finalRate: freezed == finalRate ? _self.finalRate : finalRate // ignore: cast_nullable_to_non_nullable
as String?,gst: freezed == gst ? _self.gst : gst // ignore: cast_nullable_to_non_nullable
as String?,save: null == save ? _self._save : save // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>,
  ));
}


}


/// @nodoc
mixin _$QuoteTotals {

 int get paid; int get foc; int get ea; int get vol; double get amount;
/// Create a copy of QuoteTotals
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$QuoteTotalsCopyWith<QuoteTotals> get copyWith => _$QuoteTotalsCopyWithImpl<QuoteTotals>(this as QuoteTotals, _$identity);

  /// Serializes this QuoteTotals to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as QuoteTotals;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is QuoteTotals&&(identical(other.paid, _this.paid) || other.paid == _this.paid)&&(identical(other.foc, _this.foc) || other.foc == _this.foc)&&(identical(other.ea, _this.ea) || other.ea == _this.ea)&&(identical(other.vol, _this.vol) || other.vol == _this.vol)&&(identical(other.amount, _this.amount) || other.amount == _this.amount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as QuoteTotals;
  return Object.hash(runtimeType,_this.paid,_this.foc,_this.ea,_this.vol,_this.amount);
}

@override
String toString() {
  final _this = this as QuoteTotals;
  return 'QuoteTotals(paid: ${_this.paid}, foc: ${_this.foc}, ea: ${_this.ea}, vol: ${_this.vol}, amount: ${_this.amount})';
}


}

/// @nodoc
abstract mixin class $QuoteTotalsCopyWith<$Res>  {
  factory $QuoteTotalsCopyWith(QuoteTotals value, $Res Function(QuoteTotals) _then) = _$QuoteTotalsCopyWithImpl;
@useResult
$Res call({
 int paid, int foc, int ea, int vol, double amount
});




}
/// @nodoc
class _$QuoteTotalsCopyWithImpl<$Res>
    implements $QuoteTotalsCopyWith<$Res> {
  _$QuoteTotalsCopyWithImpl(this._self, this._then);

  final QuoteTotals _self;
  final $Res Function(QuoteTotals) _then;

/// Create a copy of QuoteTotals
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? paid = null,Object? foc = null,Object? ea = null,Object? vol = null,Object? amount = null,}) {
  return _then(QuoteTotals(
paid: null == paid ? _self.paid : paid // ignore: cast_nullable_to_non_nullable
as int,foc: null == foc ? _self.foc : foc // ignore: cast_nullable_to_non_nullable
as int,ea: null == ea ? _self.ea : ea // ignore: cast_nullable_to_non_nullable
as int,vol: null == vol ? _self.vol : vol // ignore: cast_nullable_to_non_nullable
as int,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as double,
  ));
}

}


/// Adds pattern-matching-related methods to [QuoteTotals].
extension QuoteTotalsPatterns on QuoteTotals {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _QuoteTotals value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _QuoteTotals() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _QuoteTotals value)  $default,){
final _that = this;
switch (_that) {
case _QuoteTotals():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _QuoteTotals value)?  $default,){
final _that = this;
switch (_that) {
case _QuoteTotals() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int paid,  int foc,  int ea,  int vol,  double amount)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _QuoteTotals() when $default != null:
return $default(_that.paid,_that.foc,_that.ea,_that.vol,_that.amount);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int paid,  int foc,  int ea,  int vol,  double amount)  $default,) {final _that = this;
switch (_that) {
case _QuoteTotals():
return $default(_that.paid,_that.foc,_that.ea,_that.vol,_that.amount);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int paid,  int foc,  int ea,  int vol,  double amount)?  $default,) {final _that = this;
switch (_that) {
case _QuoteTotals() when $default != null:
return $default(_that.paid,_that.foc,_that.ea,_that.vol,_that.amount);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _QuoteTotals implements QuoteTotals {
  const _QuoteTotals({this.paid = 0, this.foc = 0, this.ea = 0, this.vol = 0, this.amount = 0.0});
  factory _QuoteTotals.fromJson(Map<String, dynamic> json) => _$QuoteTotalsFromJson(json);

@override@JsonKey() final  int paid;
@override@JsonKey() final  int foc;
@override@JsonKey() final  int ea;
@override@JsonKey() final  int vol;
@override@JsonKey() final  double amount;

/// Create a copy of QuoteTotals
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$QuoteTotalsCopyWith<_QuoteTotals> get copyWith => __$QuoteTotalsCopyWithImpl<_QuoteTotals>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$QuoteTotalsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _QuoteTotals&&(identical(other.paid, paid) || other.paid == paid)&&(identical(other.foc, foc) || other.foc == foc)&&(identical(other.ea, ea) || other.ea == ea)&&(identical(other.vol, vol) || other.vol == vol)&&(identical(other.amount, amount) || other.amount == amount));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,paid,foc,ea,vol,amount);
}

@override
String toString() {
    return 'QuoteTotals(paid: $paid, foc: $foc, ea: $ea, vol: $vol, amount: $amount)';
}


}

/// @nodoc
abstract mixin class _$QuoteTotalsCopyWith<$Res> implements $QuoteTotalsCopyWith<$Res> {
  factory _$QuoteTotalsCopyWith(_QuoteTotals value, $Res Function(_QuoteTotals) _then) = __$QuoteTotalsCopyWithImpl;
@override @useResult
$Res call({
 int paid, int foc, int ea, int vol, double amount
});




}
/// @nodoc
class __$QuoteTotalsCopyWithImpl<$Res>
    implements _$QuoteTotalsCopyWith<$Res> {
  __$QuoteTotalsCopyWithImpl(this._self, this._then);

  final _QuoteTotals _self;
  final $Res Function(_QuoteTotals) _then;

/// Create a copy of QuoteTotals
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? paid = null,Object? foc = null,Object? ea = null,Object? vol = null,Object? amount = null,}) {
  return _then(_QuoteTotals(
paid: null == paid ? _self.paid : paid // ignore: cast_nullable_to_non_nullable
as int,foc: null == foc ? _self.foc : foc // ignore: cast_nullable_to_non_nullable
as int,ea: null == ea ? _self.ea : ea // ignore: cast_nullable_to_non_nullable
as int,vol: null == vol ? _self.vol : vol // ignore: cast_nullable_to_non_nullable
as int,amount: null == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as double,
  ));
}


}


/// @nodoc
mixin _$Order {

 int get id; String get ref; String get status; String get docType; String get deliveryStage; String? get orderDate; String? get sapCode; String? get outlet; String? get zone; String? get state; String? get ro; String? get district; String? get salesArea; String? get remarks; int get totalEa; int get totalVol; List<OrderItem> get items; String get createdBy; String? get createdByName; String? get createdAt; String? get submittedAt; String? get decidedByName; String? get decidedAt; String? get reviewComment; String get approversLabel; String? get updatedAt; bool get taxInv; bool get hasReceipt; bool get hasPod; bool get tataFlow; bool get split; String? get voucherNo; String? get invoiceNo; String? get voucherNo2; String? get invoiceNo2; OrderPay? get pay; double? get payTotal; bool get hasInvoiceFile; String get invoiceMode; Map<String, dynamic>? get invoiceEdits; OrderFile? get receipt; OrderFile? get pod; OrderFile? get invoiceFile; OrderReturn? get ret; OrderCaps get can; List<OrderEvent> get events;/// only from "get" with figures=1: the lines as the order page and the review show them (rates, amounts, FOC notes: display texts from the server)
 Map<String, dynamic>? get figures;
/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrderCopyWith<Order> get copyWith => _$OrderCopyWithImpl<Order>(this as Order, _$identity);

  /// Serializes this Order to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as Order;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is Order&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.ref, _this.ref) || other.ref == _this.ref)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.docType, _this.docType) || other.docType == _this.docType)&&(identical(other.deliveryStage, _this.deliveryStage) || other.deliveryStage == _this.deliveryStage)&&(identical(other.orderDate, _this.orderDate) || other.orderDate == _this.orderDate)&&(identical(other.sapCode, _this.sapCode) || other.sapCode == _this.sapCode)&&(identical(other.outlet, _this.outlet) || other.outlet == _this.outlet)&&(identical(other.zone, _this.zone) || other.zone == _this.zone)&&(identical(other.state, _this.state) || other.state == _this.state)&&(identical(other.ro, _this.ro) || other.ro == _this.ro)&&(identical(other.district, _this.district) || other.district == _this.district)&&(identical(other.salesArea, _this.salesArea) || other.salesArea == _this.salesArea)&&(identical(other.remarks, _this.remarks) || other.remarks == _this.remarks)&&(identical(other.totalEa, _this.totalEa) || other.totalEa == _this.totalEa)&&(identical(other.totalVol, _this.totalVol) || other.totalVol == _this.totalVol)&&const DeepCollectionEquality().equals(other.items, _this.items)&&(identical(other.createdBy, _this.createdBy) || other.createdBy == _this.createdBy)&&(identical(other.createdByName, _this.createdByName) || other.createdByName == _this.createdByName)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.submittedAt, _this.submittedAt) || other.submittedAt == _this.submittedAt)&&(identical(other.decidedByName, _this.decidedByName) || other.decidedByName == _this.decidedByName)&&(identical(other.decidedAt, _this.decidedAt) || other.decidedAt == _this.decidedAt)&&(identical(other.reviewComment, _this.reviewComment) || other.reviewComment == _this.reviewComment)&&(identical(other.approversLabel, _this.approversLabel) || other.approversLabel == _this.approversLabel)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&(identical(other.taxInv, _this.taxInv) || other.taxInv == _this.taxInv)&&(identical(other.hasReceipt, _this.hasReceipt) || other.hasReceipt == _this.hasReceipt)&&(identical(other.hasPod, _this.hasPod) || other.hasPod == _this.hasPod)&&(identical(other.tataFlow, _this.tataFlow) || other.tataFlow == _this.tataFlow)&&(identical(other.split, _this.split) || other.split == _this.split)&&(identical(other.voucherNo, _this.voucherNo) || other.voucherNo == _this.voucherNo)&&(identical(other.invoiceNo, _this.invoiceNo) || other.invoiceNo == _this.invoiceNo)&&(identical(other.voucherNo2, _this.voucherNo2) || other.voucherNo2 == _this.voucherNo2)&&(identical(other.invoiceNo2, _this.invoiceNo2) || other.invoiceNo2 == _this.invoiceNo2)&&(identical(other.pay, _this.pay) || other.pay == _this.pay)&&(identical(other.payTotal, _this.payTotal) || other.payTotal == _this.payTotal)&&(identical(other.hasInvoiceFile, _this.hasInvoiceFile) || other.hasInvoiceFile == _this.hasInvoiceFile)&&(identical(other.invoiceMode, _this.invoiceMode) || other.invoiceMode == _this.invoiceMode)&&const DeepCollectionEquality().equals(other.invoiceEdits, _this.invoiceEdits)&&(identical(other.receipt, _this.receipt) || other.receipt == _this.receipt)&&(identical(other.pod, _this.pod) || other.pod == _this.pod)&&(identical(other.invoiceFile, _this.invoiceFile) || other.invoiceFile == _this.invoiceFile)&&(identical(other.ret, _this.ret) || other.ret == _this.ret)&&(identical(other.can, _this.can) || other.can == _this.can)&&const DeepCollectionEquality().equals(other.events, _this.events)&&const DeepCollectionEquality().equals(other.figures, _this.figures));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as Order;
  return Object.hashAll([runtimeType,_this.id,_this.ref,_this.status,_this.docType,_this.deliveryStage,_this.orderDate,_this.sapCode,_this.outlet,_this.zone,_this.state,_this.ro,_this.district,_this.salesArea,_this.remarks,_this.totalEa,_this.totalVol,const DeepCollectionEquality().hash(_this.items),_this.createdBy,_this.createdByName,_this.createdAt,_this.submittedAt,_this.decidedByName,_this.decidedAt,_this.reviewComment,_this.approversLabel,_this.updatedAt,_this.taxInv,_this.hasReceipt,_this.hasPod,_this.tataFlow,_this.split,_this.voucherNo,_this.invoiceNo,_this.voucherNo2,_this.invoiceNo2,_this.pay,_this.payTotal,_this.hasInvoiceFile,_this.invoiceMode,const DeepCollectionEquality().hash(_this.invoiceEdits),_this.receipt,_this.pod,_this.invoiceFile,_this.ret,_this.can,const DeepCollectionEquality().hash(_this.events),const DeepCollectionEquality().hash(_this.figures)]);
}

@override
String toString() {
  final _this = this as Order;
  return 'Order(id: ${_this.id}, ref: ${_this.ref}, status: ${_this.status}, docType: ${_this.docType}, deliveryStage: ${_this.deliveryStage}, orderDate: ${_this.orderDate}, sapCode: ${_this.sapCode}, outlet: ${_this.outlet}, zone: ${_this.zone}, state: ${_this.state}, ro: ${_this.ro}, district: ${_this.district}, salesArea: ${_this.salesArea}, remarks: ${_this.remarks}, totalEa: ${_this.totalEa}, totalVol: ${_this.totalVol}, items: ${_this.items}, createdBy: ${_this.createdBy}, createdByName: ${_this.createdByName}, createdAt: ${_this.createdAt}, submittedAt: ${_this.submittedAt}, decidedByName: ${_this.decidedByName}, decidedAt: ${_this.decidedAt}, reviewComment: ${_this.reviewComment}, approversLabel: ${_this.approversLabel}, updatedAt: ${_this.updatedAt}, taxInv: ${_this.taxInv}, hasReceipt: ${_this.hasReceipt}, hasPod: ${_this.hasPod}, tataFlow: ${_this.tataFlow}, split: ${_this.split}, voucherNo: ${_this.voucherNo}, invoiceNo: ${_this.invoiceNo}, voucherNo2: ${_this.voucherNo2}, invoiceNo2: ${_this.invoiceNo2}, pay: ${_this.pay}, payTotal: ${_this.payTotal}, hasInvoiceFile: ${_this.hasInvoiceFile}, invoiceMode: ${_this.invoiceMode}, invoiceEdits: ${_this.invoiceEdits}, receipt: ${_this.receipt}, pod: ${_this.pod}, invoiceFile: ${_this.invoiceFile}, ret: ${_this.ret}, can: ${_this.can}, events: ${_this.events}, figures: ${_this.figures})';
}


}

/// @nodoc
abstract mixin class $OrderCopyWith<$Res>  {
  factory $OrderCopyWith(Order value, $Res Function(Order) _then) = _$OrderCopyWithImpl;
@useResult
$Res call({
 int id, String ref, String status, String docType, String deliveryStage, String? orderDate, String? sapCode, String? outlet, String? zone, String? state, String? ro, String? district, String? salesArea, String? remarks, int totalEa, int totalVol, List<OrderItem> items, String createdBy, String? createdByName, String? createdAt, String? submittedAt, String? decidedByName, String? decidedAt, String? reviewComment, String approversLabel, String? updatedAt, bool taxInv, bool hasReceipt, bool hasPod, bool tataFlow, bool split, String? voucherNo, String? invoiceNo, String? voucherNo2, String? invoiceNo2, OrderPay? pay, double? payTotal, bool hasInvoiceFile, String invoiceMode, Map<String, dynamic>? invoiceEdits, OrderFile? receipt, OrderFile? pod, OrderFile? invoiceFile, OrderReturn? ret, OrderCaps can, List<OrderEvent> events, Map<String, dynamic>? figures
});


$OrderPayCopyWith<$Res>? get pay;$OrderFileCopyWith<$Res>? get receipt;$OrderFileCopyWith<$Res>? get pod;$OrderFileCopyWith<$Res>? get invoiceFile;$OrderReturnCopyWith<$Res>? get ret;$OrderCapsCopyWith<$Res> get can;

}
/// @nodoc
class _$OrderCopyWithImpl<$Res>
    implements $OrderCopyWith<$Res> {
  _$OrderCopyWithImpl(this._self, this._then);

  final Order _self;
  final $Res Function(Order) _then;

/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? ref = null,Object? status = null,Object? docType = null,Object? deliveryStage = null,Object? orderDate = freezed,Object? sapCode = freezed,Object? outlet = freezed,Object? zone = freezed,Object? state = freezed,Object? ro = freezed,Object? district = freezed,Object? salesArea = freezed,Object? remarks = freezed,Object? totalEa = null,Object? totalVol = null,Object? items = null,Object? createdBy = null,Object? createdByName = freezed,Object? createdAt = freezed,Object? submittedAt = freezed,Object? decidedByName = freezed,Object? decidedAt = freezed,Object? reviewComment = freezed,Object? approversLabel = null,Object? updatedAt = freezed,Object? taxInv = null,Object? hasReceipt = null,Object? hasPod = null,Object? tataFlow = null,Object? split = null,Object? voucherNo = freezed,Object? invoiceNo = freezed,Object? voucherNo2 = freezed,Object? invoiceNo2 = freezed,Object? pay = freezed,Object? payTotal = freezed,Object? hasInvoiceFile = null,Object? invoiceMode = null,Object? invoiceEdits = freezed,Object? receipt = freezed,Object? pod = freezed,Object? invoiceFile = freezed,Object? ret = freezed,Object? can = null,Object? events = null,Object? figures = freezed,}) {
  return _then(Order(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,ref: null == ref ? _self.ref : ref // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,docType: null == docType ? _self.docType : docType // ignore: cast_nullable_to_non_nullable
as String,deliveryStage: null == deliveryStage ? _self.deliveryStage : deliveryStage // ignore: cast_nullable_to_non_nullable
as String,orderDate: freezed == orderDate ? _self.orderDate : orderDate // ignore: cast_nullable_to_non_nullable
as String?,sapCode: freezed == sapCode ? _self.sapCode : sapCode // ignore: cast_nullable_to_non_nullable
as String?,outlet: freezed == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as String?,zone: freezed == zone ? _self.zone : zone // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,ro: freezed == ro ? _self.ro : ro // ignore: cast_nullable_to_non_nullable
as String?,district: freezed == district ? _self.district : district // ignore: cast_nullable_to_non_nullable
as String?,salesArea: freezed == salesArea ? _self.salesArea : salesArea // ignore: cast_nullable_to_non_nullable
as String?,remarks: freezed == remarks ? _self.remarks : remarks // ignore: cast_nullable_to_non_nullable
as String?,totalEa: null == totalEa ? _self.totalEa : totalEa // ignore: cast_nullable_to_non_nullable
as int,totalVol: null == totalVol ? _self.totalVol : totalVol // ignore: cast_nullable_to_non_nullable
as int,items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<OrderItem>,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdByName: freezed == createdByName ? _self.createdByName : createdByName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,submittedAt: freezed == submittedAt ? _self.submittedAt : submittedAt // ignore: cast_nullable_to_non_nullable
as String?,decidedByName: freezed == decidedByName ? _self.decidedByName : decidedByName // ignore: cast_nullable_to_non_nullable
as String?,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as String?,reviewComment: freezed == reviewComment ? _self.reviewComment : reviewComment // ignore: cast_nullable_to_non_nullable
as String?,approversLabel: null == approversLabel ? _self.approversLabel : approversLabel // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as String?,taxInv: null == taxInv ? _self.taxInv : taxInv // ignore: cast_nullable_to_non_nullable
as bool,hasReceipt: null == hasReceipt ? _self.hasReceipt : hasReceipt // ignore: cast_nullable_to_non_nullable
as bool,hasPod: null == hasPod ? _self.hasPod : hasPod // ignore: cast_nullable_to_non_nullable
as bool,tataFlow: null == tataFlow ? _self.tataFlow : tataFlow // ignore: cast_nullable_to_non_nullable
as bool,split: null == split ? _self.split : split // ignore: cast_nullable_to_non_nullable
as bool,voucherNo: freezed == voucherNo ? _self.voucherNo : voucherNo // ignore: cast_nullable_to_non_nullable
as String?,invoiceNo: freezed == invoiceNo ? _self.invoiceNo : invoiceNo // ignore: cast_nullable_to_non_nullable
as String?,voucherNo2: freezed == voucherNo2 ? _self.voucherNo2 : voucherNo2 // ignore: cast_nullable_to_non_nullable
as String?,invoiceNo2: freezed == invoiceNo2 ? _self.invoiceNo2 : invoiceNo2 // ignore: cast_nullable_to_non_nullable
as String?,pay: freezed == pay ? _self.pay : pay // ignore: cast_nullable_to_non_nullable
as OrderPay?,payTotal: freezed == payTotal ? _self.payTotal : payTotal // ignore: cast_nullable_to_non_nullable
as double?,hasInvoiceFile: null == hasInvoiceFile ? _self.hasInvoiceFile : hasInvoiceFile // ignore: cast_nullable_to_non_nullable
as bool,invoiceMode: null == invoiceMode ? _self.invoiceMode : invoiceMode // ignore: cast_nullable_to_non_nullable
as String,invoiceEdits: freezed == invoiceEdits ? _self.invoiceEdits : invoiceEdits // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,receipt: freezed == receipt ? _self.receipt : receipt // ignore: cast_nullable_to_non_nullable
as OrderFile?,pod: freezed == pod ? _self.pod : pod // ignore: cast_nullable_to_non_nullable
as OrderFile?,invoiceFile: freezed == invoiceFile ? _self.invoiceFile : invoiceFile // ignore: cast_nullable_to_non_nullable
as OrderFile?,ret: freezed == ret ? _self.ret : ret // ignore: cast_nullable_to_non_nullable
as OrderReturn?,can: null == can ? _self.can : can // ignore: cast_nullable_to_non_nullable
as OrderCaps,events: null == events ? _self.events : events // ignore: cast_nullable_to_non_nullable
as List<OrderEvent>,figures: freezed == figures ? _self.figures : figures // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}
/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderPayCopyWith<$Res>? get pay {
    if (_self.pay == null) {
    return null;
  }

  return $OrderPayCopyWith<$Res>(_self.pay!, (value) {
    return _then(_self.copyWith(pay: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderFileCopyWith<$Res>? get receipt {
    if (_self.receipt == null) {
    return null;
  }

  return $OrderFileCopyWith<$Res>(_self.receipt!, (value) {
    return _then(_self.copyWith(receipt: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderFileCopyWith<$Res>? get pod {
    if (_self.pod == null) {
    return null;
  }

  return $OrderFileCopyWith<$Res>(_self.pod!, (value) {
    return _then(_self.copyWith(pod: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderFileCopyWith<$Res>? get invoiceFile {
    if (_self.invoiceFile == null) {
    return null;
  }

  return $OrderFileCopyWith<$Res>(_self.invoiceFile!, (value) {
    return _then(_self.copyWith(invoiceFile: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderReturnCopyWith<$Res>? get ret {
    if (_self.ret == null) {
    return null;
  }

  return $OrderReturnCopyWith<$Res>(_self.ret!, (value) {
    return _then(_self.copyWith(ret: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderCapsCopyWith<$Res> get can {
  
  return $OrderCapsCopyWith<$Res>(_self.can, (value) {
    return _then(_self.copyWith(can: value));
  });
}
}


/// Adds pattern-matching-related methods to [Order].
extension OrderPatterns on Order {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _Order value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _Order() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _Order value)  $default,){
final _that = this;
switch (_that) {
case _Order():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _Order value)?  $default,){
final _that = this;
switch (_that) {
case _Order() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  String ref,  String status,  String docType,  String deliveryStage,  String? orderDate,  String? sapCode,  String? outlet,  String? zone,  String? state,  String? ro,  String? district,  String? salesArea,  String? remarks,  int totalEa,  int totalVol,  List<OrderItem> items,  String createdBy,  String? createdByName,  String? createdAt,  String? submittedAt,  String? decidedByName,  String? decidedAt,  String? reviewComment,  String approversLabel,  String? updatedAt,  bool taxInv,  bool hasReceipt,  bool hasPod,  bool tataFlow,  bool split,  String? voucherNo,  String? invoiceNo,  String? voucherNo2,  String? invoiceNo2,  OrderPay? pay,  double? payTotal,  bool hasInvoiceFile,  String invoiceMode,  Map<String, dynamic>? invoiceEdits,  OrderFile? receipt,  OrderFile? pod,  OrderFile? invoiceFile,  OrderReturn? ret,  OrderCaps can,  List<OrderEvent> events,  Map<String, dynamic>? figures)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _Order() when $default != null:
return $default(_that.id,_that.ref,_that.status,_that.docType,_that.deliveryStage,_that.orderDate,_that.sapCode,_that.outlet,_that.zone,_that.state,_that.ro,_that.district,_that.salesArea,_that.remarks,_that.totalEa,_that.totalVol,_that.items,_that.createdBy,_that.createdByName,_that.createdAt,_that.submittedAt,_that.decidedByName,_that.decidedAt,_that.reviewComment,_that.approversLabel,_that.updatedAt,_that.taxInv,_that.hasReceipt,_that.hasPod,_that.tataFlow,_that.split,_that.voucherNo,_that.invoiceNo,_that.voucherNo2,_that.invoiceNo2,_that.pay,_that.payTotal,_that.hasInvoiceFile,_that.invoiceMode,_that.invoiceEdits,_that.receipt,_that.pod,_that.invoiceFile,_that.ret,_that.can,_that.events,_that.figures);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  String ref,  String status,  String docType,  String deliveryStage,  String? orderDate,  String? sapCode,  String? outlet,  String? zone,  String? state,  String? ro,  String? district,  String? salesArea,  String? remarks,  int totalEa,  int totalVol,  List<OrderItem> items,  String createdBy,  String? createdByName,  String? createdAt,  String? submittedAt,  String? decidedByName,  String? decidedAt,  String? reviewComment,  String approversLabel,  String? updatedAt,  bool taxInv,  bool hasReceipt,  bool hasPod,  bool tataFlow,  bool split,  String? voucherNo,  String? invoiceNo,  String? voucherNo2,  String? invoiceNo2,  OrderPay? pay,  double? payTotal,  bool hasInvoiceFile,  String invoiceMode,  Map<String, dynamic>? invoiceEdits,  OrderFile? receipt,  OrderFile? pod,  OrderFile? invoiceFile,  OrderReturn? ret,  OrderCaps can,  List<OrderEvent> events,  Map<String, dynamic>? figures)  $default,) {final _that = this;
switch (_that) {
case _Order():
return $default(_that.id,_that.ref,_that.status,_that.docType,_that.deliveryStage,_that.orderDate,_that.sapCode,_that.outlet,_that.zone,_that.state,_that.ro,_that.district,_that.salesArea,_that.remarks,_that.totalEa,_that.totalVol,_that.items,_that.createdBy,_that.createdByName,_that.createdAt,_that.submittedAt,_that.decidedByName,_that.decidedAt,_that.reviewComment,_that.approversLabel,_that.updatedAt,_that.taxInv,_that.hasReceipt,_that.hasPod,_that.tataFlow,_that.split,_that.voucherNo,_that.invoiceNo,_that.voucherNo2,_that.invoiceNo2,_that.pay,_that.payTotal,_that.hasInvoiceFile,_that.invoiceMode,_that.invoiceEdits,_that.receipt,_that.pod,_that.invoiceFile,_that.ret,_that.can,_that.events,_that.figures);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  String ref,  String status,  String docType,  String deliveryStage,  String? orderDate,  String? sapCode,  String? outlet,  String? zone,  String? state,  String? ro,  String? district,  String? salesArea,  String? remarks,  int totalEa,  int totalVol,  List<OrderItem> items,  String createdBy,  String? createdByName,  String? createdAt,  String? submittedAt,  String? decidedByName,  String? decidedAt,  String? reviewComment,  String approversLabel,  String? updatedAt,  bool taxInv,  bool hasReceipt,  bool hasPod,  bool tataFlow,  bool split,  String? voucherNo,  String? invoiceNo,  String? voucherNo2,  String? invoiceNo2,  OrderPay? pay,  double? payTotal,  bool hasInvoiceFile,  String invoiceMode,  Map<String, dynamic>? invoiceEdits,  OrderFile? receipt,  OrderFile? pod,  OrderFile? invoiceFile,  OrderReturn? ret,  OrderCaps can,  List<OrderEvent> events,  Map<String, dynamic>? figures)?  $default,) {final _that = this;
switch (_that) {
case _Order() when $default != null:
return $default(_that.id,_that.ref,_that.status,_that.docType,_that.deliveryStage,_that.orderDate,_that.sapCode,_that.outlet,_that.zone,_that.state,_that.ro,_that.district,_that.salesArea,_that.remarks,_that.totalEa,_that.totalVol,_that.items,_that.createdBy,_that.createdByName,_that.createdAt,_that.submittedAt,_that.decidedByName,_that.decidedAt,_that.reviewComment,_that.approversLabel,_that.updatedAt,_that.taxInv,_that.hasReceipt,_that.hasPod,_that.tataFlow,_that.split,_that.voucherNo,_that.invoiceNo,_that.voucherNo2,_that.invoiceNo2,_that.pay,_that.payTotal,_that.hasInvoiceFile,_that.invoiceMode,_that.invoiceEdits,_that.receipt,_that.pod,_that.invoiceFile,_that.ret,_that.can,_that.events,_that.figures);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _Order implements Order {
  const _Order({required this.id, required this.ref, required this.status, this.docType = 'so', this.deliveryStage = '', this.orderDate, this.sapCode, this.outlet, this.zone, this.state, this.ro, this.district, this.salesArea, this.remarks, this.totalEa = 0, this.totalVol = 0,  List<OrderItem> items = const <OrderItem>[], this.createdBy = '', this.createdByName, this.createdAt, this.submittedAt, this.decidedByName, this.decidedAt, this.reviewComment, this.approversLabel = '', this.updatedAt, this.taxInv = false, this.hasReceipt = false, this.hasPod = false, this.tataFlow = false, this.split = false, this.voucherNo, this.invoiceNo, this.voucherNo2, this.invoiceNo2, this.pay, this.payTotal, this.hasInvoiceFile = false, this.invoiceMode = 'auto',  Map<String, dynamic>? invoiceEdits, this.receipt, this.pod, this.invoiceFile, this.ret, this.can = const OrderCaps(),  List<OrderEvent> events = const <OrderEvent>[],  Map<String, dynamic>? figures}): _items = items,_invoiceEdits = invoiceEdits,_events = events,_figures = figures;
  factory _Order.fromJson(Map<String, dynamic> json) => _$OrderFromJson(json);

@override final  int id;
@override final  String ref;
@override final  String status;
@override@JsonKey() final  String docType;
@override@JsonKey() final  String deliveryStage;
@override final  String? orderDate;
@override final  String? sapCode;
@override final  String? outlet;
@override final  String? zone;
@override final  String? state;
@override final  String? ro;
@override final  String? district;
@override final  String? salesArea;
@override final  String? remarks;
@override@JsonKey() final  int totalEa;
@override@JsonKey() final  int totalVol;
 final  List<OrderItem> _items;
@override@JsonKey() List<OrderItem> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override@JsonKey() final  String createdBy;
@override final  String? createdByName;
@override final  String? createdAt;
@override final  String? submittedAt;
@override final  String? decidedByName;
@override final  String? decidedAt;
@override final  String? reviewComment;
@override@JsonKey() final  String approversLabel;
@override final  String? updatedAt;
@override@JsonKey() final  bool taxInv;
@override@JsonKey() final  bool hasReceipt;
@override@JsonKey() final  bool hasPod;
@override@JsonKey() final  bool tataFlow;
@override@JsonKey() final  bool split;
@override final  String? voucherNo;
@override final  String? invoiceNo;
@override final  String? voucherNo2;
@override final  String? invoiceNo2;
@override final  OrderPay? pay;
@override final  double? payTotal;
@override@JsonKey() final  bool hasInvoiceFile;
@override@JsonKey() final  String invoiceMode;
 final  Map<String, dynamic>? _invoiceEdits;
@override Map<String, dynamic>? get invoiceEdits {
  final value = _invoiceEdits;
  if (value == null) return null;
  if (_invoiceEdits is EqualUnmodifiableMapView) return _invoiceEdits;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}

@override final  OrderFile? receipt;
@override final  OrderFile? pod;
@override final  OrderFile? invoiceFile;
@override final  OrderReturn? ret;
@override@JsonKey() final  OrderCaps can;
 final  List<OrderEvent> _events;
@override@JsonKey() List<OrderEvent> get events {
  if (_events is EqualUnmodifiableListView) return _events;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_events);
}

/// only from "get" with figures=1: the lines as the order page and the review show them (rates, amounts, FOC notes: display texts from the server)
 final  Map<String, dynamic>? _figures;
/// only from "get" with figures=1: the lines as the order page and the review show them (rates, amounts, FOC notes: display texts from the server)
@override Map<String, dynamic>? get figures {
  final value = _figures;
  if (value == null) return null;
  if (_figures is EqualUnmodifiableMapView) return _figures;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableMapView(value);
}


/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrderCopyWith<_Order> get copyWith => __$OrderCopyWithImpl<_Order>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OrderToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _Order&&(identical(other.id, id) || other.id == id)&&(identical(other.ref, ref) || other.ref == ref)&&(identical(other.status, status) || other.status == status)&&(identical(other.docType, docType) || other.docType == docType)&&(identical(other.deliveryStage, deliveryStage) || other.deliveryStage == deliveryStage)&&(identical(other.orderDate, orderDate) || other.orderDate == orderDate)&&(identical(other.sapCode, sapCode) || other.sapCode == sapCode)&&(identical(other.outlet, outlet) || other.outlet == outlet)&&(identical(other.zone, zone) || other.zone == zone)&&(identical(other.state, state) || other.state == state)&&(identical(other.ro, ro) || other.ro == ro)&&(identical(other.district, district) || other.district == district)&&(identical(other.salesArea, salesArea) || other.salesArea == salesArea)&&(identical(other.remarks, remarks) || other.remarks == remarks)&&(identical(other.totalEa, totalEa) || other.totalEa == totalEa)&&(identical(other.totalVol, totalVol) || other.totalVol == totalVol)&&const DeepCollectionEquality().equals(other.items, _items)&&(identical(other.createdBy, createdBy) || other.createdBy == createdBy)&&(identical(other.createdByName, createdByName) || other.createdByName == createdByName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.submittedAt, submittedAt) || other.submittedAt == submittedAt)&&(identical(other.decidedByName, decidedByName) || other.decidedByName == decidedByName)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt)&&(identical(other.reviewComment, reviewComment) || other.reviewComment == reviewComment)&&(identical(other.approversLabel, approversLabel) || other.approversLabel == approversLabel)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&(identical(other.taxInv, taxInv) || other.taxInv == taxInv)&&(identical(other.hasReceipt, hasReceipt) || other.hasReceipt == hasReceipt)&&(identical(other.hasPod, hasPod) || other.hasPod == hasPod)&&(identical(other.tataFlow, tataFlow) || other.tataFlow == tataFlow)&&(identical(other.split, split) || other.split == split)&&(identical(other.voucherNo, voucherNo) || other.voucherNo == voucherNo)&&(identical(other.invoiceNo, invoiceNo) || other.invoiceNo == invoiceNo)&&(identical(other.voucherNo2, voucherNo2) || other.voucherNo2 == voucherNo2)&&(identical(other.invoiceNo2, invoiceNo2) || other.invoiceNo2 == invoiceNo2)&&(identical(other.pay, pay) || other.pay == pay)&&(identical(other.payTotal, payTotal) || other.payTotal == payTotal)&&(identical(other.hasInvoiceFile, hasInvoiceFile) || other.hasInvoiceFile == hasInvoiceFile)&&(identical(other.invoiceMode, invoiceMode) || other.invoiceMode == invoiceMode)&&const DeepCollectionEquality().equals(other.invoiceEdits, _invoiceEdits)&&(identical(other.receipt, receipt) || other.receipt == receipt)&&(identical(other.pod, pod) || other.pod == pod)&&(identical(other.invoiceFile, invoiceFile) || other.invoiceFile == invoiceFile)&&(identical(other.ret, ret) || other.ret == ret)&&(identical(other.can, can) || other.can == can)&&const DeepCollectionEquality().equals(other.events, _events)&&const DeepCollectionEquality().equals(other.figures, _figures));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hashAll([runtimeType,id,ref,status,docType,deliveryStage,orderDate,sapCode,outlet,zone,state,ro,district,salesArea,remarks,totalEa,totalVol,const DeepCollectionEquality().hash(_items),createdBy,createdByName,createdAt,submittedAt,decidedByName,decidedAt,reviewComment,approversLabel,updatedAt,taxInv,hasReceipt,hasPod,tataFlow,split,voucherNo,invoiceNo,voucherNo2,invoiceNo2,pay,payTotal,hasInvoiceFile,invoiceMode,const DeepCollectionEquality().hash(_invoiceEdits),receipt,pod,invoiceFile,ret,can,const DeepCollectionEquality().hash(_events),const DeepCollectionEquality().hash(_figures)]);
}

@override
String toString() {
    return 'Order(id: $id, ref: $ref, status: $status, docType: $docType, deliveryStage: $deliveryStage, orderDate: $orderDate, sapCode: $sapCode, outlet: $outlet, zone: $zone, state: $state, ro: $ro, district: $district, salesArea: $salesArea, remarks: $remarks, totalEa: $totalEa, totalVol: $totalVol, items: $items, createdBy: $createdBy, createdByName: $createdByName, createdAt: $createdAt, submittedAt: $submittedAt, decidedByName: $decidedByName, decidedAt: $decidedAt, reviewComment: $reviewComment, approversLabel: $approversLabel, updatedAt: $updatedAt, taxInv: $taxInv, hasReceipt: $hasReceipt, hasPod: $hasPod, tataFlow: $tataFlow, split: $split, voucherNo: $voucherNo, invoiceNo: $invoiceNo, voucherNo2: $voucherNo2, invoiceNo2: $invoiceNo2, pay: $pay, payTotal: $payTotal, hasInvoiceFile: $hasInvoiceFile, invoiceMode: $invoiceMode, invoiceEdits: $invoiceEdits, receipt: $receipt, pod: $pod, invoiceFile: $invoiceFile, ret: $ret, can: $can, events: $events, figures: $figures)';
}


}

/// @nodoc
abstract mixin class _$OrderCopyWith<$Res> implements $OrderCopyWith<$Res> {
  factory _$OrderCopyWith(_Order value, $Res Function(_Order) _then) = __$OrderCopyWithImpl;
@override @useResult
$Res call({
 int id, String ref, String status, String docType, String deliveryStage, String? orderDate, String? sapCode, String? outlet, String? zone, String? state, String? ro, String? district, String? salesArea, String? remarks, int totalEa, int totalVol, List<OrderItem> items, String createdBy, String? createdByName, String? createdAt, String? submittedAt, String? decidedByName, String? decidedAt, String? reviewComment, String approversLabel, String? updatedAt, bool taxInv, bool hasReceipt, bool hasPod, bool tataFlow, bool split, String? voucherNo, String? invoiceNo, String? voucherNo2, String? invoiceNo2, OrderPay? pay, double? payTotal, bool hasInvoiceFile, String invoiceMode, Map<String, dynamic>? invoiceEdits, OrderFile? receipt, OrderFile? pod, OrderFile? invoiceFile, OrderReturn? ret, OrderCaps can, List<OrderEvent> events, Map<String, dynamic>? figures
});


@override $OrderPayCopyWith<$Res>? get pay;@override $OrderFileCopyWith<$Res>? get receipt;@override $OrderFileCopyWith<$Res>? get pod;@override $OrderFileCopyWith<$Res>? get invoiceFile;@override $OrderReturnCopyWith<$Res>? get ret;@override $OrderCapsCopyWith<$Res> get can;

}
/// @nodoc
class __$OrderCopyWithImpl<$Res>
    implements _$OrderCopyWith<$Res> {
  __$OrderCopyWithImpl(this._self, this._then);

  final _Order _self;
  final $Res Function(_Order) _then;

/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? ref = null,Object? status = null,Object? docType = null,Object? deliveryStage = null,Object? orderDate = freezed,Object? sapCode = freezed,Object? outlet = freezed,Object? zone = freezed,Object? state = freezed,Object? ro = freezed,Object? district = freezed,Object? salesArea = freezed,Object? remarks = freezed,Object? totalEa = null,Object? totalVol = null,Object? items = null,Object? createdBy = null,Object? createdByName = freezed,Object? createdAt = freezed,Object? submittedAt = freezed,Object? decidedByName = freezed,Object? decidedAt = freezed,Object? reviewComment = freezed,Object? approversLabel = null,Object? updatedAt = freezed,Object? taxInv = null,Object? hasReceipt = null,Object? hasPod = null,Object? tataFlow = null,Object? split = null,Object? voucherNo = freezed,Object? invoiceNo = freezed,Object? voucherNo2 = freezed,Object? invoiceNo2 = freezed,Object? pay = freezed,Object? payTotal = freezed,Object? hasInvoiceFile = null,Object? invoiceMode = null,Object? invoiceEdits = freezed,Object? receipt = freezed,Object? pod = freezed,Object? invoiceFile = freezed,Object? ret = freezed,Object? can = null,Object? events = null,Object? figures = freezed,}) {
  return _then(_Order(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,ref: null == ref ? _self.ref : ref // ignore: cast_nullable_to_non_nullable
as String,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,docType: null == docType ? _self.docType : docType // ignore: cast_nullable_to_non_nullable
as String,deliveryStage: null == deliveryStage ? _self.deliveryStage : deliveryStage // ignore: cast_nullable_to_non_nullable
as String,orderDate: freezed == orderDate ? _self.orderDate : orderDate // ignore: cast_nullable_to_non_nullable
as String?,sapCode: freezed == sapCode ? _self.sapCode : sapCode // ignore: cast_nullable_to_non_nullable
as String?,outlet: freezed == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as String?,zone: freezed == zone ? _self.zone : zone // ignore: cast_nullable_to_non_nullable
as String?,state: freezed == state ? _self.state : state // ignore: cast_nullable_to_non_nullable
as String?,ro: freezed == ro ? _self.ro : ro // ignore: cast_nullable_to_non_nullable
as String?,district: freezed == district ? _self.district : district // ignore: cast_nullable_to_non_nullable
as String?,salesArea: freezed == salesArea ? _self.salesArea : salesArea // ignore: cast_nullable_to_non_nullable
as String?,remarks: freezed == remarks ? _self.remarks : remarks // ignore: cast_nullable_to_non_nullable
as String?,totalEa: null == totalEa ? _self.totalEa : totalEa // ignore: cast_nullable_to_non_nullable
as int,totalVol: null == totalVol ? _self.totalVol : totalVol // ignore: cast_nullable_to_non_nullable
as int,items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<OrderItem>,createdBy: null == createdBy ? _self.createdBy : createdBy // ignore: cast_nullable_to_non_nullable
as String,createdByName: freezed == createdByName ? _self.createdByName : createdByName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,submittedAt: freezed == submittedAt ? _self.submittedAt : submittedAt // ignore: cast_nullable_to_non_nullable
as String?,decidedByName: freezed == decidedByName ? _self.decidedByName : decidedByName // ignore: cast_nullable_to_non_nullable
as String?,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as String?,reviewComment: freezed == reviewComment ? _self.reviewComment : reviewComment // ignore: cast_nullable_to_non_nullable
as String?,approversLabel: null == approversLabel ? _self.approversLabel : approversLabel // ignore: cast_nullable_to_non_nullable
as String,updatedAt: freezed == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as String?,taxInv: null == taxInv ? _self.taxInv : taxInv // ignore: cast_nullable_to_non_nullable
as bool,hasReceipt: null == hasReceipt ? _self.hasReceipt : hasReceipt // ignore: cast_nullable_to_non_nullable
as bool,hasPod: null == hasPod ? _self.hasPod : hasPod // ignore: cast_nullable_to_non_nullable
as bool,tataFlow: null == tataFlow ? _self.tataFlow : tataFlow // ignore: cast_nullable_to_non_nullable
as bool,split: null == split ? _self.split : split // ignore: cast_nullable_to_non_nullable
as bool,voucherNo: freezed == voucherNo ? _self.voucherNo : voucherNo // ignore: cast_nullable_to_non_nullable
as String?,invoiceNo: freezed == invoiceNo ? _self.invoiceNo : invoiceNo // ignore: cast_nullable_to_non_nullable
as String?,voucherNo2: freezed == voucherNo2 ? _self.voucherNo2 : voucherNo2 // ignore: cast_nullable_to_non_nullable
as String?,invoiceNo2: freezed == invoiceNo2 ? _self.invoiceNo2 : invoiceNo2 // ignore: cast_nullable_to_non_nullable
as String?,pay: freezed == pay ? _self.pay : pay // ignore: cast_nullable_to_non_nullable
as OrderPay?,payTotal: freezed == payTotal ? _self.payTotal : payTotal // ignore: cast_nullable_to_non_nullable
as double?,hasInvoiceFile: null == hasInvoiceFile ? _self.hasInvoiceFile : hasInvoiceFile // ignore: cast_nullable_to_non_nullable
as bool,invoiceMode: null == invoiceMode ? _self.invoiceMode : invoiceMode // ignore: cast_nullable_to_non_nullable
as String,invoiceEdits: freezed == invoiceEdits ? _self._invoiceEdits : invoiceEdits // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,receipt: freezed == receipt ? _self.receipt : receipt // ignore: cast_nullable_to_non_nullable
as OrderFile?,pod: freezed == pod ? _self.pod : pod // ignore: cast_nullable_to_non_nullable
as OrderFile?,invoiceFile: freezed == invoiceFile ? _self.invoiceFile : invoiceFile // ignore: cast_nullable_to_non_nullable
as OrderFile?,ret: freezed == ret ? _self.ret : ret // ignore: cast_nullable_to_non_nullable
as OrderReturn?,can: null == can ? _self.can : can // ignore: cast_nullable_to_non_nullable
as OrderCaps,events: null == events ? _self._events : events // ignore: cast_nullable_to_non_nullable
as List<OrderEvent>,figures: freezed == figures ? _self._figures : figures // ignore: cast_nullable_to_non_nullable
as Map<String, dynamic>?,
  ));
}

/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderPayCopyWith<$Res>? get pay {
    if (_self.pay == null) {
    return null;
  }

  return $OrderPayCopyWith<$Res>(_self.pay!, (value) {
    return _then(_self.copyWith(pay: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderFileCopyWith<$Res>? get receipt {
    if (_self.receipt == null) {
    return null;
  }

  return $OrderFileCopyWith<$Res>(_self.receipt!, (value) {
    return _then(_self.copyWith(receipt: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderFileCopyWith<$Res>? get pod {
    if (_self.pod == null) {
    return null;
  }

  return $OrderFileCopyWith<$Res>(_self.pod!, (value) {
    return _then(_self.copyWith(pod: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderFileCopyWith<$Res>? get invoiceFile {
    if (_self.invoiceFile == null) {
    return null;
  }

  return $OrderFileCopyWith<$Res>(_self.invoiceFile!, (value) {
    return _then(_self.copyWith(invoiceFile: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderReturnCopyWith<$Res>? get ret {
    if (_self.ret == null) {
    return null;
  }

  return $OrderReturnCopyWith<$Res>(_self.ret!, (value) {
    return _then(_self.copyWith(ret: value));
  });
}/// Create a copy of Order
/// with the given fields replaced by the non-null parameter values.
@override
@pragma('vm:prefer-inline')
$OrderCapsCopyWith<$Res> get can {
  
  return $OrderCapsCopyWith<$Res>(_self.can, (value) {
    return _then(_self.copyWith(can: value));
  });
}
}


/// @nodoc
mixin _$OrderCaps {

 bool get edit; bool get correct; bool get submit; bool get delete; bool get decide; bool get payConfirm; bool get payReject; bool get payProceed; bool get payBalance; bool get uploadReceipt; bool get uploadPod; bool get uploadInvoice; bool get returnRequest;/// the documents orders.php doc_pdf makes for this user (the web's Sales Order / Tax Invoice buttons)
 bool get salesOrder; bool get taxInvoice;/// the generated Tax Invoice may be corrected (the web's "Edit invoice")
 bool get editInvoice;
/// Create a copy of OrderCaps
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrderCapsCopyWith<OrderCaps> get copyWith => _$OrderCapsCopyWithImpl<OrderCaps>(this as OrderCaps, _$identity);

  /// Serializes this OrderCaps to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as OrderCaps;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OrderCaps&&(identical(other.edit, _this.edit) || other.edit == _this.edit)&&(identical(other.correct, _this.correct) || other.correct == _this.correct)&&(identical(other.submit, _this.submit) || other.submit == _this.submit)&&(identical(other.delete, _this.delete) || other.delete == _this.delete)&&(identical(other.decide, _this.decide) || other.decide == _this.decide)&&(identical(other.payConfirm, _this.payConfirm) || other.payConfirm == _this.payConfirm)&&(identical(other.payReject, _this.payReject) || other.payReject == _this.payReject)&&(identical(other.payProceed, _this.payProceed) || other.payProceed == _this.payProceed)&&(identical(other.payBalance, _this.payBalance) || other.payBalance == _this.payBalance)&&(identical(other.uploadReceipt, _this.uploadReceipt) || other.uploadReceipt == _this.uploadReceipt)&&(identical(other.uploadPod, _this.uploadPod) || other.uploadPod == _this.uploadPod)&&(identical(other.uploadInvoice, _this.uploadInvoice) || other.uploadInvoice == _this.uploadInvoice)&&(identical(other.returnRequest, _this.returnRequest) || other.returnRequest == _this.returnRequest)&&(identical(other.salesOrder, _this.salesOrder) || other.salesOrder == _this.salesOrder)&&(identical(other.taxInvoice, _this.taxInvoice) || other.taxInvoice == _this.taxInvoice)&&(identical(other.editInvoice, _this.editInvoice) || other.editInvoice == _this.editInvoice));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OrderCaps;
  return Object.hash(runtimeType,_this.edit,_this.correct,_this.submit,_this.delete,_this.decide,_this.payConfirm,_this.payReject,_this.payProceed,_this.payBalance,_this.uploadReceipt,_this.uploadPod,_this.uploadInvoice,_this.returnRequest,_this.salesOrder,_this.taxInvoice,_this.editInvoice);
}

@override
String toString() {
  final _this = this as OrderCaps;
  return 'OrderCaps(edit: ${_this.edit}, correct: ${_this.correct}, submit: ${_this.submit}, delete: ${_this.delete}, decide: ${_this.decide}, payConfirm: ${_this.payConfirm}, payReject: ${_this.payReject}, payProceed: ${_this.payProceed}, payBalance: ${_this.payBalance}, uploadReceipt: ${_this.uploadReceipt}, uploadPod: ${_this.uploadPod}, uploadInvoice: ${_this.uploadInvoice}, returnRequest: ${_this.returnRequest}, salesOrder: ${_this.salesOrder}, taxInvoice: ${_this.taxInvoice}, editInvoice: ${_this.editInvoice})';
}


}

/// @nodoc
abstract mixin class $OrderCapsCopyWith<$Res>  {
  factory $OrderCapsCopyWith(OrderCaps value, $Res Function(OrderCaps) _then) = _$OrderCapsCopyWithImpl;
@useResult
$Res call({
 bool edit, bool correct, bool submit, bool delete, bool decide, bool payConfirm, bool payReject, bool payProceed, bool payBalance, bool uploadReceipt, bool uploadPod, bool uploadInvoice, bool returnRequest, bool salesOrder, bool taxInvoice, bool editInvoice
});




}
/// @nodoc
class _$OrderCapsCopyWithImpl<$Res>
    implements $OrderCapsCopyWith<$Res> {
  _$OrderCapsCopyWithImpl(this._self, this._then);

  final OrderCaps _self;
  final $Res Function(OrderCaps) _then;

/// Create a copy of OrderCaps
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? edit = null,Object? correct = null,Object? submit = null,Object? delete = null,Object? decide = null,Object? payConfirm = null,Object? payReject = null,Object? payProceed = null,Object? payBalance = null,Object? uploadReceipt = null,Object? uploadPod = null,Object? uploadInvoice = null,Object? returnRequest = null,Object? salesOrder = null,Object? taxInvoice = null,Object? editInvoice = null,}) {
  return _then(OrderCaps(
edit: null == edit ? _self.edit : edit // ignore: cast_nullable_to_non_nullable
as bool,correct: null == correct ? _self.correct : correct // ignore: cast_nullable_to_non_nullable
as bool,submit: null == submit ? _self.submit : submit // ignore: cast_nullable_to_non_nullable
as bool,delete: null == delete ? _self.delete : delete // ignore: cast_nullable_to_non_nullable
as bool,decide: null == decide ? _self.decide : decide // ignore: cast_nullable_to_non_nullable
as bool,payConfirm: null == payConfirm ? _self.payConfirm : payConfirm // ignore: cast_nullable_to_non_nullable
as bool,payReject: null == payReject ? _self.payReject : payReject // ignore: cast_nullable_to_non_nullable
as bool,payProceed: null == payProceed ? _self.payProceed : payProceed // ignore: cast_nullable_to_non_nullable
as bool,payBalance: null == payBalance ? _self.payBalance : payBalance // ignore: cast_nullable_to_non_nullable
as bool,uploadReceipt: null == uploadReceipt ? _self.uploadReceipt : uploadReceipt // ignore: cast_nullable_to_non_nullable
as bool,uploadPod: null == uploadPod ? _self.uploadPod : uploadPod // ignore: cast_nullable_to_non_nullable
as bool,uploadInvoice: null == uploadInvoice ? _self.uploadInvoice : uploadInvoice // ignore: cast_nullable_to_non_nullable
as bool,returnRequest: null == returnRequest ? _self.returnRequest : returnRequest // ignore: cast_nullable_to_non_nullable
as bool,salesOrder: null == salesOrder ? _self.salesOrder : salesOrder // ignore: cast_nullable_to_non_nullable
as bool,taxInvoice: null == taxInvoice ? _self.taxInvoice : taxInvoice // ignore: cast_nullable_to_non_nullable
as bool,editInvoice: null == editInvoice ? _self.editInvoice : editInvoice // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [OrderCaps].
extension OrderCapsPatterns on OrderCaps {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OrderCaps value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OrderCaps() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OrderCaps value)  $default,){
final _that = this;
switch (_that) {
case _OrderCaps():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OrderCaps value)?  $default,){
final _that = this;
switch (_that) {
case _OrderCaps() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( bool edit,  bool correct,  bool submit,  bool delete,  bool decide,  bool payConfirm,  bool payReject,  bool payProceed,  bool payBalance,  bool uploadReceipt,  bool uploadPod,  bool uploadInvoice,  bool returnRequest,  bool salesOrder,  bool taxInvoice,  bool editInvoice)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OrderCaps() when $default != null:
return $default(_that.edit,_that.correct,_that.submit,_that.delete,_that.decide,_that.payConfirm,_that.payReject,_that.payProceed,_that.payBalance,_that.uploadReceipt,_that.uploadPod,_that.uploadInvoice,_that.returnRequest,_that.salesOrder,_that.taxInvoice,_that.editInvoice);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( bool edit,  bool correct,  bool submit,  bool delete,  bool decide,  bool payConfirm,  bool payReject,  bool payProceed,  bool payBalance,  bool uploadReceipt,  bool uploadPod,  bool uploadInvoice,  bool returnRequest,  bool salesOrder,  bool taxInvoice,  bool editInvoice)  $default,) {final _that = this;
switch (_that) {
case _OrderCaps():
return $default(_that.edit,_that.correct,_that.submit,_that.delete,_that.decide,_that.payConfirm,_that.payReject,_that.payProceed,_that.payBalance,_that.uploadReceipt,_that.uploadPod,_that.uploadInvoice,_that.returnRequest,_that.salesOrder,_that.taxInvoice,_that.editInvoice);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( bool edit,  bool correct,  bool submit,  bool delete,  bool decide,  bool payConfirm,  bool payReject,  bool payProceed,  bool payBalance,  bool uploadReceipt,  bool uploadPod,  bool uploadInvoice,  bool returnRequest,  bool salesOrder,  bool taxInvoice,  bool editInvoice)?  $default,) {final _that = this;
switch (_that) {
case _OrderCaps() when $default != null:
return $default(_that.edit,_that.correct,_that.submit,_that.delete,_that.decide,_that.payConfirm,_that.payReject,_that.payProceed,_that.payBalance,_that.uploadReceipt,_that.uploadPod,_that.uploadInvoice,_that.returnRequest,_that.salesOrder,_that.taxInvoice,_that.editInvoice);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OrderCaps implements OrderCaps {
  const _OrderCaps({this.edit = false, this.correct = false, this.submit = false, this.delete = false, this.decide = false, this.payConfirm = false, this.payReject = false, this.payProceed = false, this.payBalance = false, this.uploadReceipt = false, this.uploadPod = false, this.uploadInvoice = false, this.returnRequest = false, this.salesOrder = false, this.taxInvoice = false, this.editInvoice = false});
  factory _OrderCaps.fromJson(Map<String, dynamic> json) => _$OrderCapsFromJson(json);

@override@JsonKey() final  bool edit;
@override@JsonKey() final  bool correct;
@override@JsonKey() final  bool submit;
@override@JsonKey() final  bool delete;
@override@JsonKey() final  bool decide;
@override@JsonKey() final  bool payConfirm;
@override@JsonKey() final  bool payReject;
@override@JsonKey() final  bool payProceed;
@override@JsonKey() final  bool payBalance;
@override@JsonKey() final  bool uploadReceipt;
@override@JsonKey() final  bool uploadPod;
@override@JsonKey() final  bool uploadInvoice;
@override@JsonKey() final  bool returnRequest;
/// the documents orders.php doc_pdf makes for this user (the web's Sales Order / Tax Invoice buttons)
@override@JsonKey() final  bool salesOrder;
@override@JsonKey() final  bool taxInvoice;
/// the generated Tax Invoice may be corrected (the web's "Edit invoice")
@override@JsonKey() final  bool editInvoice;

/// Create a copy of OrderCaps
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrderCapsCopyWith<_OrderCaps> get copyWith => __$OrderCapsCopyWithImpl<_OrderCaps>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OrderCapsToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OrderCaps&&(identical(other.edit, edit) || other.edit == edit)&&(identical(other.correct, correct) || other.correct == correct)&&(identical(other.submit, submit) || other.submit == submit)&&(identical(other.delete, delete) || other.delete == delete)&&(identical(other.decide, decide) || other.decide == decide)&&(identical(other.payConfirm, payConfirm) || other.payConfirm == payConfirm)&&(identical(other.payReject, payReject) || other.payReject == payReject)&&(identical(other.payProceed, payProceed) || other.payProceed == payProceed)&&(identical(other.payBalance, payBalance) || other.payBalance == payBalance)&&(identical(other.uploadReceipt, uploadReceipt) || other.uploadReceipt == uploadReceipt)&&(identical(other.uploadPod, uploadPod) || other.uploadPod == uploadPod)&&(identical(other.uploadInvoice, uploadInvoice) || other.uploadInvoice == uploadInvoice)&&(identical(other.returnRequest, returnRequest) || other.returnRequest == returnRequest)&&(identical(other.salesOrder, salesOrder) || other.salesOrder == salesOrder)&&(identical(other.taxInvoice, taxInvoice) || other.taxInvoice == taxInvoice)&&(identical(other.editInvoice, editInvoice) || other.editInvoice == editInvoice));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,edit,correct,submit,delete,decide,payConfirm,payReject,payProceed,payBalance,uploadReceipt,uploadPod,uploadInvoice,returnRequest,salesOrder,taxInvoice,editInvoice);
}

@override
String toString() {
    return 'OrderCaps(edit: $edit, correct: $correct, submit: $submit, delete: $delete, decide: $decide, payConfirm: $payConfirm, payReject: $payReject, payProceed: $payProceed, payBalance: $payBalance, uploadReceipt: $uploadReceipt, uploadPod: $uploadPod, uploadInvoice: $uploadInvoice, returnRequest: $returnRequest, salesOrder: $salesOrder, taxInvoice: $taxInvoice, editInvoice: $editInvoice)';
}


}

/// @nodoc
abstract mixin class _$OrderCapsCopyWith<$Res> implements $OrderCapsCopyWith<$Res> {
  factory _$OrderCapsCopyWith(_OrderCaps value, $Res Function(_OrderCaps) _then) = __$OrderCapsCopyWithImpl;
@override @useResult
$Res call({
 bool edit, bool correct, bool submit, bool delete, bool decide, bool payConfirm, bool payReject, bool payProceed, bool payBalance, bool uploadReceipt, bool uploadPod, bool uploadInvoice, bool returnRequest, bool salesOrder, bool taxInvoice, bool editInvoice
});




}
/// @nodoc
class __$OrderCapsCopyWithImpl<$Res>
    implements _$OrderCapsCopyWith<$Res> {
  __$OrderCapsCopyWithImpl(this._self, this._then);

  final _OrderCaps _self;
  final $Res Function(_OrderCaps) _then;

/// Create a copy of OrderCaps
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? edit = null,Object? correct = null,Object? submit = null,Object? delete = null,Object? decide = null,Object? payConfirm = null,Object? payReject = null,Object? payProceed = null,Object? payBalance = null,Object? uploadReceipt = null,Object? uploadPod = null,Object? uploadInvoice = null,Object? returnRequest = null,Object? salesOrder = null,Object? taxInvoice = null,Object? editInvoice = null,}) {
  return _then(_OrderCaps(
edit: null == edit ? _self.edit : edit // ignore: cast_nullable_to_non_nullable
as bool,correct: null == correct ? _self.correct : correct // ignore: cast_nullable_to_non_nullable
as bool,submit: null == submit ? _self.submit : submit // ignore: cast_nullable_to_non_nullable
as bool,delete: null == delete ? _self.delete : delete // ignore: cast_nullable_to_non_nullable
as bool,decide: null == decide ? _self.decide : decide // ignore: cast_nullable_to_non_nullable
as bool,payConfirm: null == payConfirm ? _self.payConfirm : payConfirm // ignore: cast_nullable_to_non_nullable
as bool,payReject: null == payReject ? _self.payReject : payReject // ignore: cast_nullable_to_non_nullable
as bool,payProceed: null == payProceed ? _self.payProceed : payProceed // ignore: cast_nullable_to_non_nullable
as bool,payBalance: null == payBalance ? _self.payBalance : payBalance // ignore: cast_nullable_to_non_nullable
as bool,uploadReceipt: null == uploadReceipt ? _self.uploadReceipt : uploadReceipt // ignore: cast_nullable_to_non_nullable
as bool,uploadPod: null == uploadPod ? _self.uploadPod : uploadPod // ignore: cast_nullable_to_non_nullable
as bool,uploadInvoice: null == uploadInvoice ? _self.uploadInvoice : uploadInvoice // ignore: cast_nullable_to_non_nullable
as bool,returnRequest: null == returnRequest ? _self.returnRequest : returnRequest // ignore: cast_nullable_to_non_nullable
as bool,salesOrder: null == salesOrder ? _self.salesOrder : salesOrder // ignore: cast_nullable_to_non_nullable
as bool,taxInvoice: null == taxInvoice ? _self.taxInvoice : taxInvoice // ignore: cast_nullable_to_non_nullable
as bool,editInvoice: null == editInvoice ? _self.editInvoice : editInvoice // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$OrderFile {

 String get name; int get size; String get mime; String? get uploadedByName; String? get createdAt;
/// Create a copy of OrderFile
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrderFileCopyWith<OrderFile> get copyWith => _$OrderFileCopyWithImpl<OrderFile>(this as OrderFile, _$identity);

  /// Serializes this OrderFile to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as OrderFile;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OrderFile&&(identical(other.name, _this.name) || other.name == _this.name)&&(identical(other.size, _this.size) || other.size == _this.size)&&(identical(other.mime, _this.mime) || other.mime == _this.mime)&&(identical(other.uploadedByName, _this.uploadedByName) || other.uploadedByName == _this.uploadedByName)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OrderFile;
  return Object.hash(runtimeType,_this.name,_this.size,_this.mime,_this.uploadedByName,_this.createdAt);
}

@override
String toString() {
  final _this = this as OrderFile;
  return 'OrderFile(name: ${_this.name}, size: ${_this.size}, mime: ${_this.mime}, uploadedByName: ${_this.uploadedByName}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $OrderFileCopyWith<$Res>  {
  factory $OrderFileCopyWith(OrderFile value, $Res Function(OrderFile) _then) = _$OrderFileCopyWithImpl;
@useResult
$Res call({
 String name, int size, String mime, String? uploadedByName, String? createdAt
});




}
/// @nodoc
class _$OrderFileCopyWithImpl<$Res>
    implements $OrderFileCopyWith<$Res> {
  _$OrderFileCopyWithImpl(this._self, this._then);

  final OrderFile _self;
  final $Res Function(OrderFile) _then;

/// Create a copy of OrderFile
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? name = null,Object? size = null,Object? mime = null,Object? uploadedByName = freezed,Object? createdAt = freezed,}) {
  return _then(OrderFile(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as int,mime: null == mime ? _self.mime : mime // ignore: cast_nullable_to_non_nullable
as String,uploadedByName: freezed == uploadedByName ? _self.uploadedByName : uploadedByName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}

}


/// Adds pattern-matching-related methods to [OrderFile].
extension OrderFilePatterns on OrderFile {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OrderFile value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OrderFile() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OrderFile value)  $default,){
final _that = this;
switch (_that) {
case _OrderFile():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OrderFile value)?  $default,){
final _that = this;
switch (_that) {
case _OrderFile() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String name,  int size,  String mime,  String? uploadedByName,  String? createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OrderFile() when $default != null:
return $default(_that.name,_that.size,_that.mime,_that.uploadedByName,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String name,  int size,  String mime,  String? uploadedByName,  String? createdAt)  $default,) {final _that = this;
switch (_that) {
case _OrderFile():
return $default(_that.name,_that.size,_that.mime,_that.uploadedByName,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String name,  int size,  String mime,  String? uploadedByName,  String? createdAt)?  $default,) {final _that = this;
switch (_that) {
case _OrderFile() when $default != null:
return $default(_that.name,_that.size,_that.mime,_that.uploadedByName,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OrderFile implements OrderFile {
  const _OrderFile({required this.name, this.size = 0, this.mime = '', this.uploadedByName, this.createdAt});
  factory _OrderFile.fromJson(Map<String, dynamic> json) => _$OrderFileFromJson(json);

@override final  String name;
@override@JsonKey() final  int size;
@override@JsonKey() final  String mime;
@override final  String? uploadedByName;
@override final  String? createdAt;

/// Create a copy of OrderFile
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrderFileCopyWith<_OrderFile> get copyWith => __$OrderFileCopyWithImpl<_OrderFile>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OrderFileToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OrderFile&&(identical(other.name, name) || other.name == name)&&(identical(other.size, size) || other.size == size)&&(identical(other.mime, mime) || other.mime == mime)&&(identical(other.uploadedByName, uploadedByName) || other.uploadedByName == uploadedByName)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,name,size,mime,uploadedByName,createdAt);
}

@override
String toString() {
    return 'OrderFile(name: $name, size: $size, mime: $mime, uploadedByName: $uploadedByName, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$OrderFileCopyWith<$Res> implements $OrderFileCopyWith<$Res> {
  factory _$OrderFileCopyWith(_OrderFile value, $Res Function(_OrderFile) _then) = __$OrderFileCopyWithImpl;
@override @useResult
$Res call({
 String name, int size, String mime, String? uploadedByName, String? createdAt
});




}
/// @nodoc
class __$OrderFileCopyWithImpl<$Res>
    implements _$OrderFileCopyWith<$Res> {
  __$OrderFileCopyWithImpl(this._self, this._then);

  final _OrderFile _self;
  final $Res Function(_OrderFile) _then;

/// Create a copy of OrderFile
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? name = null,Object? size = null,Object? mime = null,Object? uploadedByName = freezed,Object? createdAt = freezed,}) {
  return _then(_OrderFile(
name: null == name ? _self.name : name // ignore: cast_nullable_to_non_nullable
as String,size: null == size ? _self.size : size // ignore: cast_nullable_to_non_nullable
as int,mime: null == mime ? _self.mime : mime // ignore: cast_nullable_to_non_nullable
as String,uploadedByName: freezed == uploadedByName ? _self.uploadedByName : uploadedByName // ignore: cast_nullable_to_non_nullable
as String?,createdAt: freezed == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String?,
  ));
}


}


/// @nodoc
mixin _$OrderReturn {

 int get id; int get orderId; String get status; String get reason; String get creditNote; String get requestedByName; String? get requestedOrg; String? get requestedAt; String? get decidedByName; String? get decidedAt; String? get decisionComment; String? get ref; String? get outlet; String? get roCode; String? get orderDate; int get totalEa; int get totalVol; bool get canDecide;
/// Create a copy of OrderReturn
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrderReturnCopyWith<OrderReturn> get copyWith => _$OrderReturnCopyWithImpl<OrderReturn>(this as OrderReturn, _$identity);

  /// Serializes this OrderReturn to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as OrderReturn;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OrderReturn&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.orderId, _this.orderId) || other.orderId == _this.orderId)&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&(identical(other.creditNote, _this.creditNote) || other.creditNote == _this.creditNote)&&(identical(other.requestedByName, _this.requestedByName) || other.requestedByName == _this.requestedByName)&&(identical(other.requestedOrg, _this.requestedOrg) || other.requestedOrg == _this.requestedOrg)&&(identical(other.requestedAt, _this.requestedAt) || other.requestedAt == _this.requestedAt)&&(identical(other.decidedByName, _this.decidedByName) || other.decidedByName == _this.decidedByName)&&(identical(other.decidedAt, _this.decidedAt) || other.decidedAt == _this.decidedAt)&&(identical(other.decisionComment, _this.decisionComment) || other.decisionComment == _this.decisionComment)&&(identical(other.ref, _this.ref) || other.ref == _this.ref)&&(identical(other.outlet, _this.outlet) || other.outlet == _this.outlet)&&(identical(other.roCode, _this.roCode) || other.roCode == _this.roCode)&&(identical(other.orderDate, _this.orderDate) || other.orderDate == _this.orderDate)&&(identical(other.totalEa, _this.totalEa) || other.totalEa == _this.totalEa)&&(identical(other.totalVol, _this.totalVol) || other.totalVol == _this.totalVol)&&(identical(other.canDecide, _this.canDecide) || other.canDecide == _this.canDecide));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OrderReturn;
  return Object.hash(runtimeType,_this.id,_this.orderId,_this.status,_this.reason,_this.creditNote,_this.requestedByName,_this.requestedOrg,_this.requestedAt,_this.decidedByName,_this.decidedAt,_this.decisionComment,_this.ref,_this.outlet,_this.roCode,_this.orderDate,_this.totalEa,_this.totalVol,_this.canDecide);
}

@override
String toString() {
  final _this = this as OrderReturn;
  return 'OrderReturn(id: ${_this.id}, orderId: ${_this.orderId}, status: ${_this.status}, reason: ${_this.reason}, creditNote: ${_this.creditNote}, requestedByName: ${_this.requestedByName}, requestedOrg: ${_this.requestedOrg}, requestedAt: ${_this.requestedAt}, decidedByName: ${_this.decidedByName}, decidedAt: ${_this.decidedAt}, decisionComment: ${_this.decisionComment}, ref: ${_this.ref}, outlet: ${_this.outlet}, roCode: ${_this.roCode}, orderDate: ${_this.orderDate}, totalEa: ${_this.totalEa}, totalVol: ${_this.totalVol}, canDecide: ${_this.canDecide})';
}


}

/// @nodoc
abstract mixin class $OrderReturnCopyWith<$Res>  {
  factory $OrderReturnCopyWith(OrderReturn value, $Res Function(OrderReturn) _then) = _$OrderReturnCopyWithImpl;
@useResult
$Res call({
 int id, int orderId, String status, String reason, String creditNote, String requestedByName, String? requestedOrg, String? requestedAt, String? decidedByName, String? decidedAt, String? decisionComment, String? ref, String? outlet, String? roCode, String? orderDate, int totalEa, int totalVol, bool canDecide
});




}
/// @nodoc
class _$OrderReturnCopyWithImpl<$Res>
    implements $OrderReturnCopyWith<$Res> {
  _$OrderReturnCopyWithImpl(this._self, this._then);

  final OrderReturn _self;
  final $Res Function(OrderReturn) _then;

/// Create a copy of OrderReturn
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? orderId = null,Object? status = null,Object? reason = null,Object? creditNote = null,Object? requestedByName = null,Object? requestedOrg = freezed,Object? requestedAt = freezed,Object? decidedByName = freezed,Object? decidedAt = freezed,Object? decisionComment = freezed,Object? ref = freezed,Object? outlet = freezed,Object? roCode = freezed,Object? orderDate = freezed,Object? totalEa = null,Object? totalVol = null,Object? canDecide = null,}) {
  return _then(OrderReturn(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,orderId: null == orderId ? _self.orderId : orderId // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,creditNote: null == creditNote ? _self.creditNote : creditNote // ignore: cast_nullable_to_non_nullable
as String,requestedByName: null == requestedByName ? _self.requestedByName : requestedByName // ignore: cast_nullable_to_non_nullable
as String,requestedOrg: freezed == requestedOrg ? _self.requestedOrg : requestedOrg // ignore: cast_nullable_to_non_nullable
as String?,requestedAt: freezed == requestedAt ? _self.requestedAt : requestedAt // ignore: cast_nullable_to_non_nullable
as String?,decidedByName: freezed == decidedByName ? _self.decidedByName : decidedByName // ignore: cast_nullable_to_non_nullable
as String?,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as String?,decisionComment: freezed == decisionComment ? _self.decisionComment : decisionComment // ignore: cast_nullable_to_non_nullable
as String?,ref: freezed == ref ? _self.ref : ref // ignore: cast_nullable_to_non_nullable
as String?,outlet: freezed == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as String?,roCode: freezed == roCode ? _self.roCode : roCode // ignore: cast_nullable_to_non_nullable
as String?,orderDate: freezed == orderDate ? _self.orderDate : orderDate // ignore: cast_nullable_to_non_nullable
as String?,totalEa: null == totalEa ? _self.totalEa : totalEa // ignore: cast_nullable_to_non_nullable
as int,totalVol: null == totalVol ? _self.totalVol : totalVol // ignore: cast_nullable_to_non_nullable
as int,canDecide: null == canDecide ? _self.canDecide : canDecide // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [OrderReturn].
extension OrderReturnPatterns on OrderReturn {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OrderReturn value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OrderReturn() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OrderReturn value)  $default,){
final _that = this;
switch (_that) {
case _OrderReturn():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OrderReturn value)?  $default,){
final _that = this;
switch (_that) {
case _OrderReturn() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( int id,  int orderId,  String status,  String reason,  String creditNote,  String requestedByName,  String? requestedOrg,  String? requestedAt,  String? decidedByName,  String? decidedAt,  String? decisionComment,  String? ref,  String? outlet,  String? roCode,  String? orderDate,  int totalEa,  int totalVol,  bool canDecide)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OrderReturn() when $default != null:
return $default(_that.id,_that.orderId,_that.status,_that.reason,_that.creditNote,_that.requestedByName,_that.requestedOrg,_that.requestedAt,_that.decidedByName,_that.decidedAt,_that.decisionComment,_that.ref,_that.outlet,_that.roCode,_that.orderDate,_that.totalEa,_that.totalVol,_that.canDecide);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( int id,  int orderId,  String status,  String reason,  String creditNote,  String requestedByName,  String? requestedOrg,  String? requestedAt,  String? decidedByName,  String? decidedAt,  String? decisionComment,  String? ref,  String? outlet,  String? roCode,  String? orderDate,  int totalEa,  int totalVol,  bool canDecide)  $default,) {final _that = this;
switch (_that) {
case _OrderReturn():
return $default(_that.id,_that.orderId,_that.status,_that.reason,_that.creditNote,_that.requestedByName,_that.requestedOrg,_that.requestedAt,_that.decidedByName,_that.decidedAt,_that.decisionComment,_that.ref,_that.outlet,_that.roCode,_that.orderDate,_that.totalEa,_that.totalVol,_that.canDecide);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( int id,  int orderId,  String status,  String reason,  String creditNote,  String requestedByName,  String? requestedOrg,  String? requestedAt,  String? decidedByName,  String? decidedAt,  String? decisionComment,  String? ref,  String? outlet,  String? roCode,  String? orderDate,  int totalEa,  int totalVol,  bool canDecide)?  $default,) {final _that = this;
switch (_that) {
case _OrderReturn() when $default != null:
return $default(_that.id,_that.orderId,_that.status,_that.reason,_that.creditNote,_that.requestedByName,_that.requestedOrg,_that.requestedAt,_that.decidedByName,_that.decidedAt,_that.decisionComment,_that.ref,_that.outlet,_that.roCode,_that.orderDate,_that.totalEa,_that.totalVol,_that.canDecide);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OrderReturn implements OrderReturn {
  const _OrderReturn({required this.id, this.orderId = 0, required this.status, this.reason = '', this.creditNote = '', this.requestedByName = '', this.requestedOrg, this.requestedAt, this.decidedByName, this.decidedAt, this.decisionComment, this.ref, this.outlet, this.roCode, this.orderDate, this.totalEa = 0, this.totalVol = 0, this.canDecide = false});
  factory _OrderReturn.fromJson(Map<String, dynamic> json) => _$OrderReturnFromJson(json);

@override final  int id;
@override@JsonKey() final  int orderId;
@override final  String status;
@override@JsonKey() final  String reason;
@override@JsonKey() final  String creditNote;
@override@JsonKey() final  String requestedByName;
@override final  String? requestedOrg;
@override final  String? requestedAt;
@override final  String? decidedByName;
@override final  String? decidedAt;
@override final  String? decisionComment;
@override final  String? ref;
@override final  String? outlet;
@override final  String? roCode;
@override final  String? orderDate;
@override@JsonKey() final  int totalEa;
@override@JsonKey() final  int totalVol;
@override@JsonKey() final  bool canDecide;

/// Create a copy of OrderReturn
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrderReturnCopyWith<_OrderReturn> get copyWith => __$OrderReturnCopyWithImpl<_OrderReturn>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OrderReturnToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OrderReturn&&(identical(other.id, id) || other.id == id)&&(identical(other.orderId, orderId) || other.orderId == orderId)&&(identical(other.status, status) || other.status == status)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.creditNote, creditNote) || other.creditNote == creditNote)&&(identical(other.requestedByName, requestedByName) || other.requestedByName == requestedByName)&&(identical(other.requestedOrg, requestedOrg) || other.requestedOrg == requestedOrg)&&(identical(other.requestedAt, requestedAt) || other.requestedAt == requestedAt)&&(identical(other.decidedByName, decidedByName) || other.decidedByName == decidedByName)&&(identical(other.decidedAt, decidedAt) || other.decidedAt == decidedAt)&&(identical(other.decisionComment, decisionComment) || other.decisionComment == decisionComment)&&(identical(other.ref, ref) || other.ref == ref)&&(identical(other.outlet, outlet) || other.outlet == outlet)&&(identical(other.roCode, roCode) || other.roCode == roCode)&&(identical(other.orderDate, orderDate) || other.orderDate == orderDate)&&(identical(other.totalEa, totalEa) || other.totalEa == totalEa)&&(identical(other.totalVol, totalVol) || other.totalVol == totalVol)&&(identical(other.canDecide, canDecide) || other.canDecide == canDecide));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,id,orderId,status,reason,creditNote,requestedByName,requestedOrg,requestedAt,decidedByName,decidedAt,decisionComment,ref,outlet,roCode,orderDate,totalEa,totalVol,canDecide);
}

@override
String toString() {
    return 'OrderReturn(id: $id, orderId: $orderId, status: $status, reason: $reason, creditNote: $creditNote, requestedByName: $requestedByName, requestedOrg: $requestedOrg, requestedAt: $requestedAt, decidedByName: $decidedByName, decidedAt: $decidedAt, decisionComment: $decisionComment, ref: $ref, outlet: $outlet, roCode: $roCode, orderDate: $orderDate, totalEa: $totalEa, totalVol: $totalVol, canDecide: $canDecide)';
}


}

/// @nodoc
abstract mixin class _$OrderReturnCopyWith<$Res> implements $OrderReturnCopyWith<$Res> {
  factory _$OrderReturnCopyWith(_OrderReturn value, $Res Function(_OrderReturn) _then) = __$OrderReturnCopyWithImpl;
@override @useResult
$Res call({
 int id, int orderId, String status, String reason, String creditNote, String requestedByName, String? requestedOrg, String? requestedAt, String? decidedByName, String? decidedAt, String? decisionComment, String? ref, String? outlet, String? roCode, String? orderDate, int totalEa, int totalVol, bool canDecide
});




}
/// @nodoc
class __$OrderReturnCopyWithImpl<$Res>
    implements _$OrderReturnCopyWith<$Res> {
  __$OrderReturnCopyWithImpl(this._self, this._then);

  final _OrderReturn _self;
  final $Res Function(_OrderReturn) _then;

/// Create a copy of OrderReturn
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? orderId = null,Object? status = null,Object? reason = null,Object? creditNote = null,Object? requestedByName = null,Object? requestedOrg = freezed,Object? requestedAt = freezed,Object? decidedByName = freezed,Object? decidedAt = freezed,Object? decisionComment = freezed,Object? ref = freezed,Object? outlet = freezed,Object? roCode = freezed,Object? orderDate = freezed,Object? totalEa = null,Object? totalVol = null,Object? canDecide = null,}) {
  return _then(_OrderReturn(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as int,orderId: null == orderId ? _self.orderId : orderId // ignore: cast_nullable_to_non_nullable
as int,status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,creditNote: null == creditNote ? _self.creditNote : creditNote // ignore: cast_nullable_to_non_nullable
as String,requestedByName: null == requestedByName ? _self.requestedByName : requestedByName // ignore: cast_nullable_to_non_nullable
as String,requestedOrg: freezed == requestedOrg ? _self.requestedOrg : requestedOrg // ignore: cast_nullable_to_non_nullable
as String?,requestedAt: freezed == requestedAt ? _self.requestedAt : requestedAt // ignore: cast_nullable_to_non_nullable
as String?,decidedByName: freezed == decidedByName ? _self.decidedByName : decidedByName // ignore: cast_nullable_to_non_nullable
as String?,decidedAt: freezed == decidedAt ? _self.decidedAt : decidedAt // ignore: cast_nullable_to_non_nullable
as String?,decisionComment: freezed == decisionComment ? _self.decisionComment : decisionComment // ignore: cast_nullable_to_non_nullable
as String?,ref: freezed == ref ? _self.ref : ref // ignore: cast_nullable_to_non_nullable
as String?,outlet: freezed == outlet ? _self.outlet : outlet // ignore: cast_nullable_to_non_nullable
as String?,roCode: freezed == roCode ? _self.roCode : roCode // ignore: cast_nullable_to_non_nullable
as String?,orderDate: freezed == orderDate ? _self.orderDate : orderDate // ignore: cast_nullable_to_non_nullable
as String?,totalEa: null == totalEa ? _self.totalEa : totalEa // ignore: cast_nullable_to_non_nullable
as int,totalVol: null == totalVol ? _self.totalVol : totalVol // ignore: cast_nullable_to_non_nullable
as int,canDecide: null == canDecide ? _self.canDecide : canDecide // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}


/// @nodoc
mixin _$OrderPay {

 String get status; String get utr; String get reason; String get by; String get at; double? get amount; double? get total; bool get short; String get shortReason; String get shortBy; String get shortAt;
/// Create a copy of OrderPay
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrderPayCopyWith<OrderPay> get copyWith => _$OrderPayCopyWithImpl<OrderPay>(this as OrderPay, _$identity);

  /// Serializes this OrderPay to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as OrderPay;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OrderPay&&(identical(other.status, _this.status) || other.status == _this.status)&&(identical(other.utr, _this.utr) || other.utr == _this.utr)&&(identical(other.reason, _this.reason) || other.reason == _this.reason)&&(identical(other.by, _this.by) || other.by == _this.by)&&(identical(other.at, _this.at) || other.at == _this.at)&&(identical(other.amount, _this.amount) || other.amount == _this.amount)&&(identical(other.total, _this.total) || other.total == _this.total)&&(identical(other.short, _this.short) || other.short == _this.short)&&(identical(other.shortReason, _this.shortReason) || other.shortReason == _this.shortReason)&&(identical(other.shortBy, _this.shortBy) || other.shortBy == _this.shortBy)&&(identical(other.shortAt, _this.shortAt) || other.shortAt == _this.shortAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OrderPay;
  return Object.hash(runtimeType,_this.status,_this.utr,_this.reason,_this.by,_this.at,_this.amount,_this.total,_this.short,_this.shortReason,_this.shortBy,_this.shortAt);
}

@override
String toString() {
  final _this = this as OrderPay;
  return 'OrderPay(status: ${_this.status}, utr: ${_this.utr}, reason: ${_this.reason}, by: ${_this.by}, at: ${_this.at}, amount: ${_this.amount}, total: ${_this.total}, short: ${_this.short}, shortReason: ${_this.shortReason}, shortBy: ${_this.shortBy}, shortAt: ${_this.shortAt})';
}


}

/// @nodoc
abstract mixin class $OrderPayCopyWith<$Res>  {
  factory $OrderPayCopyWith(OrderPay value, $Res Function(OrderPay) _then) = _$OrderPayCopyWithImpl;
@useResult
$Res call({
 String status, String utr, String reason, String by, String at, double? amount, double? total, bool short, String shortReason, String shortBy, String shortAt
});




}
/// @nodoc
class _$OrderPayCopyWithImpl<$Res>
    implements $OrderPayCopyWith<$Res> {
  _$OrderPayCopyWithImpl(this._self, this._then);

  final OrderPay _self;
  final $Res Function(OrderPay) _then;

/// Create a copy of OrderPay
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? status = null,Object? utr = null,Object? reason = null,Object? by = null,Object? at = null,Object? amount = freezed,Object? total = freezed,Object? short = null,Object? shortReason = null,Object? shortBy = null,Object? shortAt = null,}) {
  return _then(OrderPay(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,utr: null == utr ? _self.utr : utr // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,by: null == by ? _self.by : by // ignore: cast_nullable_to_non_nullable
as String,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as String,amount: freezed == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as double?,total: freezed == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as double?,short: null == short ? _self.short : short // ignore: cast_nullable_to_non_nullable
as bool,shortReason: null == shortReason ? _self.shortReason : shortReason // ignore: cast_nullable_to_non_nullable
as String,shortBy: null == shortBy ? _self.shortBy : shortBy // ignore: cast_nullable_to_non_nullable
as String,shortAt: null == shortAt ? _self.shortAt : shortAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [OrderPay].
extension OrderPayPatterns on OrderPay {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OrderPay value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OrderPay() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OrderPay value)  $default,){
final _that = this;
switch (_that) {
case _OrderPay():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OrderPay value)?  $default,){
final _that = this;
switch (_that) {
case _OrderPay() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String status,  String utr,  String reason,  String by,  String at,  double? amount,  double? total,  bool short,  String shortReason,  String shortBy,  String shortAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OrderPay() when $default != null:
return $default(_that.status,_that.utr,_that.reason,_that.by,_that.at,_that.amount,_that.total,_that.short,_that.shortReason,_that.shortBy,_that.shortAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String status,  String utr,  String reason,  String by,  String at,  double? amount,  double? total,  bool short,  String shortReason,  String shortBy,  String shortAt)  $default,) {final _that = this;
switch (_that) {
case _OrderPay():
return $default(_that.status,_that.utr,_that.reason,_that.by,_that.at,_that.amount,_that.total,_that.short,_that.shortReason,_that.shortBy,_that.shortAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String status,  String utr,  String reason,  String by,  String at,  double? amount,  double? total,  bool short,  String shortReason,  String shortBy,  String shortAt)?  $default,) {final _that = this;
switch (_that) {
case _OrderPay() when $default != null:
return $default(_that.status,_that.utr,_that.reason,_that.by,_that.at,_that.amount,_that.total,_that.short,_that.shortReason,_that.shortBy,_that.shortAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OrderPay implements OrderPay {
  const _OrderPay({required this.status, this.utr = '', this.reason = '', this.by = '', this.at = '', this.amount, this.total, this.short = false, this.shortReason = '', this.shortBy = '', this.shortAt = ''});
  factory _OrderPay.fromJson(Map<String, dynamic> json) => _$OrderPayFromJson(json);

@override final  String status;
@override@JsonKey() final  String utr;
@override@JsonKey() final  String reason;
@override@JsonKey() final  String by;
@override@JsonKey() final  String at;
@override final  double? amount;
@override final  double? total;
@override@JsonKey() final  bool short;
@override@JsonKey() final  String shortReason;
@override@JsonKey() final  String shortBy;
@override@JsonKey() final  String shortAt;

/// Create a copy of OrderPay
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrderPayCopyWith<_OrderPay> get copyWith => __$OrderPayCopyWithImpl<_OrderPay>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OrderPayToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OrderPay&&(identical(other.status, status) || other.status == status)&&(identical(other.utr, utr) || other.utr == utr)&&(identical(other.reason, reason) || other.reason == reason)&&(identical(other.by, by) || other.by == by)&&(identical(other.at, at) || other.at == at)&&(identical(other.amount, amount) || other.amount == amount)&&(identical(other.total, total) || other.total == total)&&(identical(other.short, short) || other.short == short)&&(identical(other.shortReason, shortReason) || other.shortReason == shortReason)&&(identical(other.shortBy, shortBy) || other.shortBy == shortBy)&&(identical(other.shortAt, shortAt) || other.shortAt == shortAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,status,utr,reason,by,at,amount,total,short,shortReason,shortBy,shortAt);
}

@override
String toString() {
    return 'OrderPay(status: $status, utr: $utr, reason: $reason, by: $by, at: $at, amount: $amount, total: $total, short: $short, shortReason: $shortReason, shortBy: $shortBy, shortAt: $shortAt)';
}


}

/// @nodoc
abstract mixin class _$OrderPayCopyWith<$Res> implements $OrderPayCopyWith<$Res> {
  factory _$OrderPayCopyWith(_OrderPay value, $Res Function(_OrderPay) _then) = __$OrderPayCopyWithImpl;
@override @useResult
$Res call({
 String status, String utr, String reason, String by, String at, double? amount, double? total, bool short, String shortReason, String shortBy, String shortAt
});




}
/// @nodoc
class __$OrderPayCopyWithImpl<$Res>
    implements _$OrderPayCopyWith<$Res> {
  __$OrderPayCopyWithImpl(this._self, this._then);

  final _OrderPay _self;
  final $Res Function(_OrderPay) _then;

/// Create a copy of OrderPay
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? status = null,Object? utr = null,Object? reason = null,Object? by = null,Object? at = null,Object? amount = freezed,Object? total = freezed,Object? short = null,Object? shortReason = null,Object? shortBy = null,Object? shortAt = null,}) {
  return _then(_OrderPay(
status: null == status ? _self.status : status // ignore: cast_nullable_to_non_nullable
as String,utr: null == utr ? _self.utr : utr // ignore: cast_nullable_to_non_nullable
as String,reason: null == reason ? _self.reason : reason // ignore: cast_nullable_to_non_nullable
as String,by: null == by ? _self.by : by // ignore: cast_nullable_to_non_nullable
as String,at: null == at ? _self.at : at // ignore: cast_nullable_to_non_nullable
as String,amount: freezed == amount ? _self.amount : amount // ignore: cast_nullable_to_non_nullable
as double?,total: freezed == total ? _self.total : total // ignore: cast_nullable_to_non_nullable
as double?,short: null == short ? _self.short : short // ignore: cast_nullable_to_non_nullable
as bool,shortReason: null == shortReason ? _self.shortReason : shortReason // ignore: cast_nullable_to_non_nullable
as String,shortBy: null == shortBy ? _self.shortBy : shortBy // ignore: cast_nullable_to_non_nullable
as String,shortAt: null == shortAt ? _self.shortAt : shortAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$OrderEvent {

 String get action; String? get fromStatus; String? get toStatus; String get username; String get userLabel; String? get org; String? get comment; String get createdAt;
/// Create a copy of OrderEvent
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrderEventCopyWith<OrderEvent> get copyWith => _$OrderEventCopyWithImpl<OrderEvent>(this as OrderEvent, _$identity);

  /// Serializes this OrderEvent to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as OrderEvent;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OrderEvent&&(identical(other.action, _this.action) || other.action == _this.action)&&(identical(other.fromStatus, _this.fromStatus) || other.fromStatus == _this.fromStatus)&&(identical(other.toStatus, _this.toStatus) || other.toStatus == _this.toStatus)&&(identical(other.username, _this.username) || other.username == _this.username)&&(identical(other.userLabel, _this.userLabel) || other.userLabel == _this.userLabel)&&(identical(other.org, _this.org) || other.org == _this.org)&&(identical(other.comment, _this.comment) || other.comment == _this.comment)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OrderEvent;
  return Object.hash(runtimeType,_this.action,_this.fromStatus,_this.toStatus,_this.username,_this.userLabel,_this.org,_this.comment,_this.createdAt);
}

@override
String toString() {
  final _this = this as OrderEvent;
  return 'OrderEvent(action: ${_this.action}, fromStatus: ${_this.fromStatus}, toStatus: ${_this.toStatus}, username: ${_this.username}, userLabel: ${_this.userLabel}, org: ${_this.org}, comment: ${_this.comment}, createdAt: ${_this.createdAt})';
}


}

/// @nodoc
abstract mixin class $OrderEventCopyWith<$Res>  {
  factory $OrderEventCopyWith(OrderEvent value, $Res Function(OrderEvent) _then) = _$OrderEventCopyWithImpl;
@useResult
$Res call({
 String action, String? fromStatus, String? toStatus, String username, String userLabel, String? org, String? comment, String createdAt
});




}
/// @nodoc
class _$OrderEventCopyWithImpl<$Res>
    implements $OrderEventCopyWith<$Res> {
  _$OrderEventCopyWithImpl(this._self, this._then);

  final OrderEvent _self;
  final $Res Function(OrderEvent) _then;

/// Create a copy of OrderEvent
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? action = null,Object? fromStatus = freezed,Object? toStatus = freezed,Object? username = null,Object? userLabel = null,Object? org = freezed,Object? comment = freezed,Object? createdAt = null,}) {
  return _then(OrderEvent(
action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,fromStatus: freezed == fromStatus ? _self.fromStatus : fromStatus // ignore: cast_nullable_to_non_nullable
as String?,toStatus: freezed == toStatus ? _self.toStatus : toStatus // ignore: cast_nullable_to_non_nullable
as String?,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,userLabel: null == userLabel ? _self.userLabel : userLabel // ignore: cast_nullable_to_non_nullable
as String,org: freezed == org ? _self.org : org // ignore: cast_nullable_to_non_nullable
as String?,comment: freezed == comment ? _self.comment : comment // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [OrderEvent].
extension OrderEventPatterns on OrderEvent {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OrderEvent value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OrderEvent() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OrderEvent value)  $default,){
final _that = this;
switch (_that) {
case _OrderEvent():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OrderEvent value)?  $default,){
final _that = this;
switch (_that) {
case _OrderEvent() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String action,  String? fromStatus,  String? toStatus,  String username,  String userLabel,  String? org,  String? comment,  String createdAt)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OrderEvent() when $default != null:
return $default(_that.action,_that.fromStatus,_that.toStatus,_that.username,_that.userLabel,_that.org,_that.comment,_that.createdAt);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String action,  String? fromStatus,  String? toStatus,  String username,  String userLabel,  String? org,  String? comment,  String createdAt)  $default,) {final _that = this;
switch (_that) {
case _OrderEvent():
return $default(_that.action,_that.fromStatus,_that.toStatus,_that.username,_that.userLabel,_that.org,_that.comment,_that.createdAt);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String action,  String? fromStatus,  String? toStatus,  String username,  String userLabel,  String? org,  String? comment,  String createdAt)?  $default,) {final _that = this;
switch (_that) {
case _OrderEvent() when $default != null:
return $default(_that.action,_that.fromStatus,_that.toStatus,_that.username,_that.userLabel,_that.org,_that.comment,_that.createdAt);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OrderEvent implements OrderEvent {
  const _OrderEvent({required this.action, this.fromStatus, this.toStatus, this.username = '', this.userLabel = '', this.org, this.comment, this.createdAt = ''});
  factory _OrderEvent.fromJson(Map<String, dynamic> json) => _$OrderEventFromJson(json);

@override final  String action;
@override final  String? fromStatus;
@override final  String? toStatus;
@override@JsonKey() final  String username;
@override@JsonKey() final  String userLabel;
@override final  String? org;
@override final  String? comment;
@override@JsonKey() final  String createdAt;

/// Create a copy of OrderEvent
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrderEventCopyWith<_OrderEvent> get copyWith => __$OrderEventCopyWithImpl<_OrderEvent>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OrderEventToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OrderEvent&&(identical(other.action, action) || other.action == action)&&(identical(other.fromStatus, fromStatus) || other.fromStatus == fromStatus)&&(identical(other.toStatus, toStatus) || other.toStatus == toStatus)&&(identical(other.username, username) || other.username == username)&&(identical(other.userLabel, userLabel) || other.userLabel == userLabel)&&(identical(other.org, org) || other.org == org)&&(identical(other.comment, comment) || other.comment == comment)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,action,fromStatus,toStatus,username,userLabel,org,comment,createdAt);
}

@override
String toString() {
    return 'OrderEvent(action: $action, fromStatus: $fromStatus, toStatus: $toStatus, username: $username, userLabel: $userLabel, org: $org, comment: $comment, createdAt: $createdAt)';
}


}

/// @nodoc
abstract mixin class _$OrderEventCopyWith<$Res> implements $OrderEventCopyWith<$Res> {
  factory _$OrderEventCopyWith(_OrderEvent value, $Res Function(_OrderEvent) _then) = __$OrderEventCopyWithImpl;
@override @useResult
$Res call({
 String action, String? fromStatus, String? toStatus, String username, String userLabel, String? org, String? comment, String createdAt
});




}
/// @nodoc
class __$OrderEventCopyWithImpl<$Res>
    implements _$OrderEventCopyWith<$Res> {
  __$OrderEventCopyWithImpl(this._self, this._then);

  final _OrderEvent _self;
  final $Res Function(_OrderEvent) _then;

/// Create a copy of OrderEvent
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? action = null,Object? fromStatus = freezed,Object? toStatus = freezed,Object? username = null,Object? userLabel = null,Object? org = freezed,Object? comment = freezed,Object? createdAt = null,}) {
  return _then(_OrderEvent(
action: null == action ? _self.action : action // ignore: cast_nullable_to_non_nullable
as String,fromStatus: freezed == fromStatus ? _self.fromStatus : fromStatus // ignore: cast_nullable_to_non_nullable
as String?,toStatus: freezed == toStatus ? _self.toStatus : toStatus // ignore: cast_nullable_to_non_nullable
as String?,username: null == username ? _self.username : username // ignore: cast_nullable_to_non_nullable
as String,userLabel: null == userLabel ? _self.userLabel : userLabel // ignore: cast_nullable_to_non_nullable
as String,org: freezed == org ? _self.org : org // ignore: cast_nullable_to_non_nullable
as String?,comment: freezed == comment ? _self.comment : comment // ignore: cast_nullable_to_non_nullable
as String?,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}


/// @nodoc
mixin _$OrderItem {

 String get item; int get ea; int get vol; int get foc; int? get paid; double? get rate; double? get gst; bool get direct;
/// Create a copy of OrderItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$OrderItemCopyWith<OrderItem> get copyWith => _$OrderItemCopyWithImpl<OrderItem>(this as OrderItem, _$identity);

  /// Serializes this OrderItem to a JSON map.
  Map<String, dynamic> toJson();


@override
bool operator ==(Object other) {
  final _this = this as OrderItem;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is OrderItem&&(identical(other.item, _this.item) || other.item == _this.item)&&(identical(other.ea, _this.ea) || other.ea == _this.ea)&&(identical(other.vol, _this.vol) || other.vol == _this.vol)&&(identical(other.foc, _this.foc) || other.foc == _this.foc)&&(identical(other.paid, _this.paid) || other.paid == _this.paid)&&(identical(other.rate, _this.rate) || other.rate == _this.rate)&&(identical(other.gst, _this.gst) || other.gst == _this.gst)&&(identical(other.direct, _this.direct) || other.direct == _this.direct));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
  final _this = this as OrderItem;
  return Object.hash(runtimeType,_this.item,_this.ea,_this.vol,_this.foc,_this.paid,_this.rate,_this.gst,_this.direct);
}

@override
String toString() {
  final _this = this as OrderItem;
  return 'OrderItem(item: ${_this.item}, ea: ${_this.ea}, vol: ${_this.vol}, foc: ${_this.foc}, paid: ${_this.paid}, rate: ${_this.rate}, gst: ${_this.gst}, direct: ${_this.direct})';
}


}

/// @nodoc
abstract mixin class $OrderItemCopyWith<$Res>  {
  factory $OrderItemCopyWith(OrderItem value, $Res Function(OrderItem) _then) = _$OrderItemCopyWithImpl;
@useResult
$Res call({
 String item, int ea, int vol, int foc, int? paid, double? rate, double? gst, bool direct
});




}
/// @nodoc
class _$OrderItemCopyWithImpl<$Res>
    implements $OrderItemCopyWith<$Res> {
  _$OrderItemCopyWithImpl(this._self, this._then);

  final OrderItem _self;
  final $Res Function(OrderItem) _then;

/// Create a copy of OrderItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? item = null,Object? ea = null,Object? vol = null,Object? foc = null,Object? paid = freezed,Object? rate = freezed,Object? gst = freezed,Object? direct = null,}) {
  return _then(OrderItem(
item: null == item ? _self.item : item // ignore: cast_nullable_to_non_nullable
as String,ea: null == ea ? _self.ea : ea // ignore: cast_nullable_to_non_nullable
as int,vol: null == vol ? _self.vol : vol // ignore: cast_nullable_to_non_nullable
as int,foc: null == foc ? _self.foc : foc // ignore: cast_nullable_to_non_nullable
as int,paid: freezed == paid ? _self.paid : paid // ignore: cast_nullable_to_non_nullable
as int?,rate: freezed == rate ? _self.rate : rate // ignore: cast_nullable_to_non_nullable
as double?,gst: freezed == gst ? _self.gst : gst // ignore: cast_nullable_to_non_nullable
as double?,direct: null == direct ? _self.direct : direct // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}

}


/// Adds pattern-matching-related methods to [OrderItem].
extension OrderItemPatterns on OrderItem {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _OrderItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _OrderItem() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _OrderItem value)  $default,){
final _that = this;
switch (_that) {
case _OrderItem():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _OrderItem value)?  $default,){
final _that = this;
switch (_that) {
case _OrderItem() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String item,  int ea,  int vol,  int foc,  int? paid,  double? rate,  double? gst,  bool direct)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _OrderItem() when $default != null:
return $default(_that.item,_that.ea,_that.vol,_that.foc,_that.paid,_that.rate,_that.gst,_that.direct);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String item,  int ea,  int vol,  int foc,  int? paid,  double? rate,  double? gst,  bool direct)  $default,) {final _that = this;
switch (_that) {
case _OrderItem():
return $default(_that.item,_that.ea,_that.vol,_that.foc,_that.paid,_that.rate,_that.gst,_that.direct);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String item,  int ea,  int vol,  int foc,  int? paid,  double? rate,  double? gst,  bool direct)?  $default,) {final _that = this;
switch (_that) {
case _OrderItem() when $default != null:
return $default(_that.item,_that.ea,_that.vol,_that.foc,_that.paid,_that.rate,_that.gst,_that.direct);case _:
  return null;

}
}

}

/// @nodoc
@JsonSerializable()

class _OrderItem implements OrderItem {
  const _OrderItem({required this.item, this.ea = 0, this.vol = 0, this.foc = 0, this.paid, this.rate, this.gst, this.direct = false});
  factory _OrderItem.fromJson(Map<String, dynamic> json) => _$OrderItemFromJson(json);

@override final  String item;
@override@JsonKey() final  int ea;
@override@JsonKey() final  int vol;
@override@JsonKey() final  int foc;
@override final  int? paid;
@override final  double? rate;
@override final  double? gst;
@override@JsonKey() final  bool direct;

/// Create a copy of OrderItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$OrderItemCopyWith<_OrderItem> get copyWith => __$OrderItemCopyWithImpl<_OrderItem>(this, _$identity);

@override
Map<String, dynamic> toJson() {
  return _$OrderItemToJson(this, );
}

@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _OrderItem&&(identical(other.item, item) || other.item == item)&&(identical(other.ea, ea) || other.ea == ea)&&(identical(other.vol, vol) || other.vol == vol)&&(identical(other.foc, foc) || other.foc == foc)&&(identical(other.paid, paid) || other.paid == paid)&&(identical(other.rate, rate) || other.rate == rate)&&(identical(other.gst, gst) || other.gst == gst)&&(identical(other.direct, direct) || other.direct == direct));
}

@JsonKey(includeFromJson: false, includeToJson: false)
@override
int get hashCode {
    return Object.hash(runtimeType,item,ea,vol,foc,paid,rate,gst,direct);
}

@override
String toString() {
    return 'OrderItem(item: $item, ea: $ea, vol: $vol, foc: $foc, paid: $paid, rate: $rate, gst: $gst, direct: $direct)';
}


}

/// @nodoc
abstract mixin class _$OrderItemCopyWith<$Res> implements $OrderItemCopyWith<$Res> {
  factory _$OrderItemCopyWith(_OrderItem value, $Res Function(_OrderItem) _then) = __$OrderItemCopyWithImpl;
@override @useResult
$Res call({
 String item, int ea, int vol, int foc, int? paid, double? rate, double? gst, bool direct
});




}
/// @nodoc
class __$OrderItemCopyWithImpl<$Res>
    implements _$OrderItemCopyWith<$Res> {
  __$OrderItemCopyWithImpl(this._self, this._then);

  final _OrderItem _self;
  final $Res Function(_OrderItem) _then;

/// Create a copy of OrderItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? item = null,Object? ea = null,Object? vol = null,Object? foc = null,Object? paid = freezed,Object? rate = freezed,Object? gst = freezed,Object? direct = null,}) {
  return _then(_OrderItem(
item: null == item ? _self.item : item // ignore: cast_nullable_to_non_nullable
as String,ea: null == ea ? _self.ea : ea // ignore: cast_nullable_to_non_nullable
as int,vol: null == vol ? _self.vol : vol // ignore: cast_nullable_to_non_nullable
as int,foc: null == foc ? _self.foc : foc // ignore: cast_nullable_to_non_nullable
as int,paid: freezed == paid ? _self.paid : paid // ignore: cast_nullable_to_non_nullable
as int?,rate: freezed == rate ? _self.rate : rate // ignore: cast_nullable_to_non_nullable
as double?,gst: freezed == gst ? _self.gst : gst // ignore: cast_nullable_to_non_nullable
as double?,direct: null == direct ? _self.direct : direct // ignore: cast_nullable_to_non_nullable
as bool,
  ));
}


}

// dart format on
