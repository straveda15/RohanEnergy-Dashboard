// Contract check for the Rohan portal backend: every seed role in cookie mode (the web) AND token mode (the app).
//
//   cd main && dart run tools/contract_check/bin/contract_check.dart [options]
//
//   --base URL        portal root (default http://127.0.0.1:8100)
//   --write           also run the self-cleaning write flow (create draft -> validation error -> delete). Dev DB only.
//   --shapes FILE     write the observed response shapes (keys + types, no values) to FILE for docs/api-contract.md
//   --allow-host H    allow a host other than localhost / 10.0.2.2 (e.g. the staging subdomain). Never production.
//   --fixtures        first create the dev-only test accounts the seed lacks (HPCL Super Admin, Regional Officer, 2 outlet logins),
//                     through the portal's own admin actions. Safe to repeat. Dev DB only (reset.sh removes them).
//   --mode M          cookie | token | both (default both)
//   --e2e             also run the order life cycle across roles (create, submit, approve / reject, resubmit, confirm payment) the web's way
//                     and the app's way, and compare the end states. Leaves approved orders in the dev database (reset.sh clears them).
//
// Exit code 0 = every check passed. Uses the seed logins of README.txt, which exist only on dev / staging copies.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// ── seed logins (README.txt "TEST LOGINS"): [username, password, sign-in tab, expected role] ─────────────────────────────
const seeds = <List<String>>[
  ['superadmin', 'Admin#12345', 'rohan', 'admin'],
  ['cz_manager', 'Legacy#12345', 'rohan', 'legacy'],
  ['rohan_c1', 'Rohan#12345', 'rohan', 'rohan_zone'],
  ['rohan_c2', 'Rohan#12345', 'rohan', 'rohan_zone'],
  ['rohan_e1', 'Rohan#12345', 'rohan', 'rohan_zone'],
  ['rohan_n1', 'Rohan#12345', 'rohan', 'rohan_zone'],
  ['hpcl_c1', 'Hpcl#12345', 'hpcl', 'hpcl_zone'],
  ['hpcl_c2', 'Hpcl#12345', 'hpcl', 'hpcl_zone'],
  ['hpcl_e1', 'Hpcl#12345', 'hpcl', 'hpcl_zone'],
];

// ── dev-only fixtures (--fixtures): roles the seed does not have ───────────────────────────────────────────────────────────
const fxPass = 'Fixture#2026';
const fixtures = <List<String>>[
  ['fx_hsuper', fxPass, 'hpcl', 'hpcl_super'],
  ['fx_rohan_ro', fxPass, 'rohan', 'rohan_regional'],
  ['41000048', fxPass, 'sap', 'outlet'],
  ['41000049', 'fxruleoutlet_123', 'sap', 'outlet_rule'],   // made without a password: gets the "name_123" rule password -> must change
];

/// The pages each role sees on the web (index.html + orders.js), in order. auth.php "check" must return exactly these.
const expectedPages = <String, List<String>>{
  'admin': ['dashboard', 'rawdata', 'mis', 'admin', 'approvals', 'allorders', 'returns', 'neworder', 'inventory', 'foc', 'sap', 'roreport', 'perms', 'zones', 'outlets'],
  'legacy': ['dashboard', 'rawdata', 'mis'],
  'rohan_zone': ['dashboard', 'rawdata', 'neworder', 'myorders', 'approvals', 'returns', 'sap', 'team', 'roreport', 'mis'],
  'hpcl_zone': ['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'team', 'roreport', 'outlets', 'mis'],
  'hpcl_super': ['dashboard', 'rawdata', 'mis', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'roreport', 'zones', 'outlets'],
  'rohan_regional': ['dashboard', 'rawdata', 'neworder', 'myorders', 'approvals', 'returns', 'sap', 'mis'],
  'outlet': ['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'officers', 'mis'],
  'outlet_rule': ['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'officers', 'mis'],
};
/// Signed in with a published / rule-based password -> the app must force a password change.
bool expectMustChange(List<String> seed) => seed[1] != fxPass;

// ── shapes (docs/api-contract.md). Type codes: s=string, i=int, n=num, b=bool, l=list, m=map, ?=nullable, *=any ──────────
const userShape = {
  'username': 's', 'role': 's', 'label': 's', 'filter': 'm?', 'hidden_cols': 'l', 'org': 's?', 'ros': 'l', 'level': 's', 'sales_areas': 'l',
};
const errorShape = {'ok': 'b', 'error': 's'};
const orderShape = {
  'id': 'i', 'ref': 's', 'status': 's', 'delivery_stage': 's', 'doc_type': 's', 'order_date': 's', 'zone': 's', 'state': 's?', 'ro': 's?',
  'sap_code': 's?', 'outlet': 's?', 'total_ea': 'i', 'total_vol': 'i', 'items': 'l', 'created_by': 's', 'approvers_label': 's',
  'tax_inv': 'b', 'invoice_mode': 's', 'has_receipt': 'b', 'has_invoice_file': 'b', 'pay': 'm?', 'ret': 'm?', 'direct': 'b', 'decided_org': 's',
};
const itemShape = {'item': 's', 'ea': 'i', 'vol': 'i', 'rate': 'n?', 'gst': 'n?', 'foc': 'i', 'paid': 'i?'};
const metaShape = {
  'ok': 'b', 'me': 'm', 'zones': '*', 'items': 'l', 'products': 'l', 'foc': '*', 'min_order': 'm', 'prices': '*', 'perms': 'm',
  'stock': 'l', 'stock_enabled': 'b', 'pod': 'm', 'receipt': 'm', 'counts': 'm', 'awaiting': 'm', 'month': 'm', 'ret': 'm',
};
const meShape = {'username': 's', 'label': 's', 'kind': 's', 'level': 's', 'hsuper': 'b', 'org': 's', 'role_name': 's'};
const permsShape = {'hpcl_edit_rates': 'b', 'auto_invoice': 'b', 'hpcl_receipt': 'b', 'payment_step': 'b', 'hpcl_tax_invoice': 'b'};
const tokenShape = {
  'ok': 'b', 'access_token': 's', 'refresh_token': 's', 'token_type': 's', 'expires_in': 'i', 'refresh_expires_in': 'i', 'csrf': 's', 'user': 'm',
  'pages': 'l', 'must_change_password': 'b',
};
const canShape = {
  'edit': 'b', 'correct': 'b', 'submit': 'b', 'delete': 'b', 'decide': 'b', 'pay_confirm': 'b', 'pay_reject': 'b',
  'upload_receipt': 'b', 'upload_pod': 'b', 'upload_invoice': 'b', 'return_request': 'b', 'sales_order': 'b', 'tax_invoice': 'b', 'edit_invoice': 'b',
};
const quoteShape = {
  'date': 's', 'date_editable': 'b', 'date_error': 's?', 'sap_fixed': 'b', 'outlet': 'm?', 'sap_error': 's?', 'lines': 'l', 'totals': 'm',
  'submit_errors': 'm', 'can_submit': 'b', 'approvers_text': 's', 'final_on_submit': 'b',
};
const quoteLineShape = {
  'item': 's', 'unit': 's', 'per_carton': 'i', 'litres_per_ea': 'i', 'qty': 'i?', 'paid': 'i', 'foc': 'i', 'ea': 'i', 'vol': 'i', 'dlp': 'n?', 'amount': 'n?',
  'min': 'i', 'available': 'i?', 'error': 's?', 'min_error': 's?',
};
const eventShape = {'action': 's', 'from_status': 's?', 'to_status': 's', 'user_label': 's', 'created_at': 's'};

// ── tiny test harness ─────────────────────────────────────────────────────────────────────────────────────────────────────
var passed = 0;
final failures = <String>[];
final observed = <String, Map<String, String>>{};

void check(bool ok, String name, [String detail = '']) {
  if (ok) {
    passed++;
  } else {
    failures.add('$name${detail.isEmpty ? '' : ': $detail'}');
    stdout.writeln('  FAIL $name${detail.isEmpty ? '' : ' -> $detail'}');
  }
}

String typeOf(Object? v) => switch (v) {
      null => 'null',
      String _ => 's',
      bool _ => 'b',
      int _ => 'i',
      double _ => 'n',
      List _ => 'l',
      Map _ => 'm',
      _ => '?',
    };

bool typeMatches(String want, Object? v) {
  if (want == '*') return true;
  final nullable = want.endsWith('?');
  final base = nullable ? want.substring(0, want.length - 1) : want;
  if (v == null) return nullable;
  final t = typeOf(v);
  if (base == 'n') return t == 'i' || t == 'n';
  return t == base;
}

/// Asserts every key of [shape] is present with the right type. Extra keys are fine (the app ignores unknown keys).
void expectShape(String name, Object? json, Map<String, String> shape) {
  if (json is! Map) {
    check(false, name, 'expected an object, got ${typeOf(json)}');
    return;
  }
  observed.putIfAbsent(name, () => {for (final e in json.entries) e.key.toString(): typeOf(e.value)});
  for (final e in shape.entries) {
    if (!json.containsKey(e.key)) {
      check(false, name, 'missing key "${e.key}"');
    } else {
      check(typeMatches(e.value, json[e.key]), '$name.${e.key}', 'want ${e.value}, got ${typeOf(json[e.key])}');
    }
  }
}

// ── HTTP session with a cookie jar (PHPSESSID) ────────────────────────────────────────────────────────────────────────────
class Res {
  Res(this.status, this.body, this.contentType);
  final int status;
  final String body;
  final String contentType;
  Object? get json {
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }
}

class Session {
  Session(this.base);
  final Uri base;
  final _client = HttpClient()..connectionTimeout = const Duration(seconds: 10);
  final _cookies = <String, String>{};
  String csrf = '';
  String? bearer;          // token mode: sent as "Authorization: Bearer ..." and no cookies are kept
  String refresh = '';
  String bearerHeader = HttpHeaders.authorizationHeader;

  Future<Res> get(String path, [Map<String, String> q = const {}]) => _send('GET', path, q, null);
  Future<Res> post(String path, Map<String, Object?> body, {bool withCsrf = true}) =>
      _send('POST', path, {}, {...body, if (withCsrf) 'csrf': csrf});

  Future<Res> _send(String method, String path, Map<String, String> q, Map<String, Object?>? body) async {
    final uri = base.resolve(path).replace(queryParameters: q.isEmpty ? null : q);
    final req = await _client.openUrl(method, uri);
    if (bearer != null) {
      req.headers.set(bearerHeader, 'Bearer $bearer');
    } else if (_cookies.isNotEmpty) {
      req.headers.set(HttpHeaders.cookieHeader, _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '));
    }
    if (body != null) {
      req.headers.contentType = ContentType.json;
      req.write(jsonEncode(body));
    }
    final res = await req.close();
    if (bearer == null) {
      for (final c in res.cookies) {
        _cookies[c.name] = c.value;
      }
    } else {
      check(res.headers[HttpHeaders.setCookieHeader] == null, 'token mode: no cookie is sent ($path)');
    }
    final text = await res.transform(utf8.decoder).join();
    return Res(res.statusCode, text, res.headers.contentType?.mimeType ?? '');
  }

  /// multipart/form-data POST (the web's upload: fields + one file "file").
  Future<Res> upload(String path, Map<String, String> fields, String filename, List<int> bytes, {bool withCsrf = true}) async {
    final b = '----cc${DateTime.now().microsecondsSinceEpoch}';
    final body = BytesBuilder();
    void add(String x) => body.add(utf8.encode(x));
    for (final e in {...fields, if (withCsrf) 'csrf': csrf}.entries) {
      add('--$b\r\nContent-Disposition: form-data; name="${e.key}"\r\n\r\n${e.value}\r\n');
    }
    add('--$b\r\nContent-Disposition: form-data; name="file"; filename="$filename"\r\nContent-Type: application/octet-stream\r\n\r\n');
    body.add(bytes);
    add('\r\n--$b--\r\n');
    final uri = base.resolve(path).replace(queryParameters: {'action': fields['action']!});
    final req = await _client.openUrl('POST', uri);
    if (bearer != null) {
      req.headers.set(bearerHeader, 'Bearer $bearer');
    } else if (_cookies.isNotEmpty) {
      req.headers.set(HttpHeaders.cookieHeader, _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '));
    }
    req.headers.set(HttpHeaders.contentTypeHeader, 'multipart/form-data; boundary=$b');
    final data = body.takeBytes();
    req.contentLength = data.length;
    req.add(data);
    final res = await req.close();
    final text = await res.transform(utf8.decoder).join();
    return Res(res.statusCode, text, res.headers.contentType?.mimeType ?? '');
  }

  /// GET returning the raw bytes (file downloads).
  Future<(int, List<int>, String)> bytes(String path, Map<String, String> q) async {
    final req = await _client.openUrl('GET', base.resolve(path).replace(queryParameters: q));
    if (bearer != null) {
      req.headers.set(bearerHeader, 'Bearer $bearer');
    } else if (_cookies.isNotEmpty) {
      req.headers.set(HttpHeaders.cookieHeader, _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '));
    }
    final res = await req.close();
    final out = <int>[];
    await for (final c in res) {
      out.addAll(c);
    }
    return (res.statusCode, out, res.headers.contentType?.mimeType ?? '');
  }

  void close() => _client.close(force: true);
}

/// A small, real PDF (the server checks the content, not only the name).
List<int> tinyPdf(String text) => utf8.encode('%PDF-1.4\n1 0 obj<</Type/Catalog/Pages 2 0 R>>endobj 2 0 obj<</Type/Pages/Kids[3 0 R]/Count 1>>endobj '
    '3 0 obj<</Type/Page/Parent 2 0 R/MediaBox[0 0 200 100]>>endobj\n% $text\ntrailer<</Root 1 0 R>>\n%%EOF\n');
String code(Res r) => '${(r.json as Map?)?['code']}';

// ── checks ───────────────────────────────────────────────────────────────────────────────────────────────────────────────
Future<void> anonymousChecks(Uri base) async {
  stdout.writeln('anonymous');
  final s = Session(base);
  var r = await s.get('orders.php', {'action': 'meta'});
  check(r.status == 401, 'anon orders.meta -> 401', 'got ${r.status}');
  expectShape('error(401)', r.json, errorShape);

  r = await s.get('auth.php', {'action': 'check'});
  check(r.status == 200 && (r.json as Map?)?['ok'] == false, 'anon auth.check -> {ok:false}', r.body);

  r = await s.post('auth.php', {'action': 'login', 'username': 'rohan_c1', 'password': 'wrong-password', 'org': 'rohan'}, withCsrf: false);
  check(r.status == 401, 'login bad password -> 401', 'got ${r.status}');
  expectShape('error(login)', r.json, errorShape);

  r = await s.post('auth.php', {'action': 'login', 'username': 'rohan_c1', 'password': 'Rohan#12345', 'org': 'hpcl'}, withCsrf: false);
  check(r.status == 401, 'login wrong org tab -> 401', 'got ${r.status}');

  r = await s.post('auth.php', {'action': 'login', 'username': '', 'password': ''}, withCsrf: false);
  check(r.status == 400, 'login empty -> 400', 'got ${r.status}');
  s.close();
}

Future<Session?> login(Uri base, List<String> seed) async {
  final s = Session(base);
  final r = await s.post('auth.php', {'action': 'login', 'username': seed[0], 'password': seed[1], 'org': seed[2]}, withCsrf: false);
  final j = r.json;
  check(r.status == 200 && j is Map && j['ok'] == true, '${seed[0]} login', 'HTTP ${r.status} ${r.body.length > 200 ? r.body.substring(0, 200) : r.body}');
  if (j is! Map || j['ok'] != true) return null;
  expectShape('auth.login', j, {'ok': 'b', 'user': 'm', 'csrf': 's'});
  expectShape('auth.login.user', j['user'], userShape);
  check(RegExp(r'^[0-9a-f]{64}$').hasMatch('${j['csrf']}'), '${seed[0]} csrf is 64 hex');
  s.csrf = '${j['csrf']}';
  return s;
}

/// App sign-in: auth.php login (cookie) -> app.php token_issue -> a session that only uses the bearer token.
Future<Session?> tokenLogin(Uri base, List<String> seed, {int? ttl, String device = 'contract_check'}) async {
  final s = await login(base, seed);
  if (s == null) return null;
  final r = await s.post('app.php', {'action': 'token_issue', 'device': device, 'platform': 'android', if (ttl != null) 'access_ttl': ttl});
  check(r.status == 200, '${seed[0]} token_issue -> 200', 'got ${r.status} ${r.body}');
  final j = r.json as Map? ?? {};
  expectShape('app.token_issue', j, tokenShape);
  expectShape('app.token_issue.user', j['user'], userShape);
  // the cookie session of the sign-in is ended by token_issue
  final old = await s.get('orders.php', {'action': 'meta'});
  check(old.status == 401, '${seed[0]} cookie session ended after token_issue', 'got ${old.status}');
  final t = Session(base)
    ..bearer = '${j['access_token']}'
    ..refresh = '${j['refresh_token']}'
    ..csrf = '${j['csrf']}';
  s.close();
  return t;
}

List<String> pageIds(Object? pages) => [for (final p in (pages as List? ?? [])) '${(p as Map)['id']}'];

Future<void> roleChecks(Uri base, List<String> seed, {required bool write, required bool token}) async {
  final who = seed[0], role = seed[3];
  stdout.writeln('$who ($role, ${token ? 'token' : 'cookie'})');
  final s = token ? await tokenLogin(base, seed) : await login(base, seed);
  if (s == null) return;

  var r = await s.get('auth.php', {'action': 'check'});
  expectShape('auth.check', r.json, {'ok': 'b', 'user': 'm', 'csrf': 's', 'pages': 'l', 'must_change_password': 'b'});
  check((r.json as Map?)?['csrf'] == s.csrf, '$who check returns the same csrf');
  final pages = pageIds((r.json as Map?)?['pages']);
  check(pages.join(',') == expectedPages[role]!.join(','), '$who pages match the web', 'got $pages');
  check((r.json as Map?)?['must_change_password'] == expectMustChange(seed), '$who must_change_password == ${expectMustChange(seed)}');

  r = await s.get('orders.php', {'action': 'meta'});
  if (role == 'legacy') {
    check(r.status == 403, '$who orders.meta -> 403 (no order access)', 'got ${r.status}');
    expectShape('error(403)', r.json, errorShape);
    await logoutChecks(s, who);
    return;
  }
  check(r.status == 200, '$who orders.meta -> 200', 'got ${r.status}');
  final meta = r.json as Map? ?? {};
  expectShape('orders.meta', meta, metaShape);
  expectShape('orders.meta.me', meta['me'], meShape);
  expectShape('orders.meta.perms', meta['perms'], permsShape);
  expectShape('orders.meta.min_order', meta['min_order'], {'ea': 'i', 'ctn': 'i', 'max': 'i'});
  expectShape('orders.meta.receipt', meta['receipt'], {'max_bytes': 'i', 'types': 'l', 'required': 'b'});
  final kind = (meta['me'] as Map?)?['kind'];
  final wantKind = {'admin': 'admin', 'rohan_zone': 'rohan', 'hpcl_zone': 'hpcl', 'hpcl_super': 'admin', 'rohan_regional': 'rohan', 'outlet': 'hpcl', 'outlet_rule': 'hpcl'}[role];
  check(kind == wantKind, '$who meta.me.kind == $wantKind', 'got $kind');

  r = await s.get('orders.php', {'action': 'list'});
  check(r.status == 200, '$who orders.list -> 200', 'got ${r.status}');
  final orders = ((r.json as Map?)?['orders'] as List?) ?? [];
  for (final o in orders.take(3)) {
    expectShape('order.can', (o as Map)['can'], canShape);
    check(o['can']['decide'] == o['can_decide'], '$who can.decide = can_decide');
    expectShape('order', o, orderShape);
    for (final it in (o['items'] as List? ?? []).take(2)) {
      expectShape('order.items[]', it, itemShape);
    }
  }
  for (final q in [
    {'status': 'pending'},
    {'awaiting': '1'},
    {'q': 'RE-ORD'},
  ]) {
    r = await s.get('orders.php', {'action': 'list', ...q});
    check(r.status == 200 && (r.json as Map?)?['orders'] is List, '$who orders.list $q');
  }
  // paging (app): pages of 7 put together = the start of the unpaged list, in the same order
  final paged = <Object?>[];
  for (var off = 0, more = true; more && off < 21; off += 7) {
    r = await s.get('orders.php', {'action': 'list', 'limit': '7', 'offset': '$off'});
    final j = r.json as Map? ?? {};
    if (off == 0) expectShape('orders.list(paged)', j, {'ok': 'b', 'orders': 'l', 'has_more': 'b', 'offset': 'i', 'limit': 'i'});
    paged.addAll([for (final o in (j['orders'] as List? ?? [])) (o as Map)['id']]);
    more = j['has_more'] == true;
  }
  final unpaged = [for (final o in orders) (o as Map)['id']];
  check(paged.length == (unpaged.length < paged.length ? unpaged.length : paged.length) && paged.join(',') == unpaged.take(paged.length).join(','),
      '$who paging = unpaged order', 'paged ${paged.length}');
  if (write) await capsProbes(s, who, orders);
  await docChecks(s, who, orders, token: token);
  await phase7Checks(s, who, role, token: token);
  await phase8Checks(s, who, role, meta, orders, token: token);

  r = await s.get('orders.php', {'action': 'list', 'status': 'bogus'});
  check(r.status == 400, '$who orders.list bad status -> 400', 'got ${r.status}');

  if (orders.isNotEmpty) {
    final id = '${(orders.first as Map)['id']}';
    r = await s.get('orders.php', {'action': 'get', 'id': id});
    check(r.status == 200, '$who orders.get -> 200', 'got ${r.status}');
    final o = (r.json as Map?)?['order'];
    expectShape('orders.get.order', o, {...orderShape, 'events': 'l', 'pod': 'm?', 'receipt': 'm?', 'invoice_file': 'm?', 'approvers': 'l'});
    for (final e in (((o as Map?)?['events']) as List? ?? []).take(2)) {
      expectShape('orders.get.order.events[]', e, eventShape);
    }
    // download of a visible order: gets past sign-in and the visibility check -> the file itself, or "no ... has been uploaded"
    r = await s.get('orders.php', {'action': 'file_download', 'id': id, 'kind': 'payment'});
    final gotFile = r.status == 200 && r.contentType != 'application/json' && r.body.isNotEmpty;
    final noFile = r.status == 404 && '${(r.json as Map?)?['error']}'.contains('uploaded');
    check(gotFile || noFile, '$who file_download of a visible order reaches the file (or "none uploaded")', 'got ${r.status} ${r.contentType} ${r.body.length > 80 ? r.body.substring(0, 80) : r.body}');
  }
  r = await s.get('orders.php', {'action': 'get', 'id': '999999999'});
  check(r.status == 404, '$who orders.get unknown -> 404', 'got ${r.status}');

  r = await s.get('orders.php', {'action': 'history'});
  expectShape('orders.history', r.json, {'ok': 'b', 'events': 'l'});
  r = await s.get('orders.php', {'action': 'profile'});
  expectShape('orders.profile', r.json, {'ok': 'b', 'profile': 'm'});
  expectShape('orders.profile.profile', (r.json as Map?)?['profile'], {'name': 's', 'username': 's', 'org_name': 's', 'role_name': 's', 'sap_count': 'i'});
  r = await s.get('orders.php', {'action': 'return_list'});
  expectShape('orders.return_list', r.json, {'ok': 'b', 'returns': 'l', 'can_decide': 'b'});
  r = await s.get('orders.php', {'action': 'ro_report'});
  if (expectedPages[role]!.contains('roreport')) {
    check(r.status == 200, '$who orders.ro_report -> 200', 'got ${r.status}');
  } else {
    check(r.status == 403, '$who orders.ro_report -> 403 (no RO Report page)', 'got ${r.status}');
  }
  r = await s.get('orders.php', {'action': 'file_download', 'id': '999999999', 'kind': 'payment'});
  check(r.status == 404 && r.contentType == 'application/json', '$who file_download unknown -> 404 JSON', 'got ${r.status} ${r.contentType}');
  r = await s.get('orders.php', {'action': 'sap_list'});
  expectShape('orders.sap_list', r.json, {'ok': 'b', 'rows': 'l', 'total': 'i', 'page': 'i', 'pages': 'i'});
  final sapRows = ((r.json as Map?)?['rows'] as List?) ?? [];

  // CSRF: a POST without the token is refused; with it, the request reaches the action (deleting order 0 -> 409 not your draft)
  r = await s.post('orders.php', {'action': 'delete', 'id': 0}, withCsrf: false);
  check(r.status == 403, '$who POST without csrf -> 403', 'got ${r.status}');
  r = await s.post('orders.php', {'action': 'delete', 'id': 0, 'csrf': 'x' * 64}, withCsrf: false);
  check(r.status == 403, '$who POST with wrong csrf -> 403', 'got ${r.status}');
  r = await s.post('orders.php', {'action': 'delete', 'id': 0});
  check(r.status == 409, '$who POST with csrf reaches the action (delete id 0 -> 409)', 'got ${r.status} ${r.body}');

  // the New Order preview (app): every user with a New Order page gets one; the others are refused
  r = await s.post('orders.php', {'action': 'quote', 'sap_code': sapRows.isEmpty ? '' : '${(sapRows.first as Map)['sap_code']}', 'items': []});
  if (expectedPages[role]!.contains('neworder')) {
    check(r.status == 200, '$who orders.quote -> 200', 'got ${r.status} ${r.body}');
    expectShape('orders.quote', (r.json as Map?)?['quote'], quoteShape);
    expectShape('orders.quote.totals', ((r.json as Map?)?['quote'] as Map?)?['totals'], {'paid': 'i', 'foc': 'i', 'ea': 'i', 'vol': 'i', 'amount': 'n'});
  } else {
    check(r.status == 403, '$who orders.quote -> 403 (no New Order page)', 'got ${r.status}');
  }

  if (write && who == 'rohan_c1') await writeFlow(s, meta, sapRows);
  await logoutChecks(s, who);
}

/// Self-cleaning: create a draft, check the server's FOC / totals, provoke a 422, delete the draft.
Future<void> writeFlow(Session s, Map meta, List sapRows) async {
  stdout.writeln('  write flow (draft only, deleted again)');
  final items = (meta['items'] as List? ?? []).cast<Object?>().map((e) => '$e').toList();
  final item20 = items.firstWhere((i) => i.contains('20L'), orElse: () => items.isEmpty ? '' : items.first);
  if (sapRows.isEmpty || item20.isEmpty) {
    check(false, 'write flow setup', 'no SAP code or item available to rohan_c1');
    return;
  }
  final sap = '${(sapRows.first as Map)['sap_code']}';
  var r = await s.get('orders.php', {'action': 'outlet', 'code': sap});
  expectShape('orders.outlet', r.json, {'ok': 'b', 'found': 'b', 'allowed': 'b', 'outlet': 'm'});

  r = await s.post('orders.php', {'action': 'save', 'id': 0, 'sap_code': 'abc', 'items': [{'item': item20, 'ea': 1}]});
  check(r.status == 422, 'save invalid sap -> 422', 'got ${r.status}');
  expectShape('error(422)', r.json, {'ok': 'b', 'error': 's', 'fields': 'm'});
  check(((r.json as Map?)?['fields'] as Map?)?.containsKey('sap_code') == true, '422 fields.sap_code present');

  final qty = 100;
  r = await s.post('orders.php', {'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': 'contract_check', 'items': [{'item': item20, 'ea': qty}]});
  check(r.status == 200, 'save draft -> 200', 'got ${r.status} ${r.body}');
  final o = (r.json as Map?)?['order'] as Map?;
  expectShape('orders.save', r.json, {'ok': 'b', 'order': 'm', 'submitted': 'b'});
  if (o == null) return;
  expectShape('order', o, orderShape);
  check(o['status'] == 'draft', 'saved order is a draft');
  final line = (o['items'] as List).first as Map;
  check(line['paid'] == qty && line['ea'] == qty + (line['foc'] as int), 'server adds FOC: ea = paid + foc', '$line');

  r = await s.post('orders.php', {'action': 'delete', 'id': o['id']});
  check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'delete own draft -> ok', 'got ${r.status} ${r.body}');
  r = await s.get('orders.php', {'action': 'get', 'id': '${o['id']}'});
  check(r.status == 404, 'deleted draft is gone -> 404', 'got ${r.status}');

  await orderCreationChecks(s, meta, sap);
}

/// Phase 4: every action the "can" flags say is NOT allowed must be refused by the server. The probes change nothing unless the server is wrong.
Future<void> capsProbes(Session s, String who, List orders) async {
  var n = 0;
  for (final o in orders.cast<Map>().take(40)) {
    final can = o['can'] as Map? ?? {};
    final id = o['id'];
    if (o['status'] == 'pending') {
      // decide: allowed -> the stale seen_updated_at stops it (409 "edited after"); not allowed -> 403
      final r = await s.post('orders.php', {'action': 'reject', 'id': id, 'comment': 'contract_check probe', 'seen_updated_at': '1999-01-01 00:00:00'});
      final edited = '${(r.json as Map?)?['error']}'.contains('edited after');
      check(can['decide'] == true ? (r.status == 409 && edited) : (r.status == 403 || r.status == 404), '$who can.decide=${can['decide']} matches the server (${o['ref']})', '${r.status} ${r.body}');
      n++;
    }
    if (can['edit'] != true && can['correct'] != true) {
      // edit: allowed -> 422 (the bad SAP code), not allowed -> 403 / 404 / 409, nothing saved either way
      final r = await s.post('orders.php', {'action': 'save', 'id': id, 'sap_code': 'abc', 'items': []});
      check(r.status != 200 && r.status != 422, '$who can.edit=false is refused (${o['ref']} ${o['status']})', '${r.status} ${r.body}');
      n++;
    }
    if (can['delete'] != true) {
      final r = await s.post('orders.php', {'action': 'delete', 'id': id});
      check(r.status != 200, '$who can.delete=false is refused (${o['ref']})', '${r.status}');
      n++;
    }
    if (can['submit'] != true && o['status'] != 'pending' && o['status'] != 'approved') {
      final r = await s.post('orders.php', {'action': 'submit', 'id': id});
      check(r.status != 200, '$who can.submit=false is refused (${o['ref']} ${o['status']})', '${r.status}');
      n++;
    }
    for (final k in [('upload_receipt', 'upload_receipt'), ('upload_pod', 'upload_pod'), ('upload_invoice', 'upload_invoice')]) {
      if (can[k.$1] != true && o['status'] == 'approved' && n < 200) {
        final r = await s.upload('orders.php', {'action': k.$2, 'id': '$id'}, 'probe.pdf', tinyPdf('contract_check probe'));
        check(r.status != 200, '$who can.${k.$1}=false is refused (${o['ref']} ${o['delivery_stage']})', '${r.status} ${r.body}');
        n++;
      }
    }
    if (can['return_request'] != true && o['status'] == 'approved' && o['delivery_stage'] == 'delivered') {
      final r = await s.post('orders.php', {'action': 'return_request', 'id': id, 'reason': 'contract_check probe', 'credit_note': 'CN-PROBE'});
      check(r.status != 200, '$who can.return_request=false is refused (${o['ref']})', '${r.status} ${r.body}');
      n++;
    }
    if (can['pay_confirm'] != true && o['status'] == 'approved' && o['delivery_stage'] != 'delivered') {
      final r = await s.post('orders.php', {'action': 'confirm_payment', 'id': id, 'utr': 'CCPROBE123456'});
      check(r.status != 200, '$who can.pay_confirm=false is refused (${o['ref']})', '${r.status} ${r.body}');
      n++;
    }
  }
  check(n > 0 || orders.isEmpty, '$who capability probes ran ($n)');
}

/// Phase 6: the Sales Order / Tax Invoice PDFs (action=doc_pdf). Every document the can flags allow comes back as a PDF, every other one is refused;
/// in token mode (the app's way) the PDF must be the one the WEB's own code (salesorder.js + jsPDF, run by tools/doc_compare/web_pdf.js in JavaScriptCore)
/// draws from the same action=get answer: identical except the creation date and the file ID, streams compared unpacked.
Future<void> docChecks(Session s, String who, List orders, {required bool token}) async {
  var n = 0, compared = 0;
  final notApproved = orders.cast<Map>().where((o) => o['status'] != 'approved').take(1);
  for (final o in notApproved) {
    final (st, _, ct) = await s.bytes('orders.php', {'action': 'doc_pdf', 'id': '${o['id']}'});
    check(st == 409 && ct == 'application/json', '$who doc_pdf of a ${o['status']} order -> 409 JSON', 'got $st $ct');
  }
  final approved = orders.cast<Map>().where((o) => o['status'] == 'approved').toList();
  // the first few approved orders, plus one of each kind of flag combination further down the list
  final pick = <Map>[...approved.take(4)];
  for (final want in [(true, true), (true, false), (false, false)]) {
    final m = approved.where((o) => (o['can']?['sales_order'] == want.$1) && (o['can']?['tax_invoice'] == want.$2)).take(1);
    for (final o in m) {
      if (!pick.contains(o)) pick.add(o);
    }
  }
  for (final o in pick) {
    for (final doc in ['so', 'invoice']) {
      final allowed = o['can']?[doc == 'so' ? 'sales_order' : 'tax_invoice'] == true;
      final (st, body, ct) = await s.bytes('orders.php', {'action': 'doc_pdf', 'id': '${o['id']}', 'doc': doc});
      final isPdf = st == 200 && ct == 'application/pdf' && body.length > 1000 && latin1.decode(body.sublist(0, 8)) == '%PDF-1.3';
      check(allowed ? isPdf : (st == 404 && ct == 'application/json'), '$who can.${doc == 'so' ? 'sales_order' : 'tax_invoice'}=$allowed matches doc_pdf (${o['ref']})',
          'got $st $ct ${body.length} bytes');
      n++;
      if (allowed && isPdf && token && compared < 2 && Platform.isMacOS) {
        final g = await s.get('orders.php', {'action': 'get', 'id': '${o['id']}'});
        final web = await webPdf(s.base, (g.json as Map?)?['order'], doc);
        check(web != null && canonPdf(web) == canonPdf(body), '$who doc_pdf $doc = the web\'s own PDF (${o['ref']})',
            web == null ? 'web runner failed' : 'sizes web ${web.length} / app ${body.length}');
        compared++;
      }
    }
  }
  check(n > 0 || approved.isEmpty, '$who document probes ran ($n${token && Platform.isMacOS ? ', $compared compared with the web' : ''})');
}

/// The web's PDF for an order: tools/doc_compare/web_pdf.js (JavaScriptCore) with the site's own salesorder.js, jsPDF and qrcode.js.
Future<List<int>?> webPdf(Uri base, Object? order, String doc) async {
  final main = File.fromUri(Platform.script).parent.parent.parent.parent;
  final dir = Directory.systemTemp.createTempSync('cc_doc_');
  try {
    final cases = File('${dir.path}/cases.json')..writeAsStringSync(jsonEncode([{'id': 'o', 'order': order, 'docs': [doc]}]));
    final r = await Process.run('osascript', ['-l', 'JavaScript', '${main.path}/tools/doc_compare/web_pdf.js', '${main.path}/site', cases.path, dir.path,
        base.resolve('index.html').toString(), '1']);
    final f = File('${dir.path}/o.$doc.web.pdf');
    return r.exitCode == 0 && f.existsSync() ? f.readAsBytesSync() : null;
  } finally {
    dir.deleteSync(recursive: true);
  }
}

/// A PDF with its streams unpacked and the parts that differ on every run (date, ID, lengths, offsets) blanked: two equal results = the same document.
String canonPdf(List<int> bytes) {
  var t = latin1.decode(bytes);
  t = t.replaceAll(RegExp(r'/CreationDate \(D:[^)]*\)'), '/CreationDate (X)').replaceAll(RegExp(r'/ID \[ <[0-9A-F]+> <[0-9A-F]+> \]'), '/ID [X]');
  t = t.replaceAllMapped(RegExp(r'(<<\n(?:/[^\n]*\n)*?>>\n)stream\n([\s\S]*?)\nendstream'), (m) {
    var d = m.group(1)!, data = m.group(2)!;
    if (d.contains('/FlateDecode')) data = latin1.decode(ZLibDecoder().convert(latin1.encode(data)));
    return '${d.replaceAll(RegExp(r'/Length \d+'), '/Length L')}stream\n$data\nendstream';
  });
  return t.replaceAll(RegExp(r'xref\n[\s\S]*?trailer'), 'xref X trailer').replaceAll(RegExp(r'startxref\n\d+'), 'startxref X');
}

/// Phase 6: the two Permissions switches that change who gets a generated Tax Invoice, each set by the super admin and put back afterwards:
/// "HPCL sees the Tax Invoice" off -> HPCL users get the Sales Order only; "Tax Invoice generated" off -> an order approved then has an uploaded
/// (manual) invoice, so doc_pdf makes only its Sales Order. Leaves one approved outlet order in the dev database (reset.sh clears it).
Future<void> docPermsE2E(Uri base) async {
  stdout.writeln('documents and permissions e2e');
  final su = await login(base, seeds.firstWhere((f) => f[0] == 'superadmin'));
  final hp = await tokenLogin(base, seeds.firstWhere((f) => f[0] == 'hpcl_c1'));
  final ol = await tokenLogin(base, fixtures.firstWhere((f) => f[0] == '41000048'));
  final sut = await tokenLogin(base, seeds.firstWhere((f) => f[0] == 'superadmin'));
  if (su == null || hp == null || ol == null || sut == null) return;
  final meta = (await su.get('orders.php', {'action': 'meta'})).json as Map? ?? {};
  final orig = <String, Object?>{for (final e in (meta['perms'] as Map? ?? {}).entries) if (e.value is bool) '${e.key}': e.value};   // every switch (set_perms wants them all)
  Future<void> setPerms(Map<String, Object?> p) async {
    final r = await su.post('orders.php', {'action': 'set_perms', 'perms': p});
    check(r.status == 200, 'set_perms $p', r.body);
  }
  Future<Map?> get(Session s, Object? id) async => ((await s.get('orders.php', {'action': 'get', 'id': '$id'})).json as Map?)?['order'] as Map?;
  try {
    // (a) HPCL may not see the Tax Invoice
    await setPerms({...orig, 'hpcl_tax_invoice': false});
    final list = ((((await hp.get('orders.php', {'action': 'list', 'status': 'approved'})).json as Map?)?['orders'] as List?) ?? []).cast<Map>();
    final o = list.where((x) => x['can']?['sales_order'] == true).firstOrNull;
    check(o != null, 'hidden invoice: hpcl_c1 has an approved order to test with');
    if (o != null) {
      check(o['can']?['tax_invoice'] == false, 'hidden invoice: can.tax_invoice=false for HPCL (${o['ref']})');
      var (st, _, ct) = await hp.bytes('orders.php', {'action': 'doc_pdf', 'id': '${o['id']}', 'doc': 'invoice'});
      check(st == 404 && ct == 'application/json', 'hidden invoice: HPCL doc_pdf invoice -> 404', 'got $st');
      (st, _, ct) = await hp.bytes('orders.php', {'action': 'doc_pdf', 'id': '${o['id']}', 'doc': 'so'});
      check(st == 200 && ct == 'application/pdf', 'hidden invoice: HPCL still gets the Sales Order', 'got $st $ct');
      final so = await get(sut, o['id']);
      check(so?['can']?['tax_invoice'] == (so?['tax_inv'] == true && so?['invoice_mode'] != 'manual'), 'hidden invoice: the Rohan super admin still has it (${o['ref']})');
    }
    await setPerms(orig);
    final back = await get(hp, o?['id']);
    check(o == null || back?['can']?['tax_invoice'] == (back?['tax_inv'] == true && back?['invoice_mode'] != 'manual'), 'switch back: HPCL sees the Tax Invoice again');

    // (b) the Tax Invoice is uploaded, not generated
    await setPerms({...orig, 'auto_invoice': false});
    final r = await ol.post('orders.php', {'action': 'save', 'id': 0, 'sap_code': '41000048', 'remarks': 'cc-docs manual invoice', 'submit': true,
        'client_ref': 'ccdoc${DateTime.now().microsecondsSinceEpoch}', 'items': [{'item': 'HP DEF - 1X20L', 'ea': 33}]});
    final placed = (r.json as Map?)?['order'] as Map?;
    check(r.status == 200 && placed != null, 'manual invoice: outlet order placed', r.body);
    if (placed != null) {
      final before = await get(sut, placed['id']);
      final a = await sut.post('orders.php', {'action': 'approve', 'id': placed['id'], 'seen_updated_at': before?['updated_at']});
      check(a.status == 200, 'manual invoice: approved by the super admin', a.body);
      final m = await get(sut, placed['id']);
      check(m?['invoice_mode'] == 'manual' && m?['tax_inv'] == true && m?['can']?['tax_invoice'] == false && m?['can']?['sales_order'] == true,
          'manual invoice: Sales Order yes, generated Tax Invoice no', '${m?['invoice_mode']} ${m?['can']}');
      final (st, body, _) = await sut.bytes('orders.php', {'action': 'doc_pdf', 'id': '${placed['id']}', 'doc': 'invoice'});
      check(st == 404 && utf8.decode(body).contains('uploaded'), 'manual invoice: doc_pdf invoice -> 404 "uploaded, not generated"', 'got $st');
      final (st2, pdf, _) = await sut.bytes('orders.php', {'action': 'doc_pdf', 'id': '${placed['id']}', 'doc': 'so'});
      check(st2 == 200, 'manual invoice: its Sales Order is made', 'got $st2');
      if (Platform.isMacOS && st2 == 200) {
        final web = await webPdf(base, m, 'so');
        check(web != null && canonPdf(web) == canonPdf(pdf), 'manual invoice: its Sales Order = the web\'s own PDF');
      }
    }
  } finally {
    await setPerms(orig);
    for (final x in [su, hp, ol, sut]) {
      x.close();
    }
  }
}

/// Phase 7: SAP Numbers (list, change log, Excel import by file), RO Report (view, Excel), superiors, outlet officers.
/// The SAP import by file (the app's way) must give the web's preview for the rows the web's own reader (SheetJS + sapuRead) takes from the same file.
const sapEditors = {'admin', 'rohan_zone', 'hpcl_zone', 'hpcl_super'};
Future<void> phase7Checks(Session s, String who, String role, {required bool token}) async {
  final pages = expectedPages[role]!;
  var r = await s.get('orders.php', {'action': 'ro_report', 'view': '1'});
  if (pages.contains('roreport')) {
    check(r.status == 200, '$who ro_report view -> 200', 'got ${r.status}');
    expectShape('orders.ro_report.view', (r.json as Map?)?['view'], {'zones': 'l', 'cards': 'm', 'groups': 'l', 'no_team': 'l'});
    final (st, body, ct) = await s.bytes('orders.php', {'action': 'ro_report_xlsx'});
    final isXlsx = st == 200 && body.length > 100 && body[0] == 0x50 && body[1] == 0x4B;
    final nothing = st == 404 && ct == 'application/json' && utf8.decode(body).contains('Nothing to download');
    check(isXlsx || nothing, '$who ro_report_xlsx -> an Excel file (or "nothing to download")', 'got $st $ct');
  } else {
    check(r.status == 403, '$who ro_report view -> 403 (no RO Report page)', 'got ${r.status}');
    final (st, _, _) = await s.bytes('orders.php', {'action': 'ro_report_xlsx'});
    check(st == 403, '$who ro_report_xlsx -> 403', 'got $st');
  }
  r = await s.get('orders.php', {'action': 'superiors'});
  if (role != 'legacy') {
    expectShape('orders.superiors', r.json, {'ok': 'b', 'me': 'm', 'chains': 'l', 'top': 'b'});
  }
  r = await s.get('orders.php', {'action': 'outlet_officers'});
  if (pages.contains('officers')) {
    expectShape('orders.outlet_officers', r.json, {'ok': 'b', 'sap': 's', 'officers': 'l'});
  } else {
    check(r.status == 403 || r.status == 400, '$who outlet_officers refused (not an outlet login)', 'got ${r.status}');
  }
  if (!pages.contains('sap')) return;
  r = await s.get('orders.php', {'action': 'change_log', 'area': 'sap'});
  expectShape('orders.change_log', r.json, {'ok': 'b', 'area': 's', 'rows': 'l', 'total': 'i', 'page': 'i', 'pages': 'i'});
  r = await s.get('orders.php', {'action': 'sap_list'});
  final list = r.json as Map? ?? {};
  final editor = sapEditors.contains(role);
  check(list['can_edit'] == editor, '$who sap_list can_edit == $editor');
  if (!token) return;   // the file upload is the app's way
  // a sheet made of this user's own outlets (unchanged), one row of a region nobody has, and one bad code
  final rows = (list['rows'] as List? ?? []).cast<Map>().take(5).toList();
  final csv = StringBuffer('SAP_CODE,NAME,REGIONAL_OFFICE_NAME,SALES_AREA_NAME,STATE_NAME,DISTRICT_NM,ADD_LN_1,TELE_NUM,PINCODE,GST_NUMBER,PAN_NUM\n');
  String q(Object? v) => '"${'${v ?? ''}'.replaceAll('"', '""')}"';
  for (final x in rows) {
    csv.writeln([x['sap_code'], x['outlet_name'], x['ro'], x['sales_area'], x['state'], x['district'], x['address'], x['phone'], x['pincode'], x['gstin'], x['pan']].map(q).join(','));
  }
  csv.writeln('99999901,"CC TEST OUTLET",NOWHERE RO,,,,,,,,');
  csv.writeln('ABC,"BAD CODE",BHOPAL RET RO,,,,,,,,');
  final file = [0xEF, 0xBB, 0xBF, ...utf8.encode(csv.toString())];
  final up = await s.upload('orders.php', {'action': 'sap_import', 'mode': 'preview'}, 'outlets.csv', file);
  if (!editor) {
    check(up.status == 403, '$who sap_import (file) refused: not an editor', 'got ${up.status} ${up.body}');
    return;
  }
  check(up.status == 200 && (up.json as Map?)?['mode'] == 'preview', '$who sap_import (file) preview -> 200', '${up.status} ${up.body.length > 200 ? up.body.substring(0, 200) : up.body}');
  final app = Map<String, Object?>.from(up.json as Map? ?? {});
  final appRows = app.remove('rows');
  if (Platform.isMacOS) {
    final web = await webSheetRows(file, 'outlets.csv');
    check(web != null && jsonEncode(web) == jsonEncode(appRows), '$who sap_import: the server reads the file as the web does (rows)');
    if (web != null) {
      final wr = await s.post('orders.php', {'action': 'sap_import', 'mode': 'preview', 'rows': web});
      check(jsonEncode(wr.json) == jsonEncode(app), '$who sap_import: file preview = the web\'s rows preview', '\n web ${wr.body.length > 300 ? wr.body.substring(0, 300) : wr.body}\n app ${jsonEncode(app).substring(0, 300)}');
    }
  }
  final bad = await s.upload('orders.php', {'action': 'sap_import', 'mode': 'preview'}, 'old.xls', [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1, ...List.filled(600, 0)]);
  check(bad.status == 422 && (bad.json as Map?)?['error'] == 'This file could not be read as an Excel sheet.', '$who sap_import: an unreadable file gets the web\'s message', '${bad.status} ${bad.body}');
  final none = await s.upload('orders.php', {'action': 'sap_import', 'mode': 'preview'}, 'outlets.pdf', utf8.encode('%PDF-1.4'));
  check(none.status == 422 && (none.json as Map?)?['error'] == 'Please choose the outlet Excel sheet (.xlsx).', '$who sap_import: a wrong file type gets the web\'s message', '${none.status} ${none.body}');
}

/// Phase 8 (order administration), per role: the app's new actions answer in their shapes to those the web lets do the same thing, and are refused to the
/// others (the web's own rules, e.g. only the Rohan Super Admin has the Inventory / FOC / Permissions pages). Read-only (a refused POST changes nothing).
Future<void> phase8Checks(Session s, String who, String role, Map meta, List orders, {required bool token}) async {
  final pages = expectedPages[role]!;
  final perms = meta['perms'] as Map? ?? {};
  final caps = meta['app_caps'];
  expectShape('orders.meta.app_caps', caps, {'set_prices': 'b', 'bulk': 'b'});
  final wantPrices = switch (role) { 'admin' || 'rohan_zone' || 'rohan_regional' => true, 'hpcl_zone' || 'outlet' || 'outlet_rule' => perms['hpcl_edit_rates'] == true, _ => false };
  final wantBulk = role != 'hpcl_super';
  check((caps as Map?)?['set_prices'] == wantPrices, '$who app_caps.set_prices == $wantPrices (the web\'s Set prices button)');
  check(caps?['bulk'] == wantBulk, '$who app_caps.bulk == $wantBulk (the web\'s Bulk order button)');
  var r = await s.get('orders.php', {'action': 'prices_form'});
  check(wantPrices ? r.status == 200 : r.status == 403, '$who prices_form -> ${wantPrices ? 200 : 403}', '${r.status}');
  if (r.status == 200) {
    expectShape('orders.prices_form', r.json, {'ok': 'b', 'prices': 'l', 'last': 'm?', 'hpcl_may_edit': 'b'});
    for (final p in ((r.json as Map)['prices'] as List).take(2)) { expectShape('orders.prices_form.prices[]', p, {'pid': 'i', 'item': 's', 'dlp': 's', 'gst': 's', 'per_can': 's?'}); }
  }
  // a refused Set prices: nothing is saved (an empty list would be refused anyway, so send every product unchanged... only probe the refusal)
  if (!wantPrices) {
    r = await s.post('orders.php', {'action': 'set_prices', 'prices': [{'item': 'x', 'dlp': '1', 'gst': '18'}]});
    check(r.status == 403, '$who set_prices (DLP) refused', '${r.status} ${r.body}');
  }
  final admin = pages.contains('inventory');   // the Rohan Super Admin: Inventory, FOC, Permissions
  for (final a in ['min_hint', 'foc_page']) {
    r = await s.get('orders.php', {'action': a});
    check(admin ? r.status == 200 : r.status == 403, '$who $a -> ${admin ? 200 : 403}', '${r.status}');
  }
  if (admin) {
    r = await s.get('orders.php', {'action': 'min_hint', 'ea': '12', 'ctn': 'x'});
    expectShape('orders.min_hint', r.json, {'ok': 'b', 'ea': 'm', 'ctn': 'm'});
    check(((r.json as Map)['ea'] as Map)['value'] == 12 && ((r.json as Map)['ctn'] as Map)['error'] != null, '$who min_hint: 12 is fine, "x" is not');
    final cards = ((await s.get('orders.php', {'action': 'foc_page'})).json as Map?)?['cards'] as List? ?? [];
    check(cards.isNotEmpty, '$who foc_page has the SKUs with a FOC list');
    for (final c in cards.take(1)) {
      expectShape('orders.foc_page.cards[]', c, {'pid': 'i', 'name': 's', 'brand': 's', 'litres': 'i', 'draft': 'm', 'mrp': 's', 'dlp': 's', 'gst': 's', 'rows': 'l', 'save_rows': 'l', 'errors': 'm', 'error': 's?', 'save': 'm?'});
      final d = (c as Map)['draft'] as Map;
      r = await s.post('orders.php', {'action': 'foc_view', 'pid': c['pid'], ...d, 'rows': [for (final x in c['rows'] as List) {'p': (x as Map)['p'], 'f': x['f']}]});
      check(r.status == 200 && jsonEncode((r.json as Map)['foc']) == jsonEncode(c), '$who foc_view of the saved list = foc_page', '${r.status}');
    }
  } else {
    r = await s.post('orders.php', {'action': 'foc_view', 'pid': 0, 'rows': []});
    check(r.status == 403, '$who foc_view refused', '${r.status}');
    r = await s.post('orders.php', {'action': 'foc_template', 'pid': 0, 'rows': []});
    check(r.status == 403, '$who foc_template refused', '${r.status}');
  }
  // the bulk order format: who may order in bulk
  final (bst, bbody, bct) = await s.bytes('orders.php', {'action': 'bulk_template'});
  check(wantBulk ? (bst == 200 && bbody.length > 100 && bbody[0] == 0x50) : bst == 403, '$who bulk_template -> ${wantBulk ? 'the Excel format' : 403}', '$bst $bct');
  if (token) {
    final up = await s.upload('orders.php', {'action': 'bulk', 'mode': 'preview'}, 'bulk.csv', utf8.encode('PO Date,ORDER Qty,Brand,SAP_CODE\n2026-01-01,5,HP DEF,41000048\n'));
    check(wantBulk ? (up.status == 200 && (up.json as Map?)?['rows'] is List && (up.json as Map?)?['sum'] is Map) : up.status == 403, '$who bulk preview (file) -> ${wantBulk ? 'preview with rows' : 403}', '${up.status} ${up.body.length > 200 ? up.body.substring(0, 200) : up.body}');
    final fr = await s.upload('orders.php', {'action': 'foc_read'}, 'foc.csv', utf8.encode('Qty,FOC\n20,0\n33,1\n'));
    check(admin ? (fr.status == 200 && jsonEncode((fr.json as Map?)?['rows']) == jsonEncode([{'p': '20', 'f': '0'}, {'p': '33', 'f': '1'}])) : fr.status == 403, '$who foc_read -> ${admin ? 'the rows' : 403}', '${fr.status} ${fr.body}');
  }
  // the order page's figures, the correction form and the Tax Invoice form, by the order's can flags
  var nf = 0, nc = 0, ni = 0;
  for (final o in orders.cast<Map>().take(25)) {
    final can = o['can'] as Map? ?? {};
    if (nf < 4) {
      r = await s.get('orders.php', {'action': 'get', 'id': '${o['id']}', 'figures': '1'});
      final f = ((r.json as Map?)?['order'] as Map?)?['figures'];
      expectShape('orders.get.figures', f, {'priced': 'b', 'items': 'm', 'review': 'm?'});
      check(((f as Map?)?['review'] != null) == (can['decide'] == true && o['status'] == 'pending'), '$who figures.review only for an order this user decides (${o['ref']})');
      nf++;
    }
    if (o['status'] == 'pending' && nc < 3 && o['created_by'] != (meta['me'] as Map?)?['username']) {
      r = await s.post('orders.php', {'action': 'quote', 'id': o['id'], 'open': true});
      final q = (r.json as Map?)?['quote'] as Map?;
      if (can['correct'] == true) {
        check(r.status == 200 && q?['mode'] == 'correct', '$who correction form opens (${o['ref']})', '${r.status} ${r.body.length > 200 ? r.body.substring(0, 200) : r.body}');
        expectShape('orders.quote(correct)', q, {'mode': 's', 'rates': 'b', 'stock_on': 'b', 'order': 'm', 'sap_code': 's', 'outlet': 'm?', 'sap_error': 's?', 'lines': 'l', 'totals': 'm', 'free_items': 'l', 'errors': 'm', 'can_save': 'b', 'banner': 's'});
      } else {
        check(q?['mode'] != 'correct', '$who no correction form without can.correct (${o['ref']})', '${r.status}');
      }
      nc++;
    }
    if (o['status'] == 'approved' && ni < 3 && (can['edit_invoice'] == true || ni < 1)) {
      r = await s.get('orders.php', {'action': 'invoice_form', 'id': '${o['id']}'});
      if (can['edit_invoice'] == true) {
        check(r.status == 200, '$who invoice_form opens (${o['ref']})', '${r.status} ${r.body}');
        expectShape('orders.invoice_form', (r.json as Map?)?['form'], {'id': 'i', 'title': 's', 'note': 's', 'groups': 'l', 'items': 'l', 'edited': 'b'});
      } else {
        check(r.status == 409 || r.status == 403 || r.status == 404, '$who invoice_form refused without can.edit_invoice (${o['ref']})', '${r.status}');
        final w = await s.post('orders.php', {'action': 'edit_invoice', 'id': o['id'], 'form': {'fields': {'irn': 'probe'}, 'items': {}}});
        check(w.status != 200, '$who edit_invoice (form) refused without can.edit_invoice (${o['ref']})', '${w.status}');
      }
      ni++;
    }
  }
}

/// Phase 8 end to end: every setting the app makes shows on the web and changes the web's behaviour the same way; each is put back.
Future<void> phase8E2E(Uri base) async {
  stdout.writeln('Phase 8 e2e (settings made the app\'s way, seen the web\'s way, put back)');
  final sa = seeds.firstWhere((f) => f[0] == 'superadmin'), hz = seeds.firstWhere((f) => f[0] == 'hpcl_c1');
  final app = await tokenLogin(base, sa), web = await login(base, sa), hweb = await login(base, hz);
  if (app == null || web == null || hweb == null) return;
  Future<Map> meta(Session s) async => ((await s.get('orders.php', {'action': 'meta'})).json as Map?) ?? {};
  try {
    final m0 = await meta(web);
    // 1. Set prices by the DLP: the web reads the rate before GST the web's own dialog would have saved
    final prices0 = (m0['prices'] as List).cast<Map>();
    final form = (((await app.get('orders.php', {'action': 'prices_form'})).json as Map?)?['prices'] as List? ?? []).cast<Map>();
    var r = await app.post('orders.php', {'action': 'set_prices', 'prices': [for (final (k, p) in form.indexed) {'item': p['item'], 'dlp': k == 0 ? '1652' : p['dlp'], 'gst': k == 0 ? '18' : p['gst']}]});
    check(r.status == 200, 'prices: saved by the DLP (app)', r.body);
    final p1 = ((await meta(web))['prices'] as List).cast<Map>().first;
    check(p1['rate'] == 1400 && p1['gst'] == 18, 'prices: the web reads rate 1400 + 18% for DLP 1652', '$p1');
    r = await web.post('orders.php', {'action': 'set_prices', 'prices': [for (final p in prices0) {'item': p['item'], 'rate': p['rate'] == null ? '' : (p['rate'] as num).toStringAsFixed(2), 'gst': p['gst_set'] == true ? '${p['gst']}' : ''}]});
    check(r.status == 200 || prices0.any((p) => p['rate'] == null), 'prices: put back the web\'s way', r.body);
    // 2. A permission switch made in the app changes what HPCL may do
    final perms0 = Map<String, Object?>.from(m0['perms'] as Map)..removeWhere((k, v) => v is! bool);
    r = await app.post('orders.php', {'action': 'set_perms', 'perms': {...perms0, 'hpcl_edit_rates': !(perms0['hpcl_edit_rates'] as bool)}});
    check(r.status == 200, 'permissions: switched in the app', r.body);
    final hm = await meta(hweb);
    final nowOn = !(perms0['hpcl_edit_rates'] as bool);
    check((hm['perms'] as Map)['hpcl_edit_rates'] == nowOn && (hm['app_caps'] as Map)['set_prices'] == nowOn, 'permissions: HPCL Zone Officer sees "edit rates" = $nowOn on the web');
    r = await hweb.get('orders.php', {'action': 'prices_form'});
    check(r.status == (nowOn ? 200 : 403), 'permissions: HPCL Zone Officer may${nowOn ? '' : ' not'} open Set prices', '${r.status}');
    r = await web.post('orders.php', {'action': 'set_perms', 'perms': perms0});
    check(r.status == 200 && jsonEncode({for (final k in perms0.keys) k: ((await meta(hweb))['perms'] as Map)[k]}) == jsonEncode(perms0), 'permissions: put back the web\'s way');
    // 3. Minimum order: set in the app, the web's New Order refuses below it, put back
    final min0 = m0['min_order'] as Map;
    r = await app.post('orders.php', {'action': 'set_min_order', 'min_ea': 77});
    check(r.status == 200 && ((await meta(web))['min_order'] as Map)['ea'] == 77, 'minimum: 77 EA set in the app, the web sees it');
    r = await web.post('orders.php', {'action': 'set_min_order', 'min_ea': min0['ea'], 'min_ctn': min0['ctn']});
    check(r.status == 200, 'minimum: put back', r.body);
    // 4. A SKU added in the app is on the web, then deleted
    r = await app.post('orders.php', {'action': 'add_product', 'name': 'CC TEST SKU ${DateTime.now().millisecondsSinceEpoch % 100000}', 'brand': (m0['brands'] as Map).keys.first});
    final added = ((r.json as Map?)?['products'] as List? ?? []).cast<Map>().where((p) => '${p['name']}'.startsWith('CC TEST SKU')).toList();
    check(r.status == 200 && added.isNotEmpty && ((await meta(web))['items'] as List).contains(added.first['name']), 'SKU: added in the app, on the web');
    for (final p in added) {
      await web.post('orders.php', {'action': 'delete_product', 'pid': p['pid']});
    }
    check(!((await meta(web))['items'] as List).any((n) => '$n'.startsWith('CC TEST SKU')), 'SKU: deleted');
    // 5. The FOC list saved the app's way (foc_view -> save) unchanged = as it was
    final cards = ((await app.get('orders.php', {'action': 'foc_page'})).json as Map?)?['cards'] as List? ?? [];
    if (cards.isNotEmpty) {
      final c = cards.first as Map;
      final v = (await app.post('orders.php', {'action': 'foc_view', 'pid': c['pid'], ...(c['draft'] as Map), 'rows': c['save_rows']})).json as Map?;
      r = await app.post('orders.php', {'action': 'save_foc_list', ...((v?['foc'] as Map?)?['save'] as Map? ?? {})});
      final after = ((await app.get('orders.php', {'action': 'foc_page'})).json as Map?)?['cards'] as List? ?? [];
      check(r.status == 200 && jsonEncode(after.first) == jsonEncode(c), 'FOC: saved the app\'s way without changes = unchanged', r.body);
    }
    // 6. The Super Admin corrects a pending Rohan order the app's way: FOC of a line typed by hand -> the web shows it, with the history line
    final fx = fixtures.firstWhere((f) => f[0] == 'fx_rohan_ro');
    final placer = await login(base, fx);
    if (placer != null) {
      final mm = await meta(placer);
      final item = (mm['products'] as List).cast<Map>().firstWhere((p) => p['per_carton'] == 1 && p['foc'] == true)['name'];
      final qty = [(mm['min_order'] as Map)['ea'] as int, 100].reduce((a, b) => a > b ? a : b);
      r = await placer.post('orders.php', {'action': 'save', 'id': 0, 'sap_code': '41000048', 'remarks': 'cc-correct', 'submit': true, 'items': [{'item': item, 'ea': qty}]});
      final oid = ((r.json as Map?)?['order'] as Map?)?['id'];
      check(r.status == 200 && oid != null, 'correction: a pending order to correct', r.body);
      if (oid != null) {
        var q = ((await app.post('orders.php', {'action': 'quote', 'id': oid, 'open': true})).json as Map?)?['quote'] as Map? ?? {};
        final lines = [for (final l in (q['lines'] as List).cast<Map>()) {'item': l['item'], 'qty': l['qty'], 'foc': '9', 'rate': l['rate'], 'gst': l['gst'], 'final': l['final'], 'sync': null}];
        q = ((await app.post('orders.php', {'action': 'quote', 'id': oid, 'sap_code': q['sap_code'], 'items': lines})).json as Map?)?['quote'] as Map? ?? {};
        check(q['can_save'] == true && ((q['lines'] as List).first as Map)['foc'] == '9', 'correction: FOC 9 typed, the form accepts it', jsonEncode(q['errors']));
        r = await app.post('orders.php', {'action': 'save', 'id': oid, 'date': '${(q['order'] as Map)['order_date']}', 'sap_code': q['sap_code'], 'remarks': 'cc-correct', 'submit': false,
            'items': [for (final l in (q['lines'] as List).cast<Map>()) l['save']]});
        final o = ((await web.get('orders.php', {'action': 'get', 'id': '$oid'})).json as Map?)?['order'] as Map? ?? {};
        final it = (o['items'] as List).cast<Map>().first;
        final ev = (o['events'] as List).cast<Map>().where((e) => e['action'] == 'edited').toList();
        check(r.status == 200 && o['status'] == 'pending' && it['paid'] == qty && it['foc'] == 9 && it['ea'] == qty + 9 && ev.isNotEmpty && '${ev.last['comment']}'.contains('+ 9 FOC'),
            'correction: the web shows $qty + 9 FOC, still pending, with the history line', '${r.status} $it');
        await web.post('orders.php', {'action': 'reject', 'id': oid, 'comment': 'contract_check correction test', 'seen_updated_at': '${o['updated_at'] ?? ''}'});
      }
      // 7. A bulk upload created the app's way, sent twice with the same client_ref: one order
      final papp = await tokenLogin(base, fx);
      if (papp != null) {
        final today = DateTime.now();
        final d = '${today.year}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
        final csv = 'PO Date,ORDER Qty,Brand,SAP_CODE\n$d,$qty,HP DEF,41000048\n';
        final pre = await papp.upload('orders.php', {'action': 'bulk', 'mode': 'preview'}, 'bulk.csv', utf8.encode(csv));
        final rows = (pre.json as Map?)?['rows'];
        check(pre.status == 200 && rows is List && rows.length == 1, 'bulk: preview from the file', pre.body);
        final ref = 'ccbulk${DateTime.now().microsecondsSinceEpoch}';
        final c1 = await papp.post('orders.php', {'action': 'bulk', 'mode': 'draft', 'rows': rows, 'client_ref': ref});
        final c2 = await papp.post('orders.php', {'action': 'bulk', 'mode': 'draft', 'rows': rows, 'client_ref': ref});
        final ids1 = [for (final o in ((c1.json as Map?)?['orders'] as List? ?? []).cast<Map>()) o['id']];
        final ids2 = [for (final o in ((c2.json as Map?)?['orders'] as List? ?? []).cast<Map>()) o['id']];
        check(c1.status == 200 && ids1.length == 1 && jsonEncode(ids1) == jsonEncode(ids2) && (c2.json as Map?)?['replayed'] == true, 'bulk: the same client_ref twice = one order', '${c1.body}\n${c2.body}');
        for (final id in ids1) {
          await placer.post('orders.php', {'action': 'delete', 'id': id});
        }
        papp.close();
      }
      placer.close();
    }
    // 8. A Tax Invoice corrected in the app: the web's order carries the correction; put back as generated
    final list = ((await app.get('orders.php', {'action': 'list', 'status': 'approved', 'limit': '200'})).json as Map?)?['orders'] as List? ?? [];
    final inv = list.cast<Map>().where((o) => (o['can'] as Map)['edit_invoice'] == true && o['invoice_edits'] == null).firstOrNull;
    if (inv != null) {
      final f = ((await app.get('orders.php', {'action': 'invoice_form', 'id': '${inv['id']}'})).json as Map?)?['form'] as Map? ?? {};
      final fields = {for (final g in (f['groups'] as List).cast<Map>()) for (final x in (g['fields'] as List).cast<Map>()) '${x['key']}': x['key'] == 'irn' ? 'CC-IRN-TEST' : '${x['value']}'};
      final items = {for (final i in (f['items'] as List).cast<Map>()) '${i['item']}': {'rate': '${i['rate']}', 'gst': '${i['gst']}'}};
      r = await app.post('orders.php', {'action': 'edit_invoice', 'id': inv['id'], 'form': {'fields': fields, 'items': items}});
      final o = ((await web.get('orders.php', {'action': 'get', 'id': '${inv['id']}'})).json as Map?)?['order'] as Map? ?? {};
      check(r.status == 200 && jsonEncode(o['invoice_edits']) == jsonEncode({'irn': 'CC-IRN-TEST'}), 'Tax Invoice: the one change typed in the app is the web\'s correction', '${o['invoice_edits']}');
      r = await web.post('orders.php', {'action': 'edit_invoice', 'id': inv['id'], 'edits': {}});
      check(r.status == 200 && ((r.json as Map?)?['order'] as Map?)?['invoice_edits'] == null, 'Tax Invoice: put back as generated');
    }
  } finally {
    app.close();
    web.close();
    hweb.close();
  }
}

/// The rows the WEB reads from a file: tools/sheet_compare/web_sheet.js (SheetJS + the sapuRead of orders.js, in JavaScriptCore). Null when it fails.
Future<Object?> webSheetRows(List<int> bytes, String name) async {
  final main = File.fromUri(Platform.script).parent.parent.parent.parent;
  final dir = Directory.systemTemp.createTempSync('cc_sheet_');
  try {
    final f = File('${dir.path}/$name')..writeAsBytesSync(bytes);
    final list = File('${dir.path}/files.json')..writeAsStringSync(jsonEncode([f.path]));
    final r = await Process.run('osascript', ['-l', 'JavaScript', '${main.path}/tools/sheet_compare/web_sheet.js', '${main.path}/site', list.path]);
    if (r.exitCode != 0) return null;
    final sap = ((jsonDecode(r.stdout as String) as List).first as Map)['sap'] as Map;
    return sap['rows'] ?? {'error': sap['error']};
  } finally {
    dir.deleteSync(recursive: true);
  }
}

/// Phase 7 end to end: a Zone Officer changes one outlet's phone number with an Excel (CSV) upload the app's way (file -> preview -> apply with the rows,
/// like the web); the SAP list and the change log show it; then the web's form (sap_save, cookie) puts every field back as it was.
Future<void> sapImportE2E(Uri base) async {
  stdout.writeln('SAP Numbers upload e2e (app way, then put back the web way)');
  final zo = seeds.firstWhere((f) => f[0] == 'rohan_c1');
  final app = await tokenLogin(base, zo), web = await login(base, zo);
  if (app == null || web == null) return;
  try {
    final list = ((await web.get('orders.php', {'action': 'sap_list'})).json as Map?)?['rows'] as List? ?? [];
    final x = list.cast<Map>().firstWhere((r) => RegExp(r'^\d{10}$').hasMatch('${r['phone']}'), orElse: () => list.cast<Map>().first);
    final code = '${x['sap_code']}';
    final newPhone = '07552${DateTime.now().millisecondsSinceEpoch % 1000000}'.padRight(11, '0');
    String q(Object? v) => '"${'${v ?? ''}'.replaceAll('"', '""')}"';
    final csv = 'SAP_CODE,NAME,REGIONAL_OFFICE_NAME,SALES_AREA_NAME,STATE_NAME,DISTRICT_NM,ADD_LN_1,TELE_NUM,PINCODE,GST_NUMBER,PAN_NUM\n'
        '${[x['sap_code'], x['outlet_name'], x['ro'], x['sales_area'], x['state'], x['district'], x['address'], '="$newPhone"', x['pincode'], x['gstin'], x['pan']].map((v) => v is String && v.startsWith('=') ? v : q(v)).join(',')}\n';
    final pre = await app.upload('orders.php', {'action': 'sap_import', 'mode': 'preview'}, 'one.csv', utf8.encode(csv));
    final pj = pre.json as Map? ?? {};
    final changed = (pj['changed'] as List? ?? []).cast<Map>();
    check(pre.status == 200 && (pj['summary'] as Map?)?['changed'] == 1 && changed.length == 1 && jsonEncode(changed.first['diff']) == jsonEncode([['phone', x['phone'], newPhone]]),
        'SAP upload: preview shows the one change (phone)', pre.body.length > 400 ? pre.body.substring(0, 400) : pre.body);
    final rows = (pj['rows'] as List? ?? []).where((r) => '${(r as Map)['sap']}'.trim() == code).toList();
    final ap = await app.post('orders.php', {'action': 'sap_import', 'mode': 'apply', 'add': false, 'update': true, 'rows': rows});
    check(ap.status == 200 && (ap.json as Map?)?['updated'] == 1, 'SAP upload: applied (1 updated)', ap.body);
    final now = ((await web.get('orders.php', {'action': 'sap_list', 'q': code})).json as Map?)?['rows'] as List? ?? [];
    check(now.isNotEmpty && (now.first as Map)['phone'] == newPhone, 'SAP upload: the web\'s list shows the new phone');
    final log = ((await app.get('orders.php', {'action': 'change_log', 'area': 'sap', 'q': code})).json as Map?)?['rows'] as List? ?? [];
    check(log.isNotEmpty && (log.first as Map)['action'] == 'edited' && '${(log.first as Map)['changes']}'.contains(newPhone), 'SAP upload: the change log has it, by the uploader');
    // put it back exactly, the web's way (the form sends every field)
    const keys = ['sap_code', 'outlet_name', 'ro', 'district', 'sales_area', 'address', 'phone', 'pincode', 'gstin', 'pan', 'inv_name', 'inv_address', 'inv_state', 'inv_pincode', 'inv_pan', 'inv_gstin'];
    final cur = now.isEmpty ? x : now.first as Map;
    final back = await web.post('orders.php', {'action': 'sap_save', 'orig': code, for (final k in keys) k: k == 'phone' ? '${x['phone'] ?? ''}' : '${cur[k] ?? ''}'});
    final restored = ((await web.get('orders.php', {'action': 'sap_list', 'q': code})).json as Map?)?['rows'] as List? ?? [];
    check(back.status == 200 && restored.isNotEmpty && jsonEncode({for (final k in keys) k: (restored.first as Map)[k]}) == jsonEncode({for (final k in keys) k: x[k]}),
        'SAP upload: every field back as it was', back.body);
  } finally {
    app.close();
    web.close();
  }
}

/// Phase 4 end to end: the order life cycle across roles, once the web's way (cookie sessions) and once the app's way (tokens, quote -> save with
/// client_ref), on the same outlet and items; the two orders must end in the same state (status, stage, payment, lines, totals, who decided, events).
Future<void> lifecycleE2E(Uri base) async {
  stdout.writeln('order life cycle e2e (web way vs app way)');
  final placer = fixtures.firstWhere((f) => f[0] == 'fx_rohan_ro');
  final approver = fixtures.firstWhere((f) => f[0] == 'fx_hsuper');
  final outlet = fixtures.firstWhere((f) => f[0] == '41000048');
  final superadmin = seeds.firstWhere((f) => f[0] == 'superadmin');
  const sap = '41000048';
  final marker = 'cc-e2e-${DateTime.now().millisecondsSinceEpoch}';

  Future<Map?> run(bool app, String tag) async {
    Future<Session?> as(List<String> who) => app ? tokenLogin(base, who) : login(base, who);
    Future<Map?> make(Session s, List<Map<String, Object?>> lines, String remarks, {bool submit = true}) async {
      Res r;
      if (app) {
        r = await s.post('orders.php', {'action': 'quote', 'sap_code': sap, 'items': [for (final l in lines) {'item': l['item'], 'qty': l['qty']}]});
        final ql = (((r.json as Map?)?['quote'] as Map?)?['lines'] as List? ?? []).cast<Map>();
        r = await s.post('orders.php', {'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': remarks, 'submit': submit,
            'client_ref': 'cc${DateTime.now().microsecondsSinceEpoch}', 'items': [for (final l in ql) {'item': l['item'], 'ea': l['paid']}]});
      } else {
        r = await s.post('orders.php', {'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': remarks, 'submit': submit,
            'items': [for (final l in lines) {'item': l['item'], 'ea': (l['qty'] as int) * (l['per'] as int)}]});
      }
      check(r.status == 200, '[$tag] place order', r.body);
      return (r.json as Map?)?['order'] as Map?;
    }

    Future<Map?> get(Session s, Object? id) async => ((await s.get('orders.php', {'action': 'get', 'id': '$id'})).json as Map?)?['order'] as Map?;

    // (1) Rohan Regional Officer places and submits; the HPCL Super Admin rejects; the officer edits and resubmits; the HPCL Super Admin approves;
    //     the officer confirms the payment.
    final p = await as(placer), a = await as(approver);
    if (p == null || a == null) return null;
    final lines = [{'item': 'HP DEF - 1X20L', 'qty': 100, 'per': 1}, {'item': 'HP DEF - 1X5L', 'qty': 15, 'per': 4}];
    var o = await make(p, lines, '$marker rohan');
    if (o == null) return null;
    check(o['status'] == 'pending', '[$tag] submitted -> pending');
    var ao = await get(a, o['id']);
    check(ao?['can']?['decide'] == true, '[$tag] it waits for the HPCL Super Admin (can.decide)');
    var r = await a.post('orders.php', {'action': 'reject', 'id': o['id'], 'comment': 'Please order 200 EA', 'seen_updated_at': ao?['updated_at']});
    check(r.status == 200 && ((r.json as Map?)?['order'] as Map?)?['status'] == 'rejected', '[$tag] rejected with a comment', r.body);
    o = await get(p, o['id']);
    check(o?['can']?['edit'] == true && o?['can']?['submit'] == true, '[$tag] the placer may edit and resubmit the rejected order');
    final items2 = app
        ? [for (final l in ((((await p.post('orders.php', {'action': 'quote', 'id': o!['id'], 'sap_code': sap, 'items': [{'item': 'HP DEF - 1X20L', 'qty': 200}]})).json as Map?)?['quote'] as Map?)?['lines'] as List)) {'item': (l as Map)['item'], 'ea': l['paid']}]
        : [{'item': 'HP DEF - 1X20L', 'ea': 200}];
    r = await p.post('orders.php', {'action': 'save', 'id': o!['id'], 'sap_code': sap, 'remarks': '$marker rohan', 'submit': true, 'items': items2});
    check(r.status == 200 && ((r.json as Map?)?['order'] as Map?)?['status'] == 'pending', '[$tag] edited and resubmitted', r.body);
    ao = await get(a, o['id']);
    r = await a.post('orders.php', {'action': 'approve', 'id': o['id'], 'seen_updated_at': ao?['updated_at']});
    check(r.status == 200 && ((r.json as Map?)?['order'] as Map?)?['delivery_stage'] == 'transit', '[$tag] approved -> in transit', r.body);
    o = await get(p, o['id']);
    check(o?['can']?['pay_confirm'] == true, '[$tag] the placer may confirm the payment');
    r = await p.post('orders.php', {'action': 'reject_payment', 'id': o!['id'], 'reason': 'Not received yet'});
    check(r.status == 200, '[$tag] payment rejected with a reason', r.body);
    r = await p.post('orders.php', {'action': 'confirm_payment', 'id': o['id'], 'utr': 'UTR${tag.toUpperCase()}12345'});
    check(r.status == 200 && ((((r.json as Map?)?['order'] as Map?)?['pay'] as Map?)?['status']) == 'confirmed', '[$tag] payment confirmed with the UTR', r.body);

    // files: the server's own checks, then the receipt and the Proof of Delivery (in that order), then a return of the completed order
    r = await p.upload('orders.php', {'action': 'upload_pod', 'id': '${o['id']}'}, 'pod.pdf', tinyPdf('pod'));
    check(r.status == 409 && '${(r.json as Map?)?['error']}'.contains('receipt first'), '[$tag] POD before the receipt -> 409', r.body);
    r = await p.upload('orders.php', {'action': 'upload_receipt', 'id': '${o['id']}'}, 'fake.pdf', utf8.encode('not a pdf at all'));
    check(r.status == 422 && '${(r.json as Map?)?['error']}'.contains('does not look like'), '[$tag] fake PDF -> 422', r.body);
    r = await p.upload('orders.php', {'action': 'upload_receipt', 'id': '${o['id']}'}, 'tool.exe', [0x4D, 0x5A, 0, 0]);
    check(r.status == 422, '[$tag] .exe -> 422', r.body);
    r = await p.upload('orders.php', {'action': 'upload_receipt', 'id': '${o['id']}'}, 'big.pdf', [...tinyPdf('big'), ...List.filled(10 * 1024 * 1024, 32)]);
    check(r.status == 413, '[$tag] over 10 MB -> 413', '${r.status} ${r.body.length > 200 ? r.body.substring(0, 200) : r.body}');
    final receipt = tinyPdf('receipt $tag $marker');
    r = await p.upload('orders.php', {'action': 'upload_receipt', 'id': '${o['id']}'}, 'receipt.pdf', receipt);
    check(r.status == 200 && (((r.json as Map?)?['order'] as Map?)?['can'] as Map?)?['upload_pod'] == true, '[$tag] receipt uploaded -> POD now allowed', r.body);
    final pod = tinyPdf('pod $tag $marker');
    r = await p.upload('orders.php', {'action': 'upload_pod', 'id': '${o['id']}'}, 'pod.pdf', pod);
    check(r.status == 200 && ((r.json as Map?)?['order'] as Map?)?['delivery_stage'] == 'delivered', '[$tag] POD uploaded -> delivered', r.body);
    r = await p.upload('orders.php', {'action': 'upload_pod', 'id': '${o['id']}'}, 'pod.pdf', pod);
    check(r.status == 409, '[$tag] a second POD -> 409', r.body);
    // the files come back byte for byte, to the approver too (the other way of signing in reads what this one wrote)
    for (final f in [('payment', receipt), ('pod', pod)]) {
      final (st, got, _) = await a.bytes('orders.php', {'action': 'file_download', 'id': '${o['id']}', 'kind': f.$1});
      check(st == 200 && got.length == f.$2.length && String.fromCharCodes(got) == String.fromCharCodes(f.$2), '[$tag] ${f.$1} downloads byte for byte', 'HTTP $st, ${got.length} bytes');
    }
    o = await get(p, o['id']);
    check(o?['can']?['return_request'] == true, '[$tag] completed: a return may be requested');
    r = await p.post('orders.php', {'action': 'return_request', 'id': o!['id'], 'reason': 'Damaged cans', 'credit_note': 'CN-$tag'});
    check(r.status == 200, '[$tag] return requested', r.body);
    final rid = ((r.json as Map?)?['ret'] as Map?)?['id'];
    final su0 = await as(superadmin);
    if (su0 != null) {
      final rl = await su0.get('orders.php', {'action': 'return_list', 'status': 'pending'});
      final row = (((rl.json as Map?)?['returns'] as List?) ?? []).cast<Map>().where((x) => x['id'] == rid).firstOrNull;
      check(row?['can_decide'] == true, '[$tag] the super admin may decide the return');
      r = await su0.post('orders.php', {'action': 'return_decide', 'rid': rid, 'approve': false, 'comment': ''});
      check(r.status == 422, '[$tag] rejecting a return needs a reason', r.body);
      r = await su0.post('orders.php', {'action': 'return_decide', 'rid': rid, 'approve': true, 'comment': 'OK'});
      check(r.status == 200 && ((r.json as Map?)?['ret'] as Map?)?['status'] == 'approved', '[$tag] return approved', r.body);
      su0.close();
    }
    final rohanOrder = await get(p, o['id']);

    // (2) an outlet login places an order; the Rohan super admin approves it (an HPCL order: Sales Order + Tax Invoice)
    final ol = await as(outlet), su = await as(superadmin);
    Map? hpclOrder;
    if (ol != null && su != null) {
      final ho = await make(ol, [{'item': 'HP DEF - 1X20L', 'qty': 33, 'per': 1}], '$marker outlet');
      if (ho != null) {
        final so = await get(su, ho['id']);
        check(so?['can']?['decide'] == true, '[$tag] the outlet order waits for the Rohan super admin');
        r = await su.post('orders.php', {'action': 'approve', 'id': ho['id'], 'seen_updated_at': so?['updated_at']});
        check(r.status == 200, '[$tag] outlet order approved by the super admin', r.body);
        hpclOrder = await get(su, ho['id']);
        check(hpclOrder?['can']?['decide'] == false && (await get(ol, ho['id']))?['can']?['pay_confirm'] == false, '[$tag] after approval nobody decides; the outlet cannot confirm payment');
      }
      ol.close();
      su.close();
    }
    p.close();
    a.close();
    return {'rohan': rohanOrder, 'hpcl': hpclOrder};
  }

  final web = await run(false, 'web');
  final app = await run(true, 'app');
  String norm(Map? o) => o == null
      ? 'null'
      : jsonEncode({
          for (final k in ['status', 'delivery_stage', 'doc_type', 'tax_inv', 'zone', 'state', 'ro', 'sap_code', 'outlet', 'total_ea', 'total_vol', 'created_by', 'decided_by', 'review_comment', 'placed_role'])
            k: o[k],
          'pay': o['pay'] == null ? null : {'status': (o['pay'] as Map)['status'], 'by': (o['pay'] as Map)['by']},
          'items': [for (final i in (o['items'] as List)) {for (final k in ['item', 'paid', 'foc', 'ea', 'vol', 'rate', 'gst']) k: (i as Map)[k]}],
          'events': [for (final e in (o['events'] as List? ?? [])) '${(e as Map)['action']}:${e['from_status']}>${e['to_status']}:${e['user_label']}'],
          'can': o['can'],
          'ret': o['ret'] == null ? null : {for (final k in ['status', 'reason', 'requested_by', 'decided_by_name']) k: (o['ret'] as Map)[k]},
          'files': [for (final k in ['receipt', 'pod']) (o[k] as Map?)?['name']],
        });
  check(norm(web?['rohan']) == norm(app?['rohan']), 'e2e: Rohan order ends in the same state (web way = app way)', '\n web ${norm(web?['rohan'])}\n app ${norm(app?['rohan'])}');
  check(norm(web?['hpcl']) == norm(app?['hpcl']), 'e2e: outlet order ends in the same state (web way = app way)', '\n web ${norm(web?['hpcl'])}\n app ${norm(app?['hpcl'])}');
  check(web?['rohan']?['status'] == 'approved' && web?['rohan']?['pay']?['status'] == 'confirmed' && web?['rohan']?['total_ea'] == 214
      && web?['rohan']?['delivery_stage'] == 'delivered' && web?['rohan']?['ret']?['status'] == 'approved', 'e2e: end state is paid, delivered and returned, 200 + 14 FOC EA');
}

/// Phase 3: the server's preview (quote) equals what a save stores; amounts follow the web's formula; an app order equals the same web order
/// line by line; client_ref makes a repeated / concurrent / interrupted save create ONE order. Drafts only, all deleted again.
Future<void> orderCreationChecks(Session web, Map meta, String sap) async {
  stdout.writeln('  order creation (quote, client_ref, app = web)');
  final app = await tokenLogin(web.base, seeds.firstWhere((x) => x[0] == 'rohan_c1'));
  if (app == null) return;
  final products = <String, Map>{for (final p in (meta['products'] as List? ?? [])) '${(p as Map)['name']}': p};
  final prices = <String, Map>{for (final p in (meta['prices'] as List? ?? [])) '${(p as Map)['item']}': p};
  final names = products.keys.toList();
  final hp20 = names.firstWhere((n) => n.startsWith('HP DEF') && products[n]!['per_carton'] == 1, orElse: () => names.first);
  final ctn = names.firstWhere((n) => products[n]!['per_carton'] > 1, orElse: () => '');
  final other20 = names.firstWhere((n) => n != hp20 && products[n]!['per_carton'] == 1, orElse: () => '');
  final created = <Object?>[];

  // (1) quote = save, for quantities around the FOC steps and a carton product
  for (final form in [
    [ [hp20, 20] ], [ [hp20, 33] ], [ [hp20, 42] ], [ [hp20, 100] ], [ [hp20, 1200] ],
    if (ctn.isNotEmpty) [ [ctn, 15], [hp20, 54] ],
    if (other20.isNotEmpty) [ [other20, 25], [hp20, 300] ],
  ]) {
    final items = [for (final l in form) {'item': l[0], 'qty': l[1]}];
    var r = await app.post('orders.php', {'action': 'quote', 'sap_code': sap, 'items': items});
    final q = (r.json as Map?)?['quote'] as Map? ?? {};
    final lines = (q['lines'] as List? ?? []).cast<Map>();
    for (final l in lines) {
      expectShape('orders.quote.lines[]', l, quoteLineShape);
      // the web's own arithmetic (orders.js dlpOf): DLP = rate x (1 + GST %) to 2 decimals; amount = DLP x the billed EA
      final pr = prices[l['item']];
      if (pr != null && pr['rate'] != null) {
        final dlp = (((pr['rate'] as num) * (1 + (pr['gst'] as num) / 100)) * 100).round() / 100;
        check(l['dlp'] == dlp, 'quote DLP = web formula (${l['item']})', '${l['dlp']} vs $dlp');
        check(((l['amount'] as num) - dlp * (l['paid'] as num)).abs() < 0.005, 'quote amount = DLP x billed EA (${l['item']})', '${l['amount']}');
      }
      check(l['paid'] == (l['qty'] as int) * (l['per_carton'] as int), 'quote paid = qty x per carton (${l['item']})');
    }
    r = await app.post('orders.php', {'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': 'contract_check quote', 'items': [for (final l in lines) {'item': l['item'], 'ea': l['paid']}]});
    final o = (r.json as Map?)?['order'] as Map?;
    check(o != null, 'save of the quoted form -> 200', r.body);
    if (o == null) continue;
    created.add(o['id']);
    final saved = <String, Map>{for (final i in (o['items'] as List)) '${(i as Map)['item']}': i};
    for (final l in lines) {
      final i = saved[l['item']];
      check(i != null && i['paid'] == l['paid'] && i['foc'] == l['foc'] && i['ea'] == l['ea'] && i['vol'] == l['vol'],
          'quote = saved line (${l['item']} x ${l['qty']})', 'quote $l / saved $i');
    }
    check(o['total_ea'] == (q['totals'] as Map)['ea'] && o['total_vol'] == (q['totals'] as Map)['vol'], 'quote totals = saved totals $form');
  }

  // (2) the same order made by the web (cookie session, the web's payload: EA = cartons x cans per carton) and by the app (token, quote -> save)
  final form = [[hp20, 100], if (ctn.isNotEmpty) [ctn, 20]];
  final webItems = [for (final l in form) {'item': l[0], 'ea': (l[1] as int) * (products[l[0]]!['per_carton'] as int)}];
  var r = await web.post('orders.php', {'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': 'contract_check web=app', 'items': webItems});
  final wo = (r.json as Map?)?['order'] as Map?;
  r = await app.post('orders.php', {'action': 'quote', 'sap_code': sap, 'items': [for (final l in form) {'item': l[0], 'qty': l[1]}]});
  final ql = (((r.json as Map?)?['quote'] as Map?)?['lines'] as List? ?? []).cast<Map>();
  r = await app.post('orders.php', {'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': 'contract_check web=app', 'client_ref': 'cc-webapp-${DateTime.now().microsecondsSinceEpoch}',
      'items': [for (final l in ql) {'item': l['item'], 'ea': l['paid']}]});
  final ao = (r.json as Map?)?['order'] as Map?;
  if (wo != null && ao != null) {
    created..add(wo['id'])..add(ao['id']);
    String norm(Map o) => jsonEncode({
          for (final k in ['status', 'doc_type', 'zone', 'state', 'ro', 'sap_code', 'outlet', 'total_ea', 'total_vol', 'remarks', 'created_by']) k: o[k],
          'items': [for (final i in (o['items'] as List)) {for (final k in ['item', 'paid', 'foc', 'ea', 'vol', 'rate', 'gst']) k: (i as Map)[k]}],
        });
    check(norm(wo) == norm(ao), 'app order = web order, line by line', '\n web ${norm(wo)}\n app ${norm(ao)}');
  } else {
    check(false, 'web and app orders saved', r.body);
  }

  // (3) client_ref: a repeat, two at the same moment, and a request cut off before its answer all make ONE order
  final body = {'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': 'contract_check client_ref', 'items': [{'item': hp20, 'ea': 100}]};
  final ref1 = 'cc-rep-${DateTime.now().microsecondsSinceEpoch}';
  final a1 = await app.post('orders.php', {...body, 'client_ref': ref1});
  final a2 = await app.post('orders.php', {...body, 'client_ref': ref1});
  final id1 = ((a1.json as Map?)?['order'] as Map?)?['id'];
  created.add(id1);
  check(id1 != null && ((a2.json as Map?)?['order'] as Map?)?['id'] == id1 && (a2.json as Map?)?['replayed'] == true, 'same client_ref again -> same order (replayed)', a2.body);

  final ref2 = 'cc-par-${DateTime.now().microsecondsSinceEpoch}';
  final both = await Future.wait([app.post('orders.php', {...body, 'client_ref': ref2}), app.post('orders.php', {...body, 'client_ref': ref2})]);
  final ids = {for (final b in both) ((b.json as Map?)?['order'] as Map?)?['id']};
  created.addAll(ids);
  check(ids.length == 1 && ids.first != null, 'two saves at the same moment with one client_ref -> one order', '${both.map((b) => b.body)}');

  // cut off: the request is sent and the connection closed before the answer is read; the retry must find that order, not make another
  final ref3 = 'cc-cut-${DateTime.now().microsecondsSinceEpoch}';
  final raw = jsonEncode({...body, 'client_ref': ref3, 'csrf': app.csrf});
  final sock = await Socket.connect(app.base.host, app.base.port);
  sock.write('POST /orders.php?action=save HTTP/1.1\r\nHost: ${app.base.host}\r\nAuthorization: Bearer ${app.bearer}\r\nContent-Type: application/json\r\n'
      'Content-Length: ${utf8.encode(raw).length}\r\nConnection: close\r\n\r\n$raw');
  await sock.flush();
  sock.destroy();
  await Future<void>.delayed(const Duration(milliseconds: 1500));
  final a3 = await app.post('orders.php', {...body, 'client_ref': ref3});
  final id3 = ((a3.json as Map?)?['order'] as Map?)?['id'];
  created.add(id3);
  r = await app.get('orders.php', {'action': 'list', 'status': 'draft'});
  final same = ((r.json as Map?)?['orders'] as List? ?? []).where((o) => (o as Map)['remarks'] == 'contract_check client_ref').length;
  check(id3 != null && same == 3, 'interrupted save + retry -> one order (3 client_ref drafts in all: repeat, parallel, cut off)', 'drafts with the marker: $same, retry ${a3.body}');

  // a client_ref that is not valid is refused (nothing saved)
  r = await app.post('orders.php', {...body, 'client_ref': 'bad ref!'});
  check(r.status == 400, 'bad client_ref -> 400', 'got ${r.status}');

  for (final id in created.toSet()) {
    if (id == null) continue;
    r = await app.post('orders.php', {'action': 'delete', 'id': id});
    check(r.status == 200, 'clean up draft $id', r.body);
  }
  app.close();
}

Future<void> logoutChecks(Session s, String who) async {
  final r1 = await s.post('auth.php', {'action': 'logout'}, withCsrf: false);
  check(r1.status == 200 && (r1.json as Map?)?['ok'] == true, '$who logout');
  final r2 = await s.get('orders.php', {'action': 'meta'});
  check(r2.status == 401, '$who after logout orders.meta -> 401', 'got ${r2.status}');
  if (s.bearer != null) {
    check(code(r2) == 'token_revoked', '$who token revoked by logout', code(r2));
    final r3 = await s.post('app.php', {'action': 'token_refresh', 'refresh_token': s.refresh}, withCsrf: false);
    check(r3.status == 401, '$who refresh after logout -> 401', 'got ${r3.status}');
  }
  s.close();
}

/// The token life cycle: invalid / expired / refreshed / reused / revoked tokens, the fallback header, devices, app_version.
Future<void> tokenChecks(Uri base, {required bool write}) async {
  stdout.writeln('token life cycle');
  final anon = Session(base);
  var r = await anon.get('app.php', {'action': 'app_version', 'platform': 'android'});
  expectShape('app.app_version', r.json, {'ok': 'b', 'min_app_version': 's', 'latest': 's', 'update_url': 's', 'message': 's'});
  r = await anon.post('app.php', {'action': 'token_issue'}, withCsrf: false);
  check(r.status == 401, 'token_issue without a sign-in -> 401', 'got ${r.status}');
  r = await anon.post('app.php', {'action': 'token_refresh', 'refresh_token': 'x' * 43}, withCsrf: false);
  check(r.status == 401 && code(r) == 'token_invalid', 'refresh with unknown token -> 401 token_invalid', r.body);
  r = await anon.post('app.php', {'action': 'device_register', 'fcm_token': 'abc', 'platform': 'ios'}, withCsrf: false);
  check(r.status == 401, 'device_register without token -> 401', 'got ${r.status}');
  anon.close();

  final bad = Session(base)..bearer = 'A' * 43;
  r = await bad.get('orders.php', {'action': 'meta'});
  check(r.status == 401 && code(r) == 'token_invalid', 'unknown bearer -> 401 token_invalid', r.body);
  expectShape('error(token)', r.json, {'ok': 'b', 'error': 's', 'code': 's'});
  bad.close();

  final seed = seeds.firstWhere((x) => x[0] == 'rohan_c1');
  // token_issue needs the csrf of the sign-in
  final cs = await login(base, seed);
  if (cs != null) {
    r = await cs.post('app.php', {'action': 'token_issue', 'csrf': 'x' * 64}, withCsrf: false);
    check(r.status == 403, 'token_issue with wrong csrf -> 403', 'got ${r.status}');
    cs.close();
  }

  // fallback header X-App-Authorization (for hosts that strip Authorization)
  final a = await tokenLogin(base, seed);
  if (a == null) return;
  final fb = Session(base)
    ..bearer = a.bearer
    ..bearerHeader = 'X-App-Authorization';
  r = await fb.get('orders.php', {'action': 'meta'});
  check(r.status == 200, 'X-App-Authorization header works', 'got ${r.status}');
  fb.close();

  // devices
  r = await a.post('app.php', {'action': 'device_register', 'fcm_token': 'contract-check-token', 'platform': 'android', 'app_version': '1.0.0'}, withCsrf: false);
  check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'device_register -> ok', r.body);
  r = await a.post('app.php', {'action': 'device_register', 'fcm_token': 'contract-check-token', 'platform': 'android', 'app_version': '1.0.1'}, withCsrf: false);
  check(r.status == 200, 'device_register again (same phone) -> ok', r.body);
  r = await a.post('app.php', {'action': 'device_register', 'fcm_token': 'x', 'platform': 'windows'}, withCsrf: false);
  check(r.status == 422, 'device_register bad platform -> 422', 'got ${r.status}');
  r = await a.post('app.php', {'action': 'device_unregister', 'fcm_token': 'contract-check-token'}, withCsrf: false);
  check(r.status == 200, 'device_unregister -> ok', r.body);

  // refresh: a new pair; the old access token stops working; using the old refresh token again signs the whole session out
  final oldAccess = a.bearer, oldRefresh = a.refresh;
  r = await a.post('app.php', {'action': 'token_refresh', 'refresh_token': oldRefresh}, withCsrf: false);
  check(r.status == 200, 'token_refresh -> 200', r.body);
  expectShape('app.token_refresh', r.json, tokenShape);
  final nj = r.json as Map? ?? {};
  a
    ..bearer = '${nj['access_token']}'
    ..refresh = '${nj['refresh_token']}'
    ..csrf = '${nj['csrf']}';
  check(a.bearer != oldAccess && a.refresh != oldRefresh, 'refresh gives a new pair');
  r = await a.get('orders.php', {'action': 'meta'});
  check(r.status == 200, 'new access token works', 'got ${r.status}');
  r = await a.post('orders.php', {'action': 'delete', 'id': 0});
  check(r.status == 409, 'new csrf works after refresh (delete id 0 -> 409)', 'got ${r.status}');
  final old = Session(base)..bearer = oldAccess;
  r = await old.get('orders.php', {'action': 'meta'});
  check(r.status == 401 && code(r) == 'token_revoked', 'old access token after refresh -> 401 token_revoked', r.body);
  r = await old.post('app.php', {'action': 'token_refresh', 'refresh_token': oldRefresh}, withCsrf: false);
  check(r.status == 401, 'reused refresh token -> 401', 'got ${r.status}');
  old.close();
  r = await a.get('orders.php', {'action': 'meta'});
  check(r.status == 401, 'reused refresh token signs the session out (theft protection)', 'got ${r.status}');
  a.close();

  // expiry (dev config APP_TEST_HOOKS: a 1-second access token)
  final e = await tokenLogin(base, seed, ttl: 1);
  if (e != null) {
    await Future<void>.delayed(const Duration(milliseconds: 2200));
    r = await e.get('orders.php', {'action': 'meta'});
    check(r.status == 401 && code(r) == 'token_expired', 'expired access token -> 401 token_expired', r.body);
    r = await e.post('app.php', {'action': 'token_refresh', 'refresh_token': e.refresh}, withCsrf: false);
    check(r.status == 200, 'refresh after expiry -> 200', 'got ${r.status}');
    e.bearer = '${(r.json as Map?)?['access_token']}';
    r = await e.get('orders.php', {'action': 'meta'});
    check(r.status == 200, 'refreshed token works', 'got ${r.status}');
    // revoke this device
    r = await e.post('app.php', {'action': 'token_revoke'}, withCsrf: false);
    check(r.status == 200, 'token_revoke -> ok', r.body);
    r = await e.get('orders.php', {'action': 'meta'});
    check(r.status == 401 && code(r) == 'token_revoked', 'revoked token -> 401 token_revoked', r.body);
    e.close();
  }

  // revoke all: signing out everywhere ends the other app sessions of the account
  final p1 = await tokenLogin(base, seed), p2 = await tokenLogin(base, seed);
  if (p1 != null && p2 != null) {
    r = await p1.post('app.php', {'action': 'token_revoke', 'all': true}, withCsrf: false);
    check(r.status == 200, 'token_revoke all -> ok', r.body);
    r = await p2.get('orders.php', {'action': 'meta'});
    check(r.status == 401, 'revoke all ends the other session', 'got ${r.status}');
    p1.close();
    p2.close();
  }

  // a web sign-in is not affected by app tokens, and the web cannot use app.php token actions without signing in
  final w = await login(base, seed);
  if (w != null) {
    r = await w.get('orders.php', {'action': 'meta'});
    check(r.status == 200, 'web session works alongside app tokens', 'got ${r.status}');
    w.close();
  }

  if (write) await passwordChangeFlow(base);
}

/// Changing the password in the app keeps that device signed in, clears must_change_password and signs the account's other app sessions out.
/// Uses the fixture outlet with the rule password and puts the password back afterwards (dev only, --write --fixtures).
Future<void> passwordChangeFlow(Uri base) async {
  final seed = fixtures.firstWhere((f) => f[3] == 'outlet_rule');
  final a = await tokenLogin(base, seed), b = await tokenLogin(base, seed);
  if (a == null || b == null) return;
  stdout.writeln('  password change in the app (${seed[0]})');
  const temp = 'Changed#2026';
  var r = await a.post('auth.php', {'action': 'change_password', 'current_password': seed[1], 'new_password': temp});
  check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'change_password (token) -> ok', r.body);
  r = await a.get('auth.php', {'action': 'check'});
  check(r.status == 200 && (r.json as Map?)?['must_change_password'] == false, 'after the change: this device stays signed in, must_change false', r.body);
  r = await b.get('orders.php', {'action': 'meta'});
  check(r.status == 401, 'after the change: the other app session is signed out', 'got ${r.status}');
  a.close();
  b.close();
  // a password changed on the WEB (cookie session) ends every app session of the account
  final c = await tokenLogin(base, [seed[0], temp, seed[2], seed[3]]);
  final w = await login(base, [seed[0], temp, seed[2], seed[3]]);
  if (c == null || w == null) return;
  r = await w.post('auth.php', {'action': 'change_password', 'current_password': temp, 'new_password': seed[1]});   // also puts the rule password back
  check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'web change_password -> ok (password restored)', r.body);
  r = await c.get('orders.php', {'action': 'meta'});
  check(r.status == 401 && code(r) == 'token_revoked', 'password changed on the web -> app token 401 token_revoked', r.body);
  c.close();
  w.close();
}

/// Dev-only accounts for the roles the seed lacks, made through the portal's own admin actions (idempotent).
Future<void> makeFixtures(Uri base) async {
  stdout.writeln('fixtures (dev only)');
  final su = await login(base, seeds.first);
  if (su == null) return;
  Future<void> ok(Res r, String what) async {
    final j = r.json as Map? ?? {};
    final exists = '${j['error']}'.toLowerCase().contains('already');
    check(r.status == 200 && (j['ok'] == true || exists), 'fixture $what', r.body);
  }
  await ok(await su.post('auth.php', {'action': 'add_super_admin', 'username': 'fx_hsuper', 'password': fxPass, 'label': 'FX HPCL Super Admin', 'org': 'hpcl'}), 'HPCL Super Admin');
  await ok(await su.post('auth.php', {'action': 'add_regional_officer', 'parent': 'rohan_c1', 'username': 'fx_rohan_ro', 'password': fxPass, 'label': 'FX Rohan Regional',
      'ro': 'BHOPAL RET RO', 'sales_areas': ['BHOPAL RETAIL SA']}), 'Rohan Regional Officer');
  await ok(await su.post('auth.php', {'action': 'outlet_add', 'sap_code': '41000048', 'password': fxPass, 'label': 'FX Outlet'}), 'outlet login');
  await ok(await su.post('auth.php', {'action': 'outlet_add', 'sap_code': '41000049', 'label': 'FX Rule Outlet'}), 'outlet login (rule password)');
  su.close();
}

// ── main ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────
Future<void> main(List<String> args) async {
  var base = 'http://127.0.0.1:8100/';
  var write = false, makeFx = false, e2e = false;
  var mode = 'both';
  String? shapesFile;
  final allowed = {'127.0.0.1', 'localhost', '10.0.2.2'};
  for (var i = 0; i < args.length; i++) {
    switch (args[i]) {
      case '--base':
        base = args[++i];
      case '--write':
        write = true;
      case '--shapes':
        shapesFile = args[++i];
      case '--allow-host':
        allowed.add(args[++i]);
      case '--fixtures':
        makeFx = true;
      case '--e2e':
        e2e = true;
      case '--mode':
        mode = args[++i];
      default:
        stderr.writeln('Unknown option ${args[i]}');
        exit(2);
    }
  }
  if (!base.endsWith('/')) base = '$base/';
  final uri = Uri.parse(base);
  if (!allowed.contains(uri.host)) {
    stderr.writeln('Refusing to run against ${uri.host}: only dev hosts are allowed (add --allow-host for staging). Never production.');
    exit(2);
  }
  stdout.writeln('Contract check against $base${write ? ' (with write flow)' : ''}\n');
  try {
    await anonymousChecks(uri);
    if (makeFx) await makeFixtures(uri);
    final all = [...seeds, if (makeFx) ...fixtures];
    for (final token in [if (mode != 'token') false, if (mode != 'cookie') true]) {
      for (final seed in all) {
        await roleChecks(uri, seed, write: write, token: token);
      }
    }
    if (mode != 'cookie') await tokenChecks(uri, write: write && makeFx);
    if (e2e) await lifecycleE2E(uri);
    if (e2e) await docPermsE2E(uri);
    if (e2e) await sapImportE2E(uri);
    if (e2e) await phase8E2E(uri);
  } on SocketException catch (e) {
    stderr.writeln('Cannot reach $base (${e.message}). Is the dev server running? (main/dev/mac/start.sh)');
    exit(3);
  }

  if (shapesFile != null) {
    final b = StringBuffer('# Observed response shapes (${DateTime.now().toIso8601String()}, $base)\n\n');
    for (final e in observed.entries) {
      b.writeln('## ${e.key}\n```\n${e.value.entries.map((k) => '${k.key}: ${k.value}').join('\n')}\n```\n');
    }
    File(shapesFile).writeAsStringSync(b.toString());
    stdout.writeln('\nShapes written to $shapesFile');
  }
  stdout.writeln('\n$passed passed, ${failures.length} failed');
  if (failures.isNotEmpty) {
    for (final f in failures) {
      stdout.writeln(' - $f');
    }
    exit(1);
  }
}
