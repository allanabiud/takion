// GENERATED CODE - DO NOT MODIFY BY HAND
// coverage:ignore-file
// ignore_for_file: type=lint, type=warning, deprecated_member_use, deprecated_member_use_from_same_package
// ignore_for_file: unused_element, deprecated_member_use, deprecated_member_use_from_same_package, use_function_type_syntax_for_parameters, unnecessary_const, avoid_init_to_null, invalid_override_different_default_values_named, prefer_expression_function_bodies, annotate_overrides, invalid_annotation_target, unnecessary_question_mark

part of 'local_reading_list.dart';

// **************************************************************************
// FreezedGenerator
// **************************************************************************

// GENERATED CODE - DO NOT MODIFY BY HAND
// dart format off
T _$identity<T>(T value) => value;
/// @nodoc
mixin _$LocalReadingListItem {

 String get targetId; bool get isSeries; ItemRole get role; bool get isRead; String? get seriesName; int? get seriesVolume; String? get issueNumber; int? get seriesId; int? get yearBegan; DateTime? get coverDate; DateTime? get storeDate;
/// Create a copy of LocalReadingListItem
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalReadingListItemCopyWith<LocalReadingListItem> get copyWith => _$LocalReadingListItemCopyWithImpl<LocalReadingListItem>(this as LocalReadingListItem, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LocalReadingListItem;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalReadingListItem&&(identical(other.targetId, _this.targetId) || other.targetId == _this.targetId)&&(identical(other.isSeries, _this.isSeries) || other.isSeries == _this.isSeries)&&(identical(other.role, _this.role) || other.role == _this.role)&&(identical(other.isRead, _this.isRead) || other.isRead == _this.isRead)&&(identical(other.seriesName, _this.seriesName) || other.seriesName == _this.seriesName)&&(identical(other.seriesVolume, _this.seriesVolume) || other.seriesVolume == _this.seriesVolume)&&(identical(other.issueNumber, _this.issueNumber) || other.issueNumber == _this.issueNumber)&&(identical(other.seriesId, _this.seriesId) || other.seriesId == _this.seriesId)&&(identical(other.yearBegan, _this.yearBegan) || other.yearBegan == _this.yearBegan)&&(identical(other.coverDate, _this.coverDate) || other.coverDate == _this.coverDate)&&(identical(other.storeDate, _this.storeDate) || other.storeDate == _this.storeDate));
}


@override
int get hashCode {
  final _this = this as LocalReadingListItem;
  return Object.hash(runtimeType,_this.targetId,_this.isSeries,_this.role,_this.isRead,_this.seriesName,_this.seriesVolume,_this.issueNumber,_this.seriesId,_this.yearBegan,_this.coverDate,_this.storeDate);
}

@override
String toString() {
  final _this = this as LocalReadingListItem;
  return 'LocalReadingListItem(targetId: ${_this.targetId}, isSeries: ${_this.isSeries}, role: ${_this.role}, isRead: ${_this.isRead}, seriesName: ${_this.seriesName}, seriesVolume: ${_this.seriesVolume}, issueNumber: ${_this.issueNumber}, seriesId: ${_this.seriesId}, yearBegan: ${_this.yearBegan}, coverDate: ${_this.coverDate}, storeDate: ${_this.storeDate})';
}


}

/// @nodoc
abstract mixin class $LocalReadingListItemCopyWith<$Res>  {
  factory $LocalReadingListItemCopyWith(LocalReadingListItem value, $Res Function(LocalReadingListItem) _then) = _$LocalReadingListItemCopyWithImpl;
@useResult
$Res call({
 String targetId, bool isSeries, ItemRole role, bool isRead, String? seriesName, int? seriesVolume, String? issueNumber, int? seriesId, int? yearBegan, DateTime? coverDate, DateTime? storeDate
});




}
/// @nodoc
class _$LocalReadingListItemCopyWithImpl<$Res>
    implements $LocalReadingListItemCopyWith<$Res> {
  _$LocalReadingListItemCopyWithImpl(this._self, this._then);

  final LocalReadingListItem _self;
  final $Res Function(LocalReadingListItem) _then;

/// Create a copy of LocalReadingListItem
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? targetId = null,Object? isSeries = null,Object? role = null,Object? isRead = null,Object? seriesName = freezed,Object? seriesVolume = freezed,Object? issueNumber = freezed,Object? seriesId = freezed,Object? yearBegan = freezed,Object? coverDate = freezed,Object? storeDate = freezed,}) {
  return _then(LocalReadingListItem(
targetId: null == targetId ? _self.targetId : targetId // ignore: cast_nullable_to_non_nullable
as String,isSeries: null == isSeries ? _self.isSeries : isSeries // ignore: cast_nullable_to_non_nullable
as bool,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ItemRole,isRead: null == isRead ? _self.isRead : isRead // ignore: cast_nullable_to_non_nullable
as bool,seriesName: freezed == seriesName ? _self.seriesName : seriesName // ignore: cast_nullable_to_non_nullable
as String?,seriesVolume: freezed == seriesVolume ? _self.seriesVolume : seriesVolume // ignore: cast_nullable_to_non_nullable
as int?,issueNumber: freezed == issueNumber ? _self.issueNumber : issueNumber // ignore: cast_nullable_to_non_nullable
as String?,seriesId: freezed == seriesId ? _self.seriesId : seriesId // ignore: cast_nullable_to_non_nullable
as int?,yearBegan: freezed == yearBegan ? _self.yearBegan : yearBegan // ignore: cast_nullable_to_non_nullable
as int?,coverDate: freezed == coverDate ? _self.coverDate : coverDate // ignore: cast_nullable_to_non_nullable
as DateTime?,storeDate: freezed == storeDate ? _self.storeDate : storeDate // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalReadingListItem].
extension LocalReadingListItemPatterns on LocalReadingListItem {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalReadingListItem value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalReadingListItem() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalReadingListItem value)  $default,){
final _that = this;
switch (_that) {
case _LocalReadingListItem():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalReadingListItem value)?  $default,){
final _that = this;
switch (_that) {
case _LocalReadingListItem() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String targetId,  bool isSeries,  ItemRole role,  bool isRead,  String? seriesName,  int? seriesVolume,  String? issueNumber,  int? seriesId,  int? yearBegan,  DateTime? coverDate,  DateTime? storeDate)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalReadingListItem() when $default != null:
return $default(_that.targetId,_that.isSeries,_that.role,_that.isRead,_that.seriesName,_that.seriesVolume,_that.issueNumber,_that.seriesId,_that.yearBegan,_that.coverDate,_that.storeDate);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String targetId,  bool isSeries,  ItemRole role,  bool isRead,  String? seriesName,  int? seriesVolume,  String? issueNumber,  int? seriesId,  int? yearBegan,  DateTime? coverDate,  DateTime? storeDate)  $default,) {final _that = this;
switch (_that) {
case _LocalReadingListItem():
return $default(_that.targetId,_that.isSeries,_that.role,_that.isRead,_that.seriesName,_that.seriesVolume,_that.issueNumber,_that.seriesId,_that.yearBegan,_that.coverDate,_that.storeDate);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String targetId,  bool isSeries,  ItemRole role,  bool isRead,  String? seriesName,  int? seriesVolume,  String? issueNumber,  int? seriesId,  int? yearBegan,  DateTime? coverDate,  DateTime? storeDate)?  $default,) {final _that = this;
switch (_that) {
case _LocalReadingListItem() when $default != null:
return $default(_that.targetId,_that.isSeries,_that.role,_that.isRead,_that.seriesName,_that.seriesVolume,_that.issueNumber,_that.seriesId,_that.yearBegan,_that.coverDate,_that.storeDate);case _:
  return null;

}
}

}

/// @nodoc


class _LocalReadingListItem implements LocalReadingListItem {
  const _LocalReadingListItem({required this.targetId, required this.isSeries, required this.role, required this.isRead, this.seriesName, this.seriesVolume, this.issueNumber, this.seriesId, this.yearBegan, this.coverDate, this.storeDate});
  

@override final  String targetId;
@override final  bool isSeries;
@override final  ItemRole role;
@override final  bool isRead;
@override final  String? seriesName;
@override final  int? seriesVolume;
@override final  String? issueNumber;
@override final  int? seriesId;
@override final  int? yearBegan;
@override final  DateTime? coverDate;
@override final  DateTime? storeDate;

/// Create a copy of LocalReadingListItem
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalReadingListItemCopyWith<_LocalReadingListItem> get copyWith => __$LocalReadingListItemCopyWithImpl<_LocalReadingListItem>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalReadingListItem&&(identical(other.targetId, targetId) || other.targetId == targetId)&&(identical(other.isSeries, isSeries) || other.isSeries == isSeries)&&(identical(other.role, role) || other.role == role)&&(identical(other.isRead, isRead) || other.isRead == isRead)&&(identical(other.seriesName, seriesName) || other.seriesName == seriesName)&&(identical(other.seriesVolume, seriesVolume) || other.seriesVolume == seriesVolume)&&(identical(other.issueNumber, issueNumber) || other.issueNumber == issueNumber)&&(identical(other.seriesId, seriesId) || other.seriesId == seriesId)&&(identical(other.yearBegan, yearBegan) || other.yearBegan == yearBegan)&&(identical(other.coverDate, coverDate) || other.coverDate == coverDate)&&(identical(other.storeDate, storeDate) || other.storeDate == storeDate));
}


@override
int get hashCode {
    return Object.hash(runtimeType,targetId,isSeries,role,isRead,seriesName,seriesVolume,issueNumber,seriesId,yearBegan,coverDate,storeDate);
}

@override
String toString() {
    return 'LocalReadingListItem(targetId: $targetId, isSeries: $isSeries, role: $role, isRead: $isRead, seriesName: $seriesName, seriesVolume: $seriesVolume, issueNumber: $issueNumber, seriesId: $seriesId, yearBegan: $yearBegan, coverDate: $coverDate, storeDate: $storeDate)';
}


}

/// @nodoc
abstract mixin class _$LocalReadingListItemCopyWith<$Res> implements $LocalReadingListItemCopyWith<$Res> {
  factory _$LocalReadingListItemCopyWith(_LocalReadingListItem value, $Res Function(_LocalReadingListItem) _then) = __$LocalReadingListItemCopyWithImpl;
@override @useResult
$Res call({
 String targetId, bool isSeries, ItemRole role, bool isRead, String? seriesName, int? seriesVolume, String? issueNumber, int? seriesId, int? yearBegan, DateTime? coverDate, DateTime? storeDate
});




}
/// @nodoc
class __$LocalReadingListItemCopyWithImpl<$Res>
    implements _$LocalReadingListItemCopyWith<$Res> {
  __$LocalReadingListItemCopyWithImpl(this._self, this._then);

  final _LocalReadingListItem _self;
  final $Res Function(_LocalReadingListItem) _then;

/// Create a copy of LocalReadingListItem
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? targetId = null,Object? isSeries = null,Object? role = null,Object? isRead = null,Object? seriesName = freezed,Object? seriesVolume = freezed,Object? issueNumber = freezed,Object? seriesId = freezed,Object? yearBegan = freezed,Object? coverDate = freezed,Object? storeDate = freezed,}) {
  return _then(_LocalReadingListItem(
targetId: null == targetId ? _self.targetId : targetId // ignore: cast_nullable_to_non_nullable
as String,isSeries: null == isSeries ? _self.isSeries : isSeries // ignore: cast_nullable_to_non_nullable
as bool,role: null == role ? _self.role : role // ignore: cast_nullable_to_non_nullable
as ItemRole,isRead: null == isRead ? _self.isRead : isRead // ignore: cast_nullable_to_non_nullable
as bool,seriesName: freezed == seriesName ? _self.seriesName : seriesName // ignore: cast_nullable_to_non_nullable
as String?,seriesVolume: freezed == seriesVolume ? _self.seriesVolume : seriesVolume // ignore: cast_nullable_to_non_nullable
as int?,issueNumber: freezed == issueNumber ? _self.issueNumber : issueNumber // ignore: cast_nullable_to_non_nullable
as String?,seriesId: freezed == seriesId ? _self.seriesId : seriesId // ignore: cast_nullable_to_non_nullable
as int?,yearBegan: freezed == yearBegan ? _self.yearBegan : yearBegan // ignore: cast_nullable_to_non_nullable
as int?,coverDate: freezed == coverDate ? _self.coverDate : coverDate // ignore: cast_nullable_to_non_nullable
as DateTime?,storeDate: freezed == storeDate ? _self.storeDate : storeDate // ignore: cast_nullable_to_non_nullable
as DateTime?,
  ));
}


}

/// @nodoc
mixin _$LocalReadingList {

 String get id; String get title; String get description; bool get isOrdered; ListContentType get contentType; DateTime get createdAt; DateTime get updatedAt; List<LocalReadingListItem> get items; int? get metronSourceId; int? get metronArcId; String? get metronAttributionSource; String? get metronAttributionUrl; String? get metronImageUrl; String? get metronListType; DateTime? get lastSyncedAt; String get syncStatus;
/// Create a copy of LocalReadingList
/// with the given fields replaced by the non-null parameter values.
@JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
$LocalReadingListCopyWith<LocalReadingList> get copyWith => _$LocalReadingListCopyWithImpl<LocalReadingList>(this as LocalReadingList, _$identity);



@override
bool operator ==(Object other) {
  final _this = this as LocalReadingList;
  return identical(this, other) || (other.runtimeType == runtimeType&&other is LocalReadingList&&(identical(other.id, _this.id) || other.id == _this.id)&&(identical(other.title, _this.title) || other.title == _this.title)&&(identical(other.description, _this.description) || other.description == _this.description)&&(identical(other.isOrdered, _this.isOrdered) || other.isOrdered == _this.isOrdered)&&(identical(other.contentType, _this.contentType) || other.contentType == _this.contentType)&&(identical(other.createdAt, _this.createdAt) || other.createdAt == _this.createdAt)&&(identical(other.updatedAt, _this.updatedAt) || other.updatedAt == _this.updatedAt)&&const DeepCollectionEquality().equals(other.items, _this.items)&&(identical(other.metronSourceId, _this.metronSourceId) || other.metronSourceId == _this.metronSourceId)&&(identical(other.metronArcId, _this.metronArcId) || other.metronArcId == _this.metronArcId)&&(identical(other.metronAttributionSource, _this.metronAttributionSource) || other.metronAttributionSource == _this.metronAttributionSource)&&(identical(other.metronAttributionUrl, _this.metronAttributionUrl) || other.metronAttributionUrl == _this.metronAttributionUrl)&&(identical(other.metronImageUrl, _this.metronImageUrl) || other.metronImageUrl == _this.metronImageUrl)&&(identical(other.metronListType, _this.metronListType) || other.metronListType == _this.metronListType)&&(identical(other.lastSyncedAt, _this.lastSyncedAt) || other.lastSyncedAt == _this.lastSyncedAt)&&(identical(other.syncStatus, _this.syncStatus) || other.syncStatus == _this.syncStatus));
}


@override
int get hashCode {
  final _this = this as LocalReadingList;
  return Object.hash(runtimeType,_this.id,_this.title,_this.description,_this.isOrdered,_this.contentType,_this.createdAt,_this.updatedAt,const DeepCollectionEquality().hash(_this.items),_this.metronSourceId,_this.metronArcId,_this.metronAttributionSource,_this.metronAttributionUrl,_this.metronImageUrl,_this.metronListType,_this.lastSyncedAt,_this.syncStatus);
}

@override
String toString() {
  final _this = this as LocalReadingList;
  return 'LocalReadingList(id: ${_this.id}, title: ${_this.title}, description: ${_this.description}, isOrdered: ${_this.isOrdered}, contentType: ${_this.contentType}, createdAt: ${_this.createdAt}, updatedAt: ${_this.updatedAt}, items: ${_this.items}, metronSourceId: ${_this.metronSourceId}, metronArcId: ${_this.metronArcId}, metronAttributionSource: ${_this.metronAttributionSource}, metronAttributionUrl: ${_this.metronAttributionUrl}, metronImageUrl: ${_this.metronImageUrl}, metronListType: ${_this.metronListType}, lastSyncedAt: ${_this.lastSyncedAt}, syncStatus: ${_this.syncStatus})';
}


}

/// @nodoc
abstract mixin class $LocalReadingListCopyWith<$Res>  {
  factory $LocalReadingListCopyWith(LocalReadingList value, $Res Function(LocalReadingList) _then) = _$LocalReadingListCopyWithImpl;
@useResult
$Res call({
 String id, String title, String description, bool isOrdered, ListContentType contentType, DateTime createdAt, DateTime updatedAt, List<LocalReadingListItem> items, int? metronSourceId, int? metronArcId, String? metronAttributionSource, String? metronAttributionUrl, String? metronImageUrl, String? metronListType, DateTime? lastSyncedAt, String syncStatus
});




}
/// @nodoc
class _$LocalReadingListCopyWithImpl<$Res>
    implements $LocalReadingListCopyWith<$Res> {
  _$LocalReadingListCopyWithImpl(this._self, this._then);

  final LocalReadingList _self;
  final $Res Function(LocalReadingList) _then;

/// Create a copy of LocalReadingList
/// with the given fields replaced by the non-null parameter values.
@pragma('vm:prefer-inline') @override $Res call({Object? id = null,Object? title = null,Object? description = null,Object? isOrdered = null,Object? contentType = null,Object? createdAt = null,Object? updatedAt = null,Object? items = null,Object? metronSourceId = freezed,Object? metronArcId = freezed,Object? metronAttributionSource = freezed,Object? metronAttributionUrl = freezed,Object? metronImageUrl = freezed,Object? metronListType = freezed,Object? lastSyncedAt = freezed,Object? syncStatus = null,}) {
  return _then(LocalReadingList(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,isOrdered: null == isOrdered ? _self.isOrdered : isOrdered // ignore: cast_nullable_to_non_nullable
as bool,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as ListContentType,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,items: null == items ? _self.items : items // ignore: cast_nullable_to_non_nullable
as List<LocalReadingListItem>,metronSourceId: freezed == metronSourceId ? _self.metronSourceId : metronSourceId // ignore: cast_nullable_to_non_nullable
as int?,metronArcId: freezed == metronArcId ? _self.metronArcId : metronArcId // ignore: cast_nullable_to_non_nullable
as int?,metronAttributionSource: freezed == metronAttributionSource ? _self.metronAttributionSource : metronAttributionSource // ignore: cast_nullable_to_non_nullable
as String?,metronAttributionUrl: freezed == metronAttributionUrl ? _self.metronAttributionUrl : metronAttributionUrl // ignore: cast_nullable_to_non_nullable
as String?,metronImageUrl: freezed == metronImageUrl ? _self.metronImageUrl : metronImageUrl // ignore: cast_nullable_to_non_nullable
as String?,metronListType: freezed == metronListType ? _self.metronListType : metronListType // ignore: cast_nullable_to_non_nullable
as String?,lastSyncedAt: freezed == lastSyncedAt ? _self.lastSyncedAt : lastSyncedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,syncStatus: null == syncStatus ? _self.syncStatus : syncStatus // ignore: cast_nullable_to_non_nullable
as String,
  ));
}

}


/// Adds pattern-matching-related methods to [LocalReadingList].
extension LocalReadingListPatterns on LocalReadingList {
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

@optionalTypeArgs TResult maybeMap<TResult extends Object?>(TResult Function( _LocalReadingList value)?  $default,{required TResult orElse(),}){
final _that = this;
switch (_that) {
case _LocalReadingList() when $default != null:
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

@optionalTypeArgs TResult map<TResult extends Object?>(TResult Function( _LocalReadingList value)  $default,){
final _that = this;
switch (_that) {
case _LocalReadingList():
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

@optionalTypeArgs TResult? mapOrNull<TResult extends Object?>(TResult? Function( _LocalReadingList value)?  $default,){
final _that = this;
switch (_that) {
case _LocalReadingList() when $default != null:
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

@optionalTypeArgs TResult maybeWhen<TResult extends Object?>(TResult Function( String id,  String title,  String description,  bool isOrdered,  ListContentType contentType,  DateTime createdAt,  DateTime updatedAt,  List<LocalReadingListItem> items,  int? metronSourceId,  int? metronArcId,  String? metronAttributionSource,  String? metronAttributionUrl,  String? metronImageUrl,  String? metronListType,  DateTime? lastSyncedAt,  String syncStatus)?  $default,{required TResult orElse(),}) {final _that = this;
switch (_that) {
case _LocalReadingList() when $default != null:
return $default(_that.id,_that.title,_that.description,_that.isOrdered,_that.contentType,_that.createdAt,_that.updatedAt,_that.items,_that.metronSourceId,_that.metronArcId,_that.metronAttributionSource,_that.metronAttributionUrl,_that.metronImageUrl,_that.metronListType,_that.lastSyncedAt,_that.syncStatus);case _:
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

@optionalTypeArgs TResult when<TResult extends Object?>(TResult Function( String id,  String title,  String description,  bool isOrdered,  ListContentType contentType,  DateTime createdAt,  DateTime updatedAt,  List<LocalReadingListItem> items,  int? metronSourceId,  int? metronArcId,  String? metronAttributionSource,  String? metronAttributionUrl,  String? metronImageUrl,  String? metronListType,  DateTime? lastSyncedAt,  String syncStatus)  $default,) {final _that = this;
switch (_that) {
case _LocalReadingList():
return $default(_that.id,_that.title,_that.description,_that.isOrdered,_that.contentType,_that.createdAt,_that.updatedAt,_that.items,_that.metronSourceId,_that.metronArcId,_that.metronAttributionSource,_that.metronAttributionUrl,_that.metronImageUrl,_that.metronListType,_that.lastSyncedAt,_that.syncStatus);case _:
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

@optionalTypeArgs TResult? whenOrNull<TResult extends Object?>(TResult? Function( String id,  String title,  String description,  bool isOrdered,  ListContentType contentType,  DateTime createdAt,  DateTime updatedAt,  List<LocalReadingListItem> items,  int? metronSourceId,  int? metronArcId,  String? metronAttributionSource,  String? metronAttributionUrl,  String? metronImageUrl,  String? metronListType,  DateTime? lastSyncedAt,  String syncStatus)?  $default,) {final _that = this;
switch (_that) {
case _LocalReadingList() when $default != null:
return $default(_that.id,_that.title,_that.description,_that.isOrdered,_that.contentType,_that.createdAt,_that.updatedAt,_that.items,_that.metronSourceId,_that.metronArcId,_that.metronAttributionSource,_that.metronAttributionUrl,_that.metronImageUrl,_that.metronListType,_that.lastSyncedAt,_that.syncStatus);case _:
  return null;

}
}

}

/// @nodoc


class _LocalReadingList implements LocalReadingList {
  const _LocalReadingList({required this.id, required this.title, required this.description, required this.isOrdered, required this.contentType, required this.createdAt, required this.updatedAt, required  List<LocalReadingListItem> items, this.metronSourceId, this.metronArcId, this.metronAttributionSource, this.metronAttributionUrl, this.metronImageUrl, this.metronListType, this.lastSyncedAt, this.syncStatus = "synced"}): _items = items;
  

@override final  String id;
@override final  String title;
@override final  String description;
@override final  bool isOrdered;
@override final  ListContentType contentType;
@override final  DateTime createdAt;
@override final  DateTime updatedAt;
 final  List<LocalReadingListItem> _items;
@override List<LocalReadingListItem> get items {
  if (_items is EqualUnmodifiableListView) return _items;
  // ignore: implicit_dynamic_type
  return EqualUnmodifiableListView(_items);
}

@override final  int? metronSourceId;
@override final  int? metronArcId;
@override final  String? metronAttributionSource;
@override final  String? metronAttributionUrl;
@override final  String? metronImageUrl;
@override final  String? metronListType;
@override final  DateTime? lastSyncedAt;
@override@JsonKey() final  String syncStatus;

/// Create a copy of LocalReadingList
/// with the given fields replaced by the non-null parameter values.
@override @JsonKey(includeFromJson: false, includeToJson: false)
@pragma('vm:prefer-inline')
_$LocalReadingListCopyWith<_LocalReadingList> get copyWith => __$LocalReadingListCopyWithImpl<_LocalReadingList>(this, _$identity);



@override
bool operator ==(Object other) {
    return identical(this, other) || (other.runtimeType == runtimeType&&other is _LocalReadingList&&(identical(other.id, id) || other.id == id)&&(identical(other.title, title) || other.title == title)&&(identical(other.description, description) || other.description == description)&&(identical(other.isOrdered, isOrdered) || other.isOrdered == isOrdered)&&(identical(other.contentType, contentType) || other.contentType == contentType)&&(identical(other.createdAt, createdAt) || other.createdAt == createdAt)&&(identical(other.updatedAt, updatedAt) || other.updatedAt == updatedAt)&&const DeepCollectionEquality().equals(other.items, _items)&&(identical(other.metronSourceId, metronSourceId) || other.metronSourceId == metronSourceId)&&(identical(other.metronArcId, metronArcId) || other.metronArcId == metronArcId)&&(identical(other.metronAttributionSource, metronAttributionSource) || other.metronAttributionSource == metronAttributionSource)&&(identical(other.metronAttributionUrl, metronAttributionUrl) || other.metronAttributionUrl == metronAttributionUrl)&&(identical(other.metronImageUrl, metronImageUrl) || other.metronImageUrl == metronImageUrl)&&(identical(other.metronListType, metronListType) || other.metronListType == metronListType)&&(identical(other.lastSyncedAt, lastSyncedAt) || other.lastSyncedAt == lastSyncedAt)&&(identical(other.syncStatus, syncStatus) || other.syncStatus == syncStatus));
}


@override
int get hashCode {
    return Object.hash(runtimeType,id,title,description,isOrdered,contentType,createdAt,updatedAt,const DeepCollectionEquality().hash(_items),metronSourceId,metronArcId,metronAttributionSource,metronAttributionUrl,metronImageUrl,metronListType,lastSyncedAt,syncStatus);
}

@override
String toString() {
    return 'LocalReadingList(id: $id, title: $title, description: $description, isOrdered: $isOrdered, contentType: $contentType, createdAt: $createdAt, updatedAt: $updatedAt, items: $items, metronSourceId: $metronSourceId, metronArcId: $metronArcId, metronAttributionSource: $metronAttributionSource, metronAttributionUrl: $metronAttributionUrl, metronImageUrl: $metronImageUrl, metronListType: $metronListType, lastSyncedAt: $lastSyncedAt, syncStatus: $syncStatus)';
}


}

/// @nodoc
abstract mixin class _$LocalReadingListCopyWith<$Res> implements $LocalReadingListCopyWith<$Res> {
  factory _$LocalReadingListCopyWith(_LocalReadingList value, $Res Function(_LocalReadingList) _then) = __$LocalReadingListCopyWithImpl;
@override @useResult
$Res call({
 String id, String title, String description, bool isOrdered, ListContentType contentType, DateTime createdAt, DateTime updatedAt, List<LocalReadingListItem> items, int? metronSourceId, int? metronArcId, String? metronAttributionSource, String? metronAttributionUrl, String? metronImageUrl, String? metronListType, DateTime? lastSyncedAt, String syncStatus
});




}
/// @nodoc
class __$LocalReadingListCopyWithImpl<$Res>
    implements _$LocalReadingListCopyWith<$Res> {
  __$LocalReadingListCopyWithImpl(this._self, this._then);

  final _LocalReadingList _self;
  final $Res Function(_LocalReadingList) _then;

/// Create a copy of LocalReadingList
/// with the given fields replaced by the non-null parameter values.
@override @pragma('vm:prefer-inline') $Res call({Object? id = null,Object? title = null,Object? description = null,Object? isOrdered = null,Object? contentType = null,Object? createdAt = null,Object? updatedAt = null,Object? items = null,Object? metronSourceId = freezed,Object? metronArcId = freezed,Object? metronAttributionSource = freezed,Object? metronAttributionUrl = freezed,Object? metronImageUrl = freezed,Object? metronListType = freezed,Object? lastSyncedAt = freezed,Object? syncStatus = null,}) {
  return _then(_LocalReadingList(
id: null == id ? _self.id : id // ignore: cast_nullable_to_non_nullable
as String,title: null == title ? _self.title : title // ignore: cast_nullable_to_non_nullable
as String,description: null == description ? _self.description : description // ignore: cast_nullable_to_non_nullable
as String,isOrdered: null == isOrdered ? _self.isOrdered : isOrdered // ignore: cast_nullable_to_non_nullable
as bool,contentType: null == contentType ? _self.contentType : contentType // ignore: cast_nullable_to_non_nullable
as ListContentType,createdAt: null == createdAt ? _self.createdAt : createdAt // ignore: cast_nullable_to_non_nullable
as DateTime,updatedAt: null == updatedAt ? _self.updatedAt : updatedAt // ignore: cast_nullable_to_non_nullable
as DateTime,items: null == items ? _self._items : items // ignore: cast_nullable_to_non_nullable
as List<LocalReadingListItem>,metronSourceId: freezed == metronSourceId ? _self.metronSourceId : metronSourceId // ignore: cast_nullable_to_non_nullable
as int?,metronArcId: freezed == metronArcId ? _self.metronArcId : metronArcId // ignore: cast_nullable_to_non_nullable
as int?,metronAttributionSource: freezed == metronAttributionSource ? _self.metronAttributionSource : metronAttributionSource // ignore: cast_nullable_to_non_nullable
as String?,metronAttributionUrl: freezed == metronAttributionUrl ? _self.metronAttributionUrl : metronAttributionUrl // ignore: cast_nullable_to_non_nullable
as String?,metronImageUrl: freezed == metronImageUrl ? _self.metronImageUrl : metronImageUrl // ignore: cast_nullable_to_non_nullable
as String?,metronListType: freezed == metronListType ? _self.metronListType : metronListType // ignore: cast_nullable_to_non_nullable
as String?,lastSyncedAt: freezed == lastSyncedAt ? _self.lastSyncedAt : lastSyncedAt // ignore: cast_nullable_to_non_nullable
as DateTime?,syncStatus: null == syncStatus ? _self.syncStatus : syncStatus // ignore: cast_nullable_to_non_nullable
as String,
  ));
}


}

// dart format on
