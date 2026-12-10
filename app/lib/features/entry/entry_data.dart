import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';
import '../dash/dash_data.dart' show DashFilters;

/// JavaScript parseInt / parseFloat: the number at the start of the text (spaces first are skipped), NaN = null.
num? jsParseInt(Object? v) {
  final m = RegExp(r'^\s*([+-]?\d+)').firstMatch(v == null ? '' : '$v');
  return m == null ? null : int.tryParse(m[1]!) ?? double.tryParse(m[1]!);
}

num? jsParseFloat(Object? v) {
  final s = v == null ? '' : '$v';
  final m = RegExp(r'^\s*([+-]?(?:Infinity|\d+\.?\d*(?:[eE][+-]?\d+)?|\.\d+(?:[eE][+-]?\d+)?))').firstMatch(s);
  if (m == null) return null;
  if (m[1]!.endsWith('Infinity')) return m[1]!.startsWith('-') ? double.negativeInfinity : double.infinity;
  final d = double.parse(m[1]!);
  return d == d.truncateToDouble() && d.abs() < 1e15 ? d.toInt() : d;
}

/// `x || 0` of a parsed number
num orZero(num? n) => n == null || n == 0 || (n is double && n.isNaN) ? 0 : n;

/// The web's fmt(): toLocaleString() in an Indian browser (12,34,567)
String fmtIN(num n) {
  final neg = n < 0;
  final r = n.abs().round().toString();
  if (r.length <= 3) return '${neg ? '-' : ''}$r';
  final last = r.substring(r.length - 3);
  var rest = r.substring(0, r.length - 3);
  final parts = <String>[];
  while (rest.length > 2) {
    parts.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) parts.insert(0, rest);
  return '${neg ? '-' : ''}${parts.join(',')},$last';
}

/// fmtMonth: 2026-07 -> July 2026
String fmtMonthLong(String m) {
  const names = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
  final p = m.split('-');
  final i = p.length > 1 ? int.tryParse(p[1]) : null;
  return i == null || i < 1 || i > 12 ? m : '${names[i - 1]} ${p[0]}';
}

/// The device's date today, YYYY-MM-DD (the web's localToday: the browser's date)
String localToday([DateTime? now]) {
  final d = now ?? DateTime.now();
  return '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
}

/// One sales entry as the web's forms build it (readEntryForm / readAdminForm, the upload rows): the fields add_pending / add / update take.
typedef Entry = Map<String, Object?>;

/// The fields of an entry, in the order of the web's tables.
const entryKeys = ['date', 'outlet', 'roCode', 'district', 'state', 'salesArea', 'ro', 'zone', 'item', 'ea', 'vol',
  'orderStatus', 'invoiceNo', 'invoiceAmount', 'submittedHpcl', 'emailDate', 'vssDate', 'paymentStatus', 'tataPayDate'];

final entryRepositoryProvider = Provider<EntryRepository>((ref) => EntryRepository(ref.watch(apiClientProvider)));

/// api.php (and auth.php for the user manager): the web's own actions; the lists and the upload reading come from app-entry.php.
class EntryRepository {
  EntryRepository(this.api);
  final ApiClient api;

  /// entry_form: the choices of the Data Entry form ([page] 'entry') or of the Admin tab ('admin')
  Future<J> form(String page) async => J(await api.get('api.php', {'action': 'entry_form', 'page': page}));

  /// checkDuplicate for each row: the same outlet, date and volume already exist
  Future<List<bool>> dup(List<Entry> rows) async {
    final j = J(await api.post('api.php', {'action': 'entry_dup', 'rows': [for (final r in rows) {'outlet': r['outlet'], 'date': r['date'], 'vol': r['vol']}]}));
    return [for (final x in (j.m['dup'] as List? ?? const [])) x == true];
  }

  /// The Data Entry "Upload Excel / CSV": the file read on the server as entryProcessFile reads it -> {rows, dup, message}
  Future<J> readUpload(String name, List<int> bytes) async =>
      J(await api.post('api.php', {'action': 'entry_read_upload', 'name': name, 'data': base64Encode(bytes)}));

  /// ro_lookup: the outlet of an RO (SAP) code
  Future<J> lookup(String code) async => J(await api.get('api.php', {'action': 'ro_lookup', 'code': code}));

  // ── Data Entry: submissions for approval ──
  Future<List<J>> myPending() async => J(await api.get('api.php', {'action': 'my_pending'})).list('data');
  Future<void> addPending(Entry row) async => api.post('api.php', {...row, 'action': 'add_pending'});
  Future<void> editPending(int id, Entry row) async => api.post('api.php', {...row, 'action': 'edit_pending', 'id': id});
  Future<void> deletePending(int id) async => api.post('api.php', {'action': 'delete_pending', 'id': id});

  // ── Admin tab ──
  Future<J> adminView(DashFilters f, {int limit = 300}) async => J(await api.get('api.php', {'action': 'admin_view', 'f': f.json, 'limit': '$limit'}));
  Future<int> pendingCount() async => J(await api.get('api.php', {'action': 'pending_count'})).i('count');

  /// "add": a new MIS row -> its id
  Future<int> add(Entry row) async => J(await api.post('api.php', {...row, 'action': 'add'})).i('id');
  Future<void> update(Object id, Entry row) async => api.post('api.php', {...row, 'action': 'update', 'id': id});
  Future<void> delete(Object id) async => api.post('api.php', {'action': 'delete', 'id': id});
  Future<void> saveNote(Object id, String note) async => api.post('api.php', {'action': 'save_note', 'id': id, 'note': note});
  Future<List<J>> targets() async => J(await api.get('api.php', {'action': 'get_targets'})).list('targets');
  Future<void> saveTarget(String month, String scopeType, String scopeValue, int vol) async =>
      api.post('api.php', {'action': 'save_target', 'month': month, 'scope_type': scopeType, 'scope_value': scopeValue, 'target_vol': vol});

  /// audit_log: the last 100 changes (an empty list when there is none / no access, as the web shows "No log entries")
  Future<List<J>> audit() async {
    final j = J(await api.get('api.php', {'action': 'audit_log', 'limit': '100'}));
    return j.b('ok') ? j.list('log') : const [];
  }

  // ── the user account manager (auth.php) ──
  /// list_users: username -> the account, in the server's order
  Future<List<(String, J)>> users() async {
    final m = J(await api.get('auth.php', {'action': 'list_users'})).m['users'];
    return m is Map ? [for (final e in m.entries) ('${e.key}', J.of(e.value))] : const [];
  }

  Future<void> updateAccess(Map<String, Object?> body) async => api.post('auth.php', {...body, 'action': 'update_user_access'});
  Future<void> setPassword(String username, String password) async =>
      api.post('auth.php', {'action': 'update_user_password', 'username': username, 'password': password});
  Future<void> addUser(Map<String, Object?> body) async => api.post('auth.php', {...body, 'action': 'add_user'});
  Future<void> deleteUser(String username) async => api.post('auth.php', {'action': 'delete_user', 'username': username});
}

/// The Data Entry templates (the web keeps them in the browser, localStorage "hpcl_entry_tpls"; here on the phone).
class EntryTemplates {
  EntryTemplates([FlutterSecureStorage? s]) : _s = s ?? const FlutterSecureStorage();
  final FlutterSecureStorage _s;
  static const key = 'hpcl_entry_tpls';

  Future<List<Map<String, Object?>>> load() async {
    try {
      final v = jsonDecode(await _s.read(key: key) ?? '[]');
      return v is List ? [for (final x in v) if (x is Map) x.cast<String, Object?>()] : [];
    } catch (_) {
      return [];
    }
  }

  Future<void> save(List<Map<String, Object?>> t) => _s.write(key: key, value: jsonEncode(t));
}

final entryTemplatesProvider = Provider<EntryTemplates>((ref) => EntryTemplates());
