import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The app sign-in, as issued by app.php (token_issue / token_refresh).
class Tokens {
  const Tokens({required this.access, required this.refresh, required this.csrf});
  final String access;
  final String refresh;
  final String csrf;
}

/// Where the tokens live between app starts. Production: the iOS Keychain / Android Keystore (never plain preferences).
abstract class TokenStore {
  Future<Tokens?> read();
  Future<void> write(Tokens t);
  Future<void> clear();

  /// The sign-in tab used last time (the web remembers it too): rohan | hpcl | sap.
  Future<String?> readLoginOrg();
  Future<void> writeLoginOrg(String org);

  /// Small choices kept on this phone (e.g. the pages of the bottom bar). null removes one.
  Future<String?> readPref(String key);
  Future<void> writePref(String key, String? value);
}

class SecureTokenStore implements TokenStore {
  SecureTokenStore([FlutterSecureStorage? storage]) : _s = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;

  static const _kAccess = 'access_token', _kRefresh = 'refresh_token', _kCsrf = 'csrf', _kOrg = 'login_org';

  // Cached so every request does not go to the Keychain.
  Tokens? _cache;
  bool _loaded = false;

  @override
  Future<Tokens?> read() async {
    if (_loaded) return _cache;
    final a = await _s.read(key: _kAccess), r = await _s.read(key: _kRefresh), c = await _s.read(key: _kCsrf);
    _cache = (a != null && r != null && c != null) ? Tokens(access: a, refresh: r, csrf: c) : null;
    _loaded = true;
    return _cache;
  }

  @override
  Future<void> write(Tokens t) async {
    _cache = t;
    _loaded = true;
    await _s.write(key: _kAccess, value: t.access);
    await _s.write(key: _kRefresh, value: t.refresh);
    await _s.write(key: _kCsrf, value: t.csrf);
  }

  @override
  Future<void> clear() async {
    _cache = null;
    _loaded = true;
    await _s.delete(key: _kAccess);
    await _s.delete(key: _kRefresh);
    await _s.delete(key: _kCsrf);
  }

  @override
  Future<String?> readLoginOrg() => _s.read(key: _kOrg);

  @override
  Future<void> writeLoginOrg(String org) => _s.write(key: _kOrg, value: org);

  @override
  Future<String?> readPref(String key) => _s.read(key: 'pref_$key');

  @override
  Future<void> writePref(String key, String? value) => value == null ? _s.delete(key: 'pref_$key') : _s.write(key: 'pref_$key', value: value);
}

/// For tests.
class MemoryTokenStore implements TokenStore {
  MemoryTokenStore([this.tokens]);
  Tokens? tokens;
  String? org;
  @override
  Future<Tokens?> read() async => tokens;
  @override
  Future<void> write(Tokens t) async => tokens = t;
  @override
  Future<void> clear() async => tokens = null;
  @override
  Future<String?> readLoginOrg() async => org;
  @override
  Future<void> writeLoginOrg(String o) async => org = o;
  final prefs = <String, String>{};
  @override
  Future<String?> readPref(String key) async => prefs[key];
  @override
  Future<void> writePref(String key, String? value) async => value == null ? prefs.remove(key) : prefs[key] = value;
}
