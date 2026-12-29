import 'dart:io' show Platform;

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/storage/token_store.dart';
import 'models.dart';

/// Sign-in, session check, password change, sign-out and the app-version gate (auth.php + app.php).
class AuthRepository {
  AuthRepository(this.api);
  final ApiClient api;

  TokenStore get store => api.store;

  /// The web's sign-in (auth.php login, every tab) followed by app.php token_issue with that session: the sign-in rules stay on the server.
  Future<SessionInfo> signIn(LoginOrg org, String username, String password) async {
    final login = await api.raw('POST', 'auth.php',
        query: {'action': 'login'}, body: {'action': 'login', 'username': username, 'password': password, 'org': org.name});
    final lj = ApiClient.envelope(login);
    final cookie = login.phpSession;
    if (cookie == null) throw const ApiException('The server did not start a session. Please try again.');

    final issue = await api.raw('POST', 'app.php',
        query: {'action': 'token_issue'},
        body: {'action': 'token_issue', 'csrf': lj['csrf'], 'device': _deviceName(), 'platform': Platform.isIOS ? 'ios' : 'android'},
        cookie: 'PHPSESSID=$cookie');
    final ij = ApiClient.envelope(issue);
    await store.write(Tokens(access: '${ij['access_token']}', refresh: '${ij['refresh_token']}', csrf: '${ij['csrf']}'));
    await store.writeLoginOrg(org.name);
    return _session(ij);
  }

  /// auth.php check with the stored token: who is signed in, their pages, whether the password must change.
  Future<SessionInfo> check() async => _session(await api.get('auth.php', {'action': 'check'}));

  Future<bool> hasTokens() async => await store.read() != null;

  /// Changes the signed-in user's own password. The server keeps this device signed in and ends the account's other app sessions.
  Future<void> changePassword(String current, String next, {bool distributor = false}) async {
    if (distributor) {
      // a Distributor's password is in its own table (distributor.php po_password)
      await api.post('orders.php', {'action': 'po_password', 'current': current, 'password': next});
      return;
    }
    await api.post('auth.php', {'action': 'change_password', 'current_password': current, 'new_password': next});
  }

  /// Ends the sign-in on the server (best effort) and forgets the tokens.
  Future<void> signOut() async {
    try {
      if (await hasTokens()) await api.post('app.php', {'action': 'token_revoke'});
    } catch (_) {
      // offline or already revoked: the tokens are forgotten anyway
    }
    await store.clear();
  }

  /// Push notifications for this account go to this phone from now on (app.php device_register).
  Future<void> registerDevice(String fcmToken, String appVersion) async {
    await api.post('app.php', {'action': 'device_register', 'fcm_token': fcmToken, 'platform': Platform.isIOS ? 'ios' : 'android', 'app_version': appVersion});
  }

  /// Asks the server to notify this account's phones; { server_on, registered, phones, sent, why }.
  Future<Map<String, dynamic>> pushTest() => api.post('app.php', {'action': 'push_test'});

  Future<AppVersionInfo> appVersion() async {
    final r = await api.raw('GET', 'app.php', query: {'action': 'app_version', 'platform': Platform.isIOS ? 'ios' : 'android'});
    return AppVersionInfo.fromJson(ApiClient.envelope(r));
  }

  Future<LoginOrg> lastLoginOrg() async {
    final o = await store.readLoginOrg();
    return LoginOrg.values.firstWhere((e) => e.name == o, orElse: () => LoginOrg.rohan);
  }

  static SessionInfo _session(Map<String, dynamic> j) {
    try {
      final s = SessionInfo.fromJson(j);
      final u = s.user;
      if (u.distributor) {
        // as distributor.js distEnter: the portal pages are the Rohan Regional Officer's, read only, for the Distributor's zone
        return s.copyWith(user: u.copyWith(role: 'zone', org: 'rohan', level: 'regional', filter: {'zone': u.zones.isEmpty ? '' : u.zones.first}));
      }
      return s;
    } catch (e) {
      throw ApiException('The server sent an unexpected answer. Please update the app or try again later.\n($e)');
    }
  }

  static String _deviceName() {
    final os = Platform.isIOS ? 'iOS' : 'Android';
    final v = Platform.operatingSystemVersion;
    final s = '$os $v';
    return s.length > 150 ? s.substring(0, 150) : s;
  }
}
