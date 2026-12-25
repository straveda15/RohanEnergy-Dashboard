import 'package:freezed_annotation/freezed_annotation.dart';

part 'models.freezed.dart';
part 'models.g.dart';

/// The signed-in account, exactly as auth.php stores it (`user` of login / check / token_issue). Display only:
/// what the user may do is decided by the server on every call.
@freezed
abstract class PortalUser with _$PortalUser {
  const factory PortalUser({
    required String username,
    required String role,
    required String label,
    Map<String, dynamic>? filter,
    @Default(<String>[]) List<String> hiddenPages,
    String? org,
    @Default(<String>[]) List<String> ros,
    @Default('') String level,
    @Default(<String>[]) List<String> salesAreas,
    @Default(false) bool outlet,
    String? sapCode,

    /// A Distributor (its own table; signs in on the Rohan Energy tab). The app shows it like the web does: as a read-only Rohan Regional Officer
    /// of its area for the portal pages, plus its own Purchase Order pages.
    @Default(false) bool distributor,
    @Default(<String>[]) List<String> zones,

    /// The "Admin" account type: a Rohan Energy Super Admin who cannot delete (the server refuses every delete; the app does not offer them).
    @Default(false) bool nodelete,
  }) = _PortalUser;

  factory PortalUser.fromJson(Map<String, dynamic> json) => _$PortalUserFromJson(json);
}

/// One page (tab) the server says this user has: auth.php `pages`.
@freezed
abstract class AppPage with _$AppPage {
  const factory AppPage({required String id, required String label}) = _AppPage;

  factory AppPage.fromJson(Map<String, dynamic> json) => _$AppPageFromJson(json);
}

/// auth.php `check` (and the user part of token_issue / token_refresh).
@freezed
abstract class SessionInfo with _$SessionInfo {
  const factory SessionInfo({
    required PortalUser user,
    @Default(<AppPage>[]) List<AppPage> pages,
    @Default(false) bool mustChangePassword,
  }) = _SessionInfo;

  factory SessionInfo.fromJson(Map<String, dynamic> json) => _$SessionInfoFromJson(json);
}

/// app.php `app_version`.
@freezed
abstract class AppVersionInfo with _$AppVersionInfo {
  const factory AppVersionInfo({
    required String minAppVersion,
    required String latest,
    @Default('') String updateUrl,
    @Default('') String message,
  }) = _AppVersionInfo;

  factory AppVersionInfo.fromJson(Map<String, dynamic> json) => _$AppVersionInfoFromJson(json);
}

/// The sign-in tabs of the portal.
enum LoginOrg {
  rohan('Rohan Energy'),
  hpcl('HPCL'),
  sap('SAP No.');

  const LoginOrg(this.label);
  final String label;
}
