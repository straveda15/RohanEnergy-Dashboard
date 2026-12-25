// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'models.dart';

// **************************************************************************
// JsonSerializableGenerator
// **************************************************************************

_PortalUser _$PortalUserFromJson(Map<String, dynamic> json) => _PortalUser(
  username: json['username'] as String,
  role: json['role'] as String,
  label: json['label'] as String,
  filter: json['filter'] as Map<String, dynamic>?,
  hiddenPages:
      (json['hidden_pages'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
  org: json['org'] as String?,
  ros:
      (json['ros'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  level: json['level'] as String? ?? '',
  salesAreas:
      (json['sales_areas'] as List<dynamic>?)
          ?.map((e) => e as String)
          .toList() ??
      const <String>[],
  outlet: json['outlet'] as bool? ?? false,
  sapCode: json['sap_code'] as String?,
  distributor: json['distributor'] as bool? ?? false,
  zones:
      (json['zones'] as List<dynamic>?)?.map((e) => e as String).toList() ??
      const <String>[],
  nodelete: json['nodelete'] as bool? ?? false,
);

Map<String, dynamic> _$PortalUserToJson(_PortalUser instance) =>
    <String, dynamic>{
      'username': instance.username,
      'role': instance.role,
      'label': instance.label,
      'filter': instance.filter,
      'hidden_pages': instance.hiddenPages,
      'org': instance.org,
      'ros': instance.ros,
      'level': instance.level,
      'sales_areas': instance.salesAreas,
      'outlet': instance.outlet,
      'sap_code': instance.sapCode,
      'distributor': instance.distributor,
      'zones': instance.zones,
      'nodelete': instance.nodelete,
    };

_AppPage _$AppPageFromJson(Map<String, dynamic> json) =>
    _AppPage(id: json['id'] as String, label: json['label'] as String);

Map<String, dynamic> _$AppPageToJson(_AppPage instance) => <String, dynamic>{
  'id': instance.id,
  'label': instance.label,
};

_SessionInfo _$SessionInfoFromJson(Map<String, dynamic> json) => _SessionInfo(
  user: PortalUser.fromJson(json['user'] as Map<String, dynamic>),
  pages:
      (json['pages'] as List<dynamic>?)
          ?.map((e) => AppPage.fromJson(e as Map<String, dynamic>))
          .toList() ??
      const <AppPage>[],
  mustChangePassword: json['must_change_password'] as bool? ?? false,
);

Map<String, dynamic> _$SessionInfoToJson(_SessionInfo instance) =>
    <String, dynamic>{
      'user': instance.user.toJson(),
      'pages': instance.pages.map((e) => e.toJson()).toList(),
      'must_change_password': instance.mustChangePassword,
    };

_AppVersionInfo _$AppVersionInfoFromJson(Map<String, dynamic> json) =>
    _AppVersionInfo(
      minAppVersion: json['min_app_version'] as String,
      latest: json['latest'] as String,
      updateUrl: json['update_url'] as String? ?? '',
      message: json['message'] as String? ?? '',
    );

Map<String, dynamic> _$AppVersionInfoToJson(_AppVersionInfo instance) =>
    <String, dynamic>{
      'min_app_version': instance.minAppVersion,
      'latest': instance.latest,
      'update_url': instance.updateUrl,
      'message': instance.message,
    };
