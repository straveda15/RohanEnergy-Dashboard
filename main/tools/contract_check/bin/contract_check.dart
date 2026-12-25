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
//   --e2e-only L      with --e2e: only these end-to-end runs (comma list of lifecycle, docperms, sapimport, phase8, phase9), e.g. while
//                     someone is using the dev copy and settings must not change under them
//   --admin U:P       sign in as this Rohan Energy Super Admin instead of the seed "superadmin" (e.g. fx_rsuper:Fixture#2026 when the seed
//                     account's password was changed by hand on the dev copy)
//   --e2e             also run the order life cycle across roles (create, submit, approve / reject, resubmit, confirm payment) the web's way
//                     and the app's way, and compare the end states. Leaves approved orders in the dev database (reset.sh clears them).
//
// Exit code 0 = every check passed. Uses the seed logins of README.txt, which exist only on dev / staging copies.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

// ── seed logins (README.txt "TEST LOGINS"): [username, password, sign-in tab, expected role] ─────────────────────────────
final seeds = <List<String>>[
  ['superadmin', saPass, 'rohan', 'admin'],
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
  ['fx_entry', fxPass, 'rohan', 'entry'],   // a Data Entry operator (role "entry"): the Data Entry tab, no orders
];
/// A second Rohan Energy Super Admin (made by --fixtures): the Phase 9 checks rename and manage Super Admins without touching the seed one.
const fxRsuper = ['fx_rsuper', fxPass, 'rohan', 'admin'];

/// The pages each role sees on the web (index.html + orders.js), in order. auth.php "check" must return exactly these.
const expectedPages = <String, List<String>>{
  'admin': ['dashboard', 'rawdata', 'mis', 'admin', 'approvals', 'allorders', 'returns', 'neworder', 'inventory', 'purchase', 'foc', 'sap', 'roreport', 'perms', 'zones', 'outlets'],
  'legacy': ['dashboard', 'rawdata', 'mis'],
  'entry': ['entry', 'dashboard', 'rawdata', 'mis'],
  'rohan_zone': ['dashboard', 'rawdata', 'neworder', 'myorders', 'approvals', 'returns', 'sap', 'team', 'roreport', 'mis'],
  'hpcl_zone': ['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'team', 'roreport', 'outlets', 'mis'],
  'hpcl_super': ['dashboard', 'rawdata', 'mis', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'roreport', 'zones', 'outlets'],
  'rohan_regional': ['dashboard', 'rawdata', 'neworder', 'myorders', 'approvals', 'returns', 'sap', 'mis'],
  'outlet': ['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'officers', 'mis'],
  'outlet_rule': ['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'officers', 'mis'],
};
/// Signed in with a published / rule-based password -> the app must force a password change.
/// superadmin's dev password: the kit's, unless SA_PASS says otherwise (it was changed by hand on 8 Dec 2026; docs/TEST-ACCOUNTS.md)
final saPass = Platform.environment['SA_PASS'] ?? 'Admin#12345';
const kitPasswords = {'Admin#12345', 'Rohan#12345', 'Hpcl#12345', 'Legacy#12345'};   // the kit's published passwords: the app asks for a new one
bool expectMustChange(List<String> seed) => seed[1] != fxPass && (seed[0] != 'superadmin' || kitPasswords.contains(seed[1]));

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

  /// POST (JSON + csrf) returning the raw bytes (the app's Excel downloads that send a body).
  Future<(int, List<int>, String, String)> postBytes(String path, Map<String, Object?> body) async {
    final req = await _client.openUrl('POST', base.resolve(path));
    if (bearer != null) {
      req.headers.set(bearerHeader, 'Bearer $bearer');
    } else if (_cookies.isNotEmpty) {
      req.headers.set(HttpHeaders.cookieHeader, _cookies.entries.map((e) => '${e.key}=${e.value}').join('; '));
    }
    req.headers.contentType = ContentType.json;
    req.write(jsonEncode({...body, 'csrf': csrf}));
    final res = await req.close();
    final out = <int>[];
    await for (final c in res) {
      out.addAll(c);
    }
    return (res.statusCode, out, res.headers.contentType?.mimeType ?? '', res.headers.value('content-disposition') ?? '');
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
  for (final a in ['dash_view', 'raw_view', 'dash_report', 'exec_html', 'admin_view', 'entry_form']) {
    r = await s.get('api.php', {'action': a});
    check(r.status == 401, 'anon api.$a -> 401', 'got ${r.status}');
  }
  r = await s.get('mis.php', {'action': 'get'});
  check(r.status == 401, 'anon mis.get -> 401', 'got ${r.status}');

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
  await phase9Checks(s, who, role, token: token);
  await phase10Checks(s, who, role);
  await phase11Checks(s, who, role);
  if (role == 'legacy' || role == 'entry') {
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
  final su = await login(base, seeds.first);
  final hp = await tokenLogin(base, seeds.firstWhere((f) => f[0] == 'hpcl_c1'));
  final ol = await tokenLogin(base, fixtures.firstWhere((f) => f[0] == '41000048'));
  final sut = await tokenLogin(base, seeds.first);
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
  final sa = seeds.first, hz = seeds.firstWhere((f) => f[0] == 'hpcl_c1');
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

// ── Phase 10: Dashboard, Raw Data, MIS ─────────────────────────────────────────────────────────────────────────────────────
const dashViewShape = {
  'ok': 'b', 'filters': 'm', 'active_month': 's', 'month_label': 's', 'metrics': 'l', 'targets': 'l?', 'mom': 'm?', 'charts': 'm', 'heatmap': 'm', 'top': 'm',
  'raw_count': 'n', 'raw_count_text': 's', 'sig': 's', 'rev': 'n',
};
const metricShape = {'key': 's', 'report': 's', 'tone': 's', 'label': 's', 'badge': 'm?', 'value': 's', 'sub': 's', 'vs': 's?'};
const rawViewShape = {'ok': 'b', 'cols': 'l', 'sort': 's', 'dir': 'n', 'rows': 'l', 'count': 'n', 'count_text': 's', 'shown': 'n', 'more_text': 's?', 'month_label': 's', 'q': 's'};
const misGetShape = {
  'ok': 'b', 'rev': 'n', 'can_edit': 'b', 'is_admin': 'b', 'today': 's', 'title': 's', 'rows': 'l', 'total': 'n', 'page': 'n', 'pages': 'n', 'per': 'n', 'sum': 'm',
  'months': 'l', 'zones': 'l', 'states': 'l', 'last': 'm?',
};

/// Phase 10, per role (read-only): every account that has the Dashboard gets its figures from api.php (the server's copy of the web page's
/// sums), the raw rows with its own columns, one outlet, the CSV / Excel exports; the MIS answers, and only its editors may read an upload.
Future<void> phase10Checks(Session s, String who, String role) async {
  final f = jsonEncode({'m': [], 'z': [], 's': [], 'r': [], 'i': [], 'os': [], 'ps': [], 'q': ''});
  var r = await s.get('api.php', {'action': 'dash_view', 'f': f});
  check(r.status == 200, '$who dash_view -> 200', '${r.status} ${r.body.length > 200 ? r.body.substring(0, 200) : r.body}');
  if (r.status == 200) {
    final j = r.json as Map;
    expectShape('api.dash_view', j, dashViewShape);
    for (final m in (j['metrics'] as List).take(3)) {
      expectShape('api.dash_view.metrics[]', m, metricShape);
    }
    expectShape('api.dash_view.charts', j['charts'], {'cumulative': 'm', 'state': 'm', 'product': 'm', 'product_daily': 'm', 'ro': 'm', 'trend': 'm'});
    expectShape('api.dash_view.top', j['top'], {'count_text': 's', 'rows': 'l'});
    final sig = await s.get('api.php', {'action': 'dash_sig', 'f': f});
    check((sig.json as Map?)?['sig'] == j['sig'], '$who dash_sig = dash_view sig');
    // a month that is not an option is dropped, as the web's restoreFilters does
    final bad = await s.get('api.php', {'action': 'dash_view', 'f': jsonEncode({'m': ['1999-01']})});
    check((((bad.json as Map?)?['filters'] as Map?)?['selected'] as Map?)?['m'] is List && ((((bad.json as Map)['filters'] as Map)['selected'] as Map)['m'] as List).isEmpty,
        '$who dash_view drops a month that is not an option');
    final top = ((j['top'] as Map)['rows'] as List);
    if (top.isNotEmpty) {
      final d = await s.get('api.php', {'action': 'outlet_dive', 'f': f, 'name': '${(top.first as Map)['outlet']}'});
      expectShape('api.outlet_dive', d.json, {'ok': 'b', 'found': 'b', 'title': 's', 'meta': 's', 'cards': 'l', 'months': 'l', 'cols': 'l', 'rows': 'l'});
    }
  }
  r = await s.get('api.php', {'action': 'raw_view', 'f': f, 'sort': 'vol', 'dir': '1', 'limit': '5'});
  expectShape('api.raw_view', r.json, rawViewShape);
  if (r.status == 200) {
    final j = r.json as Map;
    check((j['rows'] as List).length <= 5, '$who raw_view keeps to the limit');
    final hidden = [for (final c in j['cols'] as List) '${(c as Map)['key']}'];
    check(hidden.isNotEmpty, '$who raw_view has columns');
  }
  var (st, body, ct) = await s.bytes('api.php', {'action': 'dash_csv', 'f': f});
  check(st == 200 && ct.contains('csv') && body.length >= 3 && body[0] == 0xEF && body[1] == 0xBB, '$who dash_csv -> CSV with the BOM', '$st $ct');
  (st, body, ct) = await s.bytes('api.php', {'action': 'dash_report', 'key': 'state', 'f': f});
  check(st == 200 ? isXlsx(body) : st == 422, '$who dash_report state -> Excel (or 422 when nothing to download)', '$st');
  r = await s.get('api.php', {'action': 'dash_report', 'key': 'nope', 'f': f});
  check(r.status == 422, '$who dash_report unknown key -> 422', '${r.status}');
  expectShape('error(422)', r.json, errorShape);
  r = await s.get('api.php', {'action': 'exec_html', 'f': f});
  expectShape('api.exec_html', r.json, {'ok': 'b', 'html': 's', 'title': 's', 'parts': 'm'});
  expectShape('api.exec_html.parts', ((r.json as Map?) ?? {})['parts'], {'title': 's', 'sub': 's', 'brand': 's', 'kpis': 'l', 'targets': 'l', 'zones': 'l', 'states': 'l', 'top': 'l', 'footer': 's'});

  // MIS
  r = await s.get('mis.php', {'action': 'get', 'per': '100', 'sort': 'desc', 'page': '1', 'lists': '1'});
  expectShape('mis.get', r.json, misGetShape);
  if (r.status != 200) return;
  final edit = (r.json as Map)['can_edit'] == true;
  if (role.startsWith('hpcl')) check(!edit, '$who (HPCL) cannot edit the MIS');
  if (role == 'admin' || role.startsWith('rohan_')) check(edit, '$who (Rohan Energy) can edit the MIS');
  final p = await s.get('mis.php', {'action': 'get', 'per': '10', 'pivots': '1'});
  expectShape('mis.get(pivots)', ((p.json as Map?) ?? {})['pivots'], {'3': 'm', '4': 'm', '5': 'm', '6': 'm'});
  r = await s.get('mis.php', {'action': 'ver'});
  expectShape('mis.ver', r.json, {'ok': 'b', 'rev': 'n'});
  // read_upload: editors only, with the security token; nothing is saved
  final csv = utf8.encode('Date,Retail Outlet Name / Bazaar Direct Customer,SAP Code,Sales Area,Regional Office,Zone,Item Name,Volume in EA\n'
      '2026-12-01,CC CHECK,1,CC AREA,CC RO,Central Zone,HP DEF - 1X20L,1\n');
  r = await s.upload('mis.php?action=read_upload', {'action': 'read_upload'}, 'cc.csv', csv, withCsrf: false);
  check(r.status == 403, '$who read_upload without the security token -> 403', '${r.status}');
  r = await s.upload('mis.php?action=read_upload', {'action': 'read_upload'}, 'cc.csv', csv);
  check(edit ? r.status == 200 : r.status == 403, '$who read_upload -> ${edit ? 200 : 403}', '${r.status}');
  if (edit && r.status == 200) {
    expectShape('mis.read_upload', r.json, {'ok': 'b', 'file': 's', 'sheet': 's', 'sheets': 'n', 'rows': 'l', 'skipped': 'l', 'months': 'm', 'missing': 'l', 'view': 'm'});
    check(((r.json as Map)['rows'] as List).length == 1, '$who read_upload reads the one row');
  }
  (st, body, ct) = await s.bytes('mis.php', {'action': 'download'});
  check(st == 200 && isXlsx(body), '$who MIS download -> the workbook', '$st $ct');
}

// ── Phase 11: Data Entry and the Admin tab ─────────────────────────────────────────────────────────────────────────────────
const entryFormShape = {'ok': 'b', 'page': 's', 'lists': 'm', 'today_free': 'b', 'form': 'm'};
const entryListsShape = {'outlets': 'l', 'districts': 'l', 'sales_areas': 'l', 'ro_codes': 'l'};
const entryFormFormShape = {'states': 'l', 'zones': 'l', 'ros': 'l', 'items': 'l', 'state_zone': 'm', 'state_ro': 'm', 'all_ros': 'l'};
const adminViewShape = {
  'ok': 'b', 'cols': 'l', 'rows': 'l', 'ids': 'l', 'count': 'n', 'count_text': 's', 'shown': 'n', 'more_text': 's?', 'month_label': 's', 'filters': 'm', 'sig': 's',
};
const adminRowShape = {'id': 'n', 'outlet': 's', 'notes': 's?', 'state_class': 's', 'cells': 'l', 'row': 'm'};

/// Who may read the Data Entry form (the "entry" role), the Admin tab's form and table (the Rohan Energy Super Admin), the duplicate check and the
/// file reader (the "entry" role, with the security token), and the answers' shapes. Read-only: nothing is saved.
Future<void> phase11Checks(Session s, String who, String role) async {
  final entry = role == 'entry', rsuper = role == 'admin';
  var r = await s.get('api.php', {'action': 'entry_form', 'page': 'entry'});
  check(entry ? r.status == 200 : r.status == 403, '$who entry_form entry -> ${entry ? 200 : 403}', '${r.status}');
  if (r.status == 200) {
    final j = r.json as Map;
    expectShape('api.entry_form(entry)', j, {...entryFormShape, 'queue_edit': 'm'});
    expectShape('api.entry_form.lists', j['lists'], entryListsShape);
    expectShape('api.entry_form.form', j['form'], entryFormFormShape);
    expectShape('api.entry_form.queue_edit', j['queue_edit'], {'states': 'l', 'zones': 'l', 'ros': 'l', 'items': 'l'});
    check(j['today_free'] == false, '$who: the Data Entry date is today only');
  } else {
    expectShape('api.entry_form error', r.json, {'error': 's'});
  }
  r = await s.get('api.php', {'action': 'entry_form', 'page': 'admin'});
  check(rsuper ? r.status == 200 : r.status == 403, '$who entry_form admin -> ${rsuper ? 200 : 403}', '${r.status}');
  if (r.status == 200) {
    final j = r.json as Map;
    expectShape('api.entry_form(admin)', j, {...entryFormShape, 'edit': 'm', 'bulk': 'm', 'cols': 'l', 'roles': 'l', 'new_roles': 'l', 'scope': 'm'});
    expectShape('api.entry_form.form(admin)', j['form'], entryFormFormShape);
    expectShape('api.entry_form.edit', j['edit'], {'states': 'l', 'zones': 'l', 'ros': 'l', 'items': 'l', 'order_status': 'l', 'payment_status': 'l'});
    expectShape('api.entry_form.bulk', j['bulk'], {'fields': 'l', 'values': 'l'});
    expectShape('api.entry_form.scope', j['scope'], {'zone': 'l', 'state': 'l', 'ro': 'l'});
    check(j['today_free'] == true, '$who: the Admin tab may choose any date');
  }
  r = await s.get('api.php', {'action': 'entry_form', 'page': 'nope'});
  check(r.status == 400, '$who entry_form unknown page -> 400', '${r.status}');

  r = await s.get('api.php', {'action': 'admin_view', 'limit': '3'});
  check(rsuper ? r.status == 200 : r.status == 403, '$who admin_view -> ${rsuper ? 200 : 403}', '${r.status}');
  if (r.status == 200) {
    final j = r.json as Map;
    expectShape('api.admin_view', j, adminViewShape);
    check((j['rows'] as List).length <= 3 && (j['ids'] as List).length == j['count'], '$who admin_view: rows keep to the limit, ids cover all');
    for (final x in (j['rows'] as List).take(2)) {
      expectShape('api.admin_view.rows[]', x, adminRowShape);
    }
    final sig = await s.get('api.php', {'action': 'dash_sig', 'f': ''});
    check((sig.json as Map?)?['sig'] == j['sig'], '$who admin_view sig = dash_sig');
  }

  // POSTs: the security token first, then the role
  final dupBody = {'action': 'entry_dup', 'rows': [{'outlet': 'CC NOBODY', 'date': '1999-01-01', 'vol': 1}]};
  r = await s.post('api.php?action=entry_dup', dupBody, withCsrf: false);
  check(r.status == 403, '$who entry_dup without the security token -> 403', '${r.status}');
  r = await s.post('api.php?action=entry_dup', dupBody);
  check(entry ? r.status == 200 : r.status == 403, '$who entry_dup -> ${entry ? 200 : 403}', '${r.status}');
  if (r.status == 200) {
    expectShape('api.entry_dup', r.json, {'ok': 'b', 'dup': 'l'});
    check(((r.json as Map)['dup'] as List).join(',') == 'false', '$who entry_dup: a made-up row is no duplicate');
  }
  final csv = base64Encode(utf8.encode('Date,Outlet Name,State,Zone,Regional Office,Item,Volume in EA,Volume in Litres\n2026-12-01,CC CHECK,CC STATE,Central Zone,CC RO,HP DEF - 1X20L,1,20\n'));
  r = await s.post('api.php?action=entry_read_upload', {'action': 'entry_read_upload', 'name': 'cc.csv', 'data': csv});
  check(entry ? r.status == 200 : r.status == 403, '$who entry_read_upload -> ${entry ? 200 : 403}', '${r.status}');
  if (r.status == 200) {
    expectShape('api.entry_read_upload', r.json, {'ok': 'b', 'rows': 'l', 'dup': 'l', 'message': 's'});
    final rows = (r.json as Map)['rows'] as List;
    check(rows.length == 1 && (rows.first as Map)['outlet'] == 'CC CHECK' && (rows.first as Map)['vol'] == 20, '$who entry_read_upload reads the one row', '$rows');
    r = await s.post('api.php?action=entry_read_upload', {'action': 'entry_read_upload', 'name': 'x.csv', 'data': base64Encode(utf8.encode('just,some,words\n'))});
    check(r.status == 200 && (r.json as Map?)?['error'] == 'No header row found in file', '$who entry_read_upload: no header row -> the web\'s message', r.body);
    r = await s.post('api.php?action=entry_read_upload', {'action': 'entry_read_upload', 'name': 'x.csv', 'data': ''});
    check(r.status == 422, '$who entry_read_upload without a file -> 422', '${r.status}');
  }
}

// ── Phase 9: Users & Zones, Regional Officers, Outlet Profiles ──────────────────────────────────────────────────────────────
const usersZonesShape = {
  'ok': 'b', 'page': 's', 'me': 'm', 'convert': 'm?', 'cards': 'l', 'filters': 'm', 'title': 's', 'summary': 'l', 'groups': 'l', 'orphans': 'm?', 'empty': 's',
  'add_regional': 'm', 'super_admins': 'm?',
};
const userRowShape = {
  'username': 's', 'label': 's', 'org': 's', 'org_short': 's', 'level': 's', 'email': 's', 'mobile': 's', 'region': 's', 'region_name': 's', 'sales_areas': 'l',
  'sales_areas_text': 's', 'sales_areas_count': 's', 'zone_line': 's', 'reg_line': 's', 'created_by': 's', 'password': 'm?',
};
const userPwShape = {'value': 's', 'recorded': 'b', 'who': 's', 'own': 'b', 'when': 's', 'hint': 's'};
const pickZoneShape = {'name': 's', 'zone': 's', 'regions': 'l'};
const pickBoxShape = {'value': 's', 'name': 's', 'on': 'b'};
const pageBoxShape = {'id': 's', 'label': 's', 'on': 'b'};
const outletRowShape = {'sap_code': 's', 'label': 's', 'region': 's', 'sales_area': 's', 'under': 's', 'under_all': 's', 'password': 'm?'};

void userRowChecks(String name, Object? row) {
  expectShape(name, row, userRowShape);
  final p = (row as Map?)?['password'];
  if (p != null) expectShape('$name.password', p, userPwShape);
}

void pickerChecks(String name, Object? zones) {
  for (final z in ((zones as List?) ?? []).take(2)) {
    expectShape('$name[]', z, pickZoneShape);
    for (final b in (((z as Map)['regions'] as List?) ?? []).take(2)) {
      expectShape('$name[].regions[]', b, pickBoxShape);
    }
  }
}

void pagesChecks(String name, Object? pages) {
  for (final p in ((pages as List?) ?? []).take(2)) {
    expectShape('$name[]', p, pageBoxShape);
  }
}

bool isXlsx(List<int> b) => b.length > 100 && b[0] == 0x50 && b[1] == 0x4b;

/// Phase 9, per role: who may read each user page, form, sheet and login sheet (the web's own rules: Users & Zones = the Super Admins, Regional
/// Officers = a Zone Officer's own list, Super Admin forms = the Rohan Energy Super Admin, Outlet Profiles = the Super Admins and HPCL Zone Officers),
/// the answers' shapes, and the security token on every POST. Read-only.
Future<void> phase9Checks(Session s, String who, String role, {required bool token}) async {
  final pages = expectedPages[role]!;
  final superA = role == 'admin' || role == 'hpcl_super', rsuper = role == 'admin';
  final anyU = superA || role == 'rohan_zone' || role == 'hpcl_zone';   // a Super Admin or a Zone Officer (with an organization): list_users' own rule
  final outletsOk = superA || role == 'hpcl_zone';
  check(pages.contains('zones') == superA, '$who has Users & Zones exactly when a Super Admin');
  check(pages.contains('outlets') == outletsOk, '$who has Outlet Profiles exactly when the server lets them manage outlets');

  var r = await s.get('auth.php', {'action': 'users_view', 'page': 'zones'});
  check(superA ? r.status == 200 : r.status == 403, '$who users_view zones -> ${superA ? 200 : 403}', '${r.status}');
  if (r.status == 200) {
    final j = r.json as Map;
    expectShape('auth.users_view(zones)', j, usersZonesShape);
    for (final c in (j['cards'] as List).take(1)) {
      expectShape('auth.users_view.cards[]', c, {'zone': 's', 'count': 's', 'officers': 'l', 'more': 's', 'warnings': 'l'});
    }
    for (final g in (j['groups'] as List).take(3)) {
      expectShape('auth.users_view.groups[]', g, {'zone_officer': 'm', 'open': 'b', 'regionals': 'l', 'empty': 's'});
      userRowChecks('auth.users_view.groups[].zone_officer', (g as Map)['zone_officer']);
      for (final x in (g['regionals'] as List).take(2)) {
        userRowChecks('auth.users_view.groups[].regionals[]', x);
      }
    }
    expectShape('auth.users_view.filters', j['filters'], {'orgs': 'l?', 'zones': 'l', 'org': 's', 'zone': 's', 'q': 's'});
    check(((j['filters'] as Map)['orgs'] == null) == (role == 'hpcl_super'), '$who: no Organization filter for the HPCL Super Admin only');
    check((j['super_admins'] != null) == rsuper, '$who: the Super Admins list only for the Rohan Energy Super Admin');
    if (j['super_admins'] != null) {
      for (final x in ((j['super_admins'] as Map)['list'] as List).take(2)) {
        expectShape('auth.users_view.super_admins.list[]', x,
            {'username': 's', 'label': 's', 'org': 's', 'type': 's', 'states': 's', 'states_more': 's', 'states_all': 's', 'created_by': 's', 'you': 'b'});
      }
    }
    if (role == 'hpcl_super') {
      final orgs = {for (final g in j['groups'] as List) ((g as Map)['zone_officer'] as Map)['org']};
      check(!orgs.contains('rohan'), '$who sees no Rohan Energy officer', '$orgs');
    }
    r = await s.get('auth.php', {'action': 'users_view', 'page': 'zones', 'q': 'zz-nobody-zz'});
    final e = r.json as Map? ?? {};
    check((e['groups'] as List?)?.isEmpty == true && '${e['empty']}'.isNotEmpty, '$who users_view search for nobody -> no groups, the empty text');
  }
  r = await s.get('auth.php', {'action': 'users_view', 'page': 'team'});
  check(anyU ? r.status == 200 : r.status == 403, '$who users_view team -> ${anyU ? 200 : 403}', '${r.status}');
  if (r.status == 200) {
    expectShape('auth.users_view(team)', r.json, {'ok': 'b', 'page': 's', 'me': 'm', 'intro': 's', 'title': 's', 'empty': 's', 'regionals': 'l'});
    for (final x in ((r.json as Map)['regionals'] as List).take(2)) {
      userRowChecks('auth.users_view(team).regionals[]', x);
    }
  }
  for (final (form, ok) in [('zo', superA), ('ro', anyU), ('sa', rsuper), ('xx', anyU)]) {
    r = await s.get('auth.php', {'action': 'user_form', 'form': form});
    final want = form == 'xx' ? (ok ? 400 : 403) : (ok ? 200 : 403);
    check(r.status == want, '$who user_form $form -> $want', '${r.status} ${r.body.length > 120 ? r.body.substring(0, 120) : r.body}');
    if (r.status != 200) continue;
    final j = r.json as Map;
    if (form == 'zo') {
      expectShape('auth.user_form(zo)', j, {'ok': 'b', 'form': 's', 'user': 'm?', 'orgs': 'l', 'zones': 'l', 'send_ros': 's', 'kids': 'i', 'org_hint': 's', 'zones_hint': 's', 'org_confirm': 'm?', 'pages': 'l?'});
      pickerChecks('auth.user_form(zo).zones', j['zones']);
      check(j['send_ros'] == (role == 'hpcl_super' ? 'always' : 'partial'), '$who zone form: regions sent ${role == 'hpcl_super' ? 'always' : 'when some are left out'}');
    } else if (form == 'ro') {
      expectShape('auth.user_form(ro)', j, {'ok': 'b', 'form': 's', 'user': 'm?', 'sales_areas': 'm', 'regions': 'l?', 'parents': '*', 'orgs': 'l?', 'parent': 's', 'pages': 'l?'});
      check(superA ? j['parents'] is List : j['regions'] is List, '$who Regional Officer form: ${superA ? 'the Zone Officers to choose' : 'their own regions'}');
    } else {
      expectShape('auth.user_form(sa)', j, {'ok': 'b', 'form': 's', 'user': 'm?', 'types': 'l', 'states': 'l', 'pages': 'l?'});
      pickerChecks('auth.user_form(sa).states', j['states']);
    }
  }
  if (superA) {
    r = await s.get('auth.php', {'action': 'user_form', 'form': 'zo', 'username': 'zz_nobody_zz'});
    check(r.status == 404, '$who user_form for someone not in their list -> 404', '${r.status}');
  }
  // officer import (the Super Admins)
  final csv = utf8.encode('Employee Name,Email ID,BU Code Description\nCC Probe,cc.probe@example.com,Nowhere RO\n');
  var up = await s.upload('auth.php', {'action': 'officer_read'}, 'officers.csv', csv);
  check(superA ? up.status == 200 : up.status == 403, '$who officer_read -> ${superA ? 200 : 403}', '${up.status} ${up.body.length > 160 ? up.body.substring(0, 160) : up.body}');
  if (up.status == 200) {
    expectShape('auth.officer_read', up.json, {'ok': 'b', 'sheets': 'l', 'levels': 'l', 'error': 's'});
    for (final sh in ((up.json as Map)['sheets'] as List).take(1)) {
      expectShape('auth.officer_read.sheets[]', sh, {'name': 's', 'level': 's', 'label': 's', 'rows': 'l'});
      for (final x in ((sh as Map)['rows'] as List).take(1)) {
        expectShape('auth.officer_read.sheets[].rows[]', x, {'name': 's', 'email': 's', 'mobile': 's', 'regionText': 's', 'ro': 's', 'zoneNames': 'l', 'sales_area': 's', 'states': 'l'});
      }
    }
    final noTok = await s.upload('auth.php', {'action': 'officer_read'}, 'officers.csv', csv, withCsrf: false);
    check(noTok.status == 403, '$who officer_read without the security token -> 403', '${noTok.status}');
    r = await s.post('auth.php', {'action': 'officer_import', 'dry_run': true, 'org': 'hpcl', 'sheets': (up.json as Map)['sheets']});
    check(r.status == 200, '$who officer_import (dry run) -> 200', r.body.length > 200 ? r.body.substring(0, 200) : r.body);
    expectShape('auth.officer_import', r.json, {'ok': 'b', 'sent': 'l', 'result': 'm?', 'table': 'l', 'note': 's', 'warn': 'b', 'confirm': 's', 'button': 's'});
    for (final t in (((r.json as Map?)?['table'] as List?) ?? []).take(1)) {
      expectShape('auth.officer_import.table[]', t, {'name': 's', 'email': 's', 'role': 's', 'region': 's', 'region_bad': 'b', 'parent': 's', 'sales_areas': 's', 'sales_areas_all': 's',
          'sales_area': 's', 'username': 's', 'password': 's', 'status': 's', 'status_label': 's', 'note': 's'});
    }
  } else {
    r = await s.post('auth.php', {'action': 'officer_import', 'dry_run': true, 'sheets': []});
    check(r.status == 403, '$who officer_import refused', '${r.status}');
  }
  var (st, by, ct, cd) = await s.postBytes('auth.php', {'action': 'officer_logins_xlsx', 'result': {'results': []}, 'sent': []});
  check(superA ? (st == 200 && isXlsx(by) && cd.contains('Officer logins.xlsx')) : st == 403, '$who officer_logins_xlsx -> ${superA ? 'the workbook' : 403}', '$st $ct $cd');
  // outlet profiles (the Super Admins and HPCL Zone Officers)
  r = await s.post('auth.php', {'action': 'outlet_view', 'page': 1});
  check(outletsOk ? r.status == 200 : r.status == 403, '$who outlet_view -> ${outletsOk ? 200 : 403}', '${r.status}');
  if (r.status == 200) {
    expectShape('auth.outlet_view', r.json, {'ok': 'b', 'title': 's', 'total': 'i', 'page': 'i', 'pages': 'i', 'per': 'i', 'rows': 'l', 'pager': 's', 'empty': 's', 'regions': 'l', 'zos': 'l?',
        'filters': 'm', 'delete_all': 's', 'import_note': 's'});
    for (final x in ((r.json as Map)['rows'] as List).take(2)) {
      expectShape('auth.outlet_view.rows[]', x, outletRowShape);
      final p = (x as Map)['password'];
      if (p != null) expectShape('auth.outlet_view.rows[].password', p, {'value': 's', 'own': 'b', 'who': 's', 'when': 's'});
    }
    check(((r.json as Map)['zos'] == null) == !superA, '$who: the Zone Officer filter for the Super Admins only');
    final nt = await s.post('auth.php', {'action': 'outlet_view', 'page': 1}, withCsrf: false);
    check(nt.status == 403, '$who outlet_view without the security token -> 403', '${nt.status}');
  }
  r = await s.post('auth.php', {'action': 'outlet_hint', 'sap_code': '12345'});
  check(outletsOk ? (r.status == 200 && (r.json as Map?)?['ok_hint'] == false) : r.status == 403, '$who outlet_hint (bad number) -> ${outletsOk ? 'not ok' : 403}', '${r.status} ${r.body}');
  if (outletsOk) expectShape('auth.outlet_hint', r.json, {'ok': 'b', 'ok_hint': 'b', 'text': 's'});
  up = await s.upload('auth.php', {'action': 'outlet_read'}, 'outlets.csv', utf8.encode('SAP_CODE,NAME\n41000050,CC Probe\n41000050,dup\nabc,bad\n'));
  check(outletsOk ? up.status == 200 : up.status == 403, '$who outlet_read -> ${outletsOk ? 200 : 403}', '${up.status} ${up.body.length > 160 ? up.body.substring(0, 160) : up.body}');
  if (up.status == 200) {
    expectShape('auth.outlet_read', up.json, {'ok': 'b', 'sheet': 's', 'rows': 'l', 'dup': 'i', 'bad': 'i', 'summary': 's', 'example': 's', 'blocks': 's', 'button': 's'});
    final j = up.json as Map;
    check((j['rows'] as List).length == 1 && j['dup'] == 1 && j['bad'] == 1, '$who outlet_read: 1 row, 1 repeated, 1 bad', '${j['rows']} ${j['dup']} ${j['bad']}');
  }
  (st, by, ct, cd) = await s.postBytes('auth.php', {'action': 'outlet_logins_xlsx', 'q': 'zz-nobody-zz'});
  check(outletsOk ? (st == 200 && isXlsx(by) && cd.contains('Outlet logins.xlsx')) : st == 403, '$who outlet_logins_xlsx -> ${outletsOk ? 'the workbook' : 403}', '$st $ct');
}

/// Can this login sign in (without counting a refusal as a failed check)?
Future<bool> canSignIn(Uri base, String u, String p, String org) async {
  final s = Session(base);
  final r = await s.post('auth.php', {'action': 'login', 'username': u, 'password': p, 'org': org}, withCsrf: false);
  s.close();
  return r.status == 200 && (r.json as Map?)?['ok'] == true;
}

/// Phase 9 end to end: accounts made and changed the app's way (token sessions, the forms the server gives) sign in on the web and in the app with the
/// same pages; page access, password resets and renames take effect on both; the server refuses what the web would not offer. Everything made is removed.
Future<void> phase9E2E(Uri base) async {
  stdout.writeln('Phase 9 e2e (accounts made the app\'s way, signed in on the web and in the app)');
  final admin = seeds.first;
  final app = await tokenLogin(base, admin), web = await login(base, admin);
  if (app == null || web == null) return;
  final stamp = DateTime.now().millisecondsSinceEpoch % 1000000;
  final zo = 'cc_zo$stamp', ro = 'cc_ro$stamp', hsa = 'cc_hsa$stamp', rs = 'cc_rs$stamp';
  const pw = 'Phase9#2026', pw2 = 'Phase9#2027';
  final made = <String>[], outlets = <String>[];
  final hpclZonePages = expectedPages['hpcl_zone']!;
  Future<List<String>> pagesOf(List<String> who, {required bool token}) async {
    final s = token ? await tokenLogin(base, who, device: 'cc_phase9') : await login(base, who);
    if (s == null) return ['<no sign-in>'];
    final r = await s.get('auth.php', {'action': 'check'});
    s.close();
    return pageIds((r.json as Map?)?['pages']);
  }
  Future<void> samePages(List<String> who, List<String> want, String what) async {
    final w = await pagesOf(who, token: false), a = await pagesOf(who, token: true);
    check(w.join(',') == a.join(','), '$what: the same pages on the web and in the app', 'web $w / app $a');
    check(w.join(',') == want.join(','), '$what: the pages of this kind of user', 'got $w, want $want');
  }
  Future<Map?> zoneRow(Session s, String u) async {
    final j = (await s.get('auth.php', {'action': 'users_view', 'page': 'zones'})).json as Map? ?? {};
    for (final g in (j['groups'] as List? ?? []).cast<Map>()) {
      if ((g['zone_officer'] as Map)['username'] == u) return g['zone_officer'] as Map;
      for (final x in (g['regionals'] as List).cast<Map>()) {
        if (x['username'] == u) return x;
      }
    }
    return null;
  }
  Map<String, Object?> zoBody(Map f, {required String username, required String label, Map<String, Object?> extra = const {}}) {
    final on = [for (final z in (f['zones'] as List).cast<Map>()) if ((z['regions'] as List).any((x) => (x as Map)['on'] == true)) z];
    final partial = on.any((z) => (z['regions'] as List).any((x) => (x as Map)['on'] != true));
    return {'username': username, 'label': label, 'role': 'zone', 'sheet_zones': [for (final z in on) z['name']],
      if (partial || f['send_ros'] == 'always') 'ros': [for (final z in on) for (final x in (z['regions'] as List).cast<Map>()) if (x['on'] == true) x['value']], ...extra};
  }
  try {
    // 1. an HPCL Zone Officer, the app's way, for the zone of an outlet that has no profile yet (step 8 makes one)
    var f = (await app.get('auth.php', {'action': 'user_form', 'form': 'zo'})).json as Map;
    String? sap, sapRo;
    for (var pg = 1; pg <= 5 && sap == null; pg++) {
      for (final x in (((await app.get('orders.php', {'action': 'sap_list', 'page': '$pg'})).json as Map?)?['rows'] as List? ?? []).cast<Map>()) {
        final h = (await app.post('auth.php', {'action': 'outlet_hint', 'sap_code': x['sap_code']})).json as Map? ?? {};
        if (h['ok_hint'] == true) {
          sap = '${x['sap_code']}';
          sapRo = '${x['ro']}';
          break;
        }
      }
    }
    check(sap != null, 'an outlet without a profile');
    final z0 = (f['zones'] as List).cast<Map>().firstWhere((z) => (z['regions'] as List).any((x) => (x as Map)['value'] == sapRo), orElse: () => (f['zones'] as List).first as Map);
    for (final z in (f['zones'] as List).cast<Map>()) {
      for (final x in (z['regions'] as List).cast<Map>()) {
        x['on'] = identical(z, z0);
      }
    }
    var r = await app.post('auth.php', {'action': 'add_user', ...zoBody(f, username: zo, label: 'CC Zone Officer'), 'password': pw, 'org': 'hpcl'});
    check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'add an HPCL Zone Officer (app)', r.body);
    made.add(zo);
    final lu = (((await web.get('auth.php', {'action': 'list_users'})).json as Map?)?['users'] as Map?)?[zo] as Map?;
    check(lu != null && lu['org'] == 'hpcl' && (lu['sheet_zones'] as List).join() == z0['name'], 'the web lists the new Zone Officer with its zone', '$lu');
    await samePages([zo, pw, 'hpcl', 'hpcl_zone'], hpclZonePages, 'new HPCL Zone Officer');
    final zrow = await zoneRow(app, zo);
    check(zrow?['zone_line'] == z0['name'] && (zrow?['password'] as Map?)?['value'] == pw, 'Users & Zones shows it with its zone and the readable password', '$zrow');
    // 2. a Regional Officer under it, made by the Zone Officer in the app (their own regions and sales areas)
    final zs = await tokenLogin(base, [zo, pw, 'hpcl', 'hpcl_zone']);
    if (zs == null) return;
    f = (await zs.get('auth.php', {'action': 'user_form', 'form': 'ro'})).json as Map;
    final reg = (f['regions'] as List).cast<Map>().any((x) => x['value'] == sapRo) ? sapRo! : ((f['regions'] as List).first as Map)['value'] as String;
    final sas = (((f['sales_areas'] as Map)[reg] as List?) ?? []).cast<String>();
    r = await zs.post('auth.php', {'action': 'add_regional_officer', 'username': ro, 'password': pw, 'label': 'CC Regional', 'ro': reg, 'sales_areas': sas.take(2).toList()});
    check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'the Zone Officer adds a Regional Officer (app)', r.body);
    made.insert(0, ro);
    final hpclRegPages = [for (final p in hpclZonePages) if (!['team', 'roreport', 'outlets'].contains(p)) p];
    await samePages([ro, pw, 'hpcl', 'x'], hpclRegPages, 'new HPCL Regional Officer');
    var team = (await zs.get('auth.php', {'action': 'users_view', 'page': 'team'})).json as Map? ?? {};
    var mine = (team['regionals'] as List? ?? []).cast<Map>().where((x) => x['username'] == ro).firstOrNull;
    check(mine != null && mine['region'] == reg && (mine['sales_areas'] as List).length == sas.take(2).length && (mine['password'] as Map?)?['value'] == pw,
        'the Zone Officer\'s list shows it (region, sales areas, password)', '$mine');
    // 3. page access switched off in the app: gone on the web and in the app
    f = (await app.get('auth.php', {'action': 'user_form', 'form': 'zo', 'username': zo})).json as Map;
    final hidden = ['roreport'];
    r = await app.post('auth.php', {'action': 'update_user_access', ...zoBody(f, username: zo, label: 'CC Zone Officer', extra: {'org': 'hpcl', 'email': '', 'mobile': '', 'hidden_pages': hidden})});
    check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'switch a page off (app)', r.body);
    await samePages([zo, pw, 'hpcl', 'hpcl_zone'], [for (final p in hpclZonePages) if (!hidden.contains(p)) p], 'Zone Officer without RO Report');
    f = (await app.get('auth.php', {'action': 'user_form', 'form': 'zo', 'username': zo})).json as Map;
    check((f['pages'] as List).cast<Map>().any((p) => p['id'] == 'roreport' && p['on'] == false), 'the form shows RO Report unticked');
    // 4. a password reset in the app: the new one signs in on both, the old one does not; the people above read it
    r = await app.post('auth.php', {'action': 'update_user_password', 'username': ro, 'password': pw2});
    check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'reset a password (app)', r.body);
    check(!await canSignIn(base, ro, pw, 'hpcl'), 'the old password no longer signs in');
    await samePages([ro, pw2, 'hpcl', 'x'], hpclRegPages, 'Regional Officer with the new password');
    final rrow = await zoneRow(app, ro);
    check((rrow?['password'] as Map?)?['value'] == pw2 && (rrow?['password'] as Map?)?['who'] == 'Set by you', 'Users & Zones: the new password, "Set by you"', '$rrow');
    team = (await zs.get('auth.php', {'action': 'users_view', 'page': 'team'})).json as Map? ?? {};
    mine = (team['regionals'] as List? ?? []).cast<Map>().where((x) => x['username'] == ro).firstOrNull;
    check((mine?['password'] as Map?)?['value'] == pw2, 'the Zone Officer reads the new password too', '$mine');
    // 5. who may manage whom is the server's: refusals change nothing
    r = await zs.post('auth.php', {'action': 'update_user_password', 'username': 'fx_rohan_ro', 'password': fxPass});
    check(r.status != 200 || (r.json as Map?)?['ok'] != true, 'a Zone Officer cannot reset another Zone Officer\'s officer', '${r.status} ${r.body}');
    r = await zs.post('auth.php', {'action': 'delete_user', 'username': 'hpcl_c2'});
    check(r.status != 200 || (r.json as Map?)?['ok'] != true, 'a Zone Officer cannot remove another Zone Officer', '${r.status} ${r.body}');
    check(await canSignIn(base, 'hpcl_c2', 'Hpcl#12345', 'hpcl'), '... who still signs in');
    r = await zs.get('auth.php', {'action': 'users_view', 'page': 'zones'});
    check(r.status == 403, 'a Zone Officer has no Users & Zones', '${r.status}');
    final rs0 = await tokenLogin(base, [ro, pw2, 'hpcl', 'x']);
    if (rs0 != null) {
      r = await rs0.post('auth.php', {'action': 'add_regional_officer', 'username': '${ro}x', 'password': pw, 'label': 'x', 'ro': reg, 'sales_areas': sas.take(1).toList()});
      check(r.status != 200 || (r.json as Map?)?['ok'] != true, 'a Regional Officer cannot add officers', '${r.status} ${r.body}');
      r = await rs0.get('auth.php', {'action': 'users_view', 'page': 'team'});
      check(r.status == 403, 'a Regional Officer has no officer list', '${r.status}');
      rs0.close();
    }
    final hs = await tokenLogin(base, fixtures.firstWhere((x) => x[0] == 'fx_hsuper'));
    if (hs != null) {
      r = await hs.post('auth.php', {'action': 'update_user_password', 'username': 'rohan_c1', 'password': 'Rohan#12345'});
      check(r.status != 200 || (r.json as Map?)?['ok'] != true, 'the HPCL Super Admin cannot reset a Rohan Energy officer', '${r.status} ${r.body}');
      r = await hs.get('auth.php', {'action': 'user_form', 'form': 'sa'});
      check(r.status == 403, 'the HPCL Super Admin has no Super Admin form', '${r.status}');
      r = await hs.post('auth.php', {'action': 'add_super_admin', 'username': '${hsa}x', 'password': pw, 'label': 'x', 'org': 'hpcl'});
      check(r.status != 200 || (r.json as Map?)?['ok'] != true, 'the HPCL Super Admin cannot add Super Admins', '${r.status} ${r.body}');
      hs.close();
    }
    // 6. an HPCL Super Admin for two states, the app's way: its pages, and the states it approves
    f = (await app.get('auth.php', {'action': 'user_form', 'form': 'sa'})).json as Map;
    final states = [for (final z in (f['states'] as List).cast<Map>()) for (final x in (z['regions'] as List).cast<Map>()) x['value'] as String].toSet().take(2).toList();
    r = await app.post('auth.php', {'action': 'add_super_admin', 'username': hsa, 'password': pw, 'label': 'CC HPCL Super Admin', 'org': 'hpcl', 'states': states});
    check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'add an HPCL Super Admin for two states (app)', r.body);
    made.add(hsa);
    await samePages([hsa, pw, 'hpcl', 'hpcl_super'], expectedPages['hpcl_super']!, 'new HPCL Super Admin');
    f = (await app.get('auth.php', {'action': 'user_form', 'form': 'sa', 'username': hsa})).json as Map;
    final on = {for (final z in (f['states'] as List).cast<Map>()) for (final x in (z['regions'] as List).cast<Map>()) if (x['on'] == true) x['value']};
    check(on.length == states.length && on.containsAll(states), 'its form ticks exactly those states', '$on');
    final sl = (((await app.get('auth.php', {'action': 'users_view', 'page': 'zones'})).json as Map?)?['super_admins'] as Map?)?['list'] as List? ?? [];
    final sx = sl.cast<Map>().where((x) => x['username'] == hsa).firstOrNull;
    check(sx?['states'] == states.join(', ') && sx?['type'] == 'HPCL Super Admin', 'the Super Admins list shows it', '$sx');
    // 7. a Rohan Energy Super Admin renames itself in the app: this sign-in follows the new name, another device signs in again
    r = await app.post('auth.php', {'action': 'add_super_admin', 'username': rs, 'password': pw, 'label': 'CC Rohan Super Admin', 'org': 'rohan'});
    check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'add a Rohan Energy Super Admin (app)', r.body);
    made.add(rs);
    final me1 = await tokenLogin(base, [rs, pw, 'rohan', 'admin'], device: 'cc_phase9_a'), me2 = await tokenLogin(base, [rs, pw, 'rohan', 'admin'], device: 'cc_phase9_b');
    if (me1 != null && me2 != null) {
      r = await me1.post('auth.php', {'action': 'update_super_admin', 'username': rs, 'label': 'CC Rohan Super Admin', 'all_states': true, 'email': '', 'mobile': '', 'new_username': '${rs}b'});
      check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'the Super Admin renames itself (app)', r.body);
      if (r.status == 200) made[made.indexOf(rs)] = '${rs}b';
      r = await me1.get('auth.php', {'action': 'check'});
      check(r.status == 200 && ((r.json as Map?)?['user'] as Map?)?['username'] == '${rs}b', 'this app sign-in carries on under the new name', '${r.status} ${r.body.length > 160 ? r.body.substring(0, 160) : r.body}');
      r = await me1.get('auth.php', {'action': 'users_view', 'page': 'zones'});
      check(r.status == 200, '... and can still use Users & Zones', '${r.status}');
      r = await me2.get('orders.php', {'action': 'meta'});
      check(r.status == 401, 'another device of the old name has to sign in again', '${r.status}');
      await samePages(['${rs}b', pw, 'rohan', 'admin'], expectedPages['admin']!, 'renamed Rohan Energy Super Admin');
      me1.close();
      me2.close();
    }
    // 8. an outlet profile made by the Zone Officer in the app signs in on the SAP No. tab (web) and in the app with the same pages
    if (sap != null) {
      final h = (await zs.post('auth.php', {'action': 'outlet_hint', 'sap_code': sap})).json as Map? ?? {};
      check(h['ok_hint'] == true && '${h['text']}'.contains('CC Zone Officer'), 'the SAP number hint: the outlet goes under the new Zone Officer', '$h');
      r = await zs.post('auth.php', {'action': 'outlet_add', 'sap_code': sap, 'label': 'CC Outlet', 'password': pw});
      check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'the Zone Officer adds an outlet profile (app)', r.body);
      outlets.add(sap);
      await samePages([sap, pw, 'sap', 'outlet'], expectedPages['outlet']!, 'new outlet login');
      var v = (await zs.post('auth.php', {'action': 'outlet_view', 'q': sap, 'page': 1})).json as Map? ?? {};
      var row = (v['rows'] as List? ?? []).cast<Map>().firstOrNull;
      check(row?['label'] == 'CC Outlet' && (row?['password'] as Map?)?['value'] == pw && '${row?['under_all']}'.contains('CC Zone Officer'), 'Outlet Profiles shows it under the Zone Officer', '$row');
      r = await zs.post('auth.php', {'action': 'outlet_update', 'sap_code': sap, 'label': 'CC Outlet 2', 'password': ''});
      check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'rename the outlet profile (app)', r.body);
      v = (await web.post('auth.php', {'action': 'outlet_list', 'q': sap, 'page': 1, 'per': 50})).json as Map? ?? {};
      row = (v['rows'] as List? ?? []).cast<Map>().firstOrNull;
      check(row?['label'] == 'CC Outlet 2', 'the web\'s list shows the new name', '$row');
    }
    // 9. officers imported for real from a sheet (the app's upload), and their logins workbook
    final csv = 'Employee Name,Email ID,Mobile,BU Code Description\nCC IMPORT ONE,cc.imp1.$stamp@example.com,9000000001,$reg\nCC Import Two,cc.imp2.$stamp@example.com,9000000002,$reg\n';
    final rd = await app.upload('auth.php', {'action': 'officer_read'}, 'officers.csv', utf8.encode(csv));
    final sheets = ((rd.json as Map?)?['sheets'] as List?) ?? [];
    check(sheets.length == 1 && ((sheets.first as Map)['rows'] as List).length == 2, 'officer_read: one sheet, two people', rd.body.length > 200 ? rd.body.substring(0, 200) : rd.body);
    if (sheets.isNotEmpty) {
      var j = (await app.post('auth.php', {'action': 'officer_import', 'dry_run': true, 'org': 'hpcl', 'areas_by': 'sales_area', 'sheets': sheets})).json as Map? ?? {};
      check(((j['result'] as Map?)?['counts'] as Map?)?['created'] == 2, 'the dry run will create both', '${j['note']}');
      j = (await app.post('auth.php', {'action': 'officer_import', 'dry_run': false, 'org': 'hpcl', 'areas_by': 'sales_area', 'sheets': sheets})).json as Map? ?? {};
      final res = (j['result'] as Map?)?['results'] as List? ?? [];
      final names = [for (final x in res.cast<Map>()) if (x['status'] == 'created') '${x['username']}'];
      check(names.length == 2, 'both accounts created', '${j['note']}');
      made.insertAll(0, names);
      final (st, by, _, cd) = await app.postBytes('auth.php', {'action': 'officer_logins_xlsx', 'result': j['result'], 'sent': j['sent']});
      check(st == 200 && isXlsx(by) && cd.contains('Officer logins.xlsx'), 'the logins workbook downloads', '$st $cd');
      if (names.isNotEmpty) await samePages([names.first, 'Rohan@123', 'hpcl', 'x'], hpclRegPages, 'imported Regional Officer');
    }
    zs.close();
  } finally {
    for (final sap in outlets) {
      final r = await app.post('auth.php', {'action': 'outlet_delete', 'sap_codes': [sap]});
      check(r.status == 200 && (r.json as Map?)?['deleted'] == 1, 'clean up: outlet profile $sap removed', r.body);
    }
    for (final u in made) {
      final r = await app.post('auth.php', {'action': 'delete_user', 'username': u});
      check(r.status == 200 && (r.json as Map?)?['ok'] == true, 'clean up: $u removed', r.body);
    }
    app.close();
    web.close();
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
  final superadmin = seeds.first;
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
  if (seeds.first[0] != fxRsuper[0]) {
    await ok(await su.post('auth.php', {'action': 'add_super_admin', 'username': fxRsuper[0], 'password': fxPass, 'label': 'FX Rohan Super Admin', 'org': 'rohan'}), 'Rohan Energy Super Admin');
  }
  await ok(await su.post('auth.php', {'action': 'add_regional_officer', 'parent': 'rohan_c1', 'username': 'fx_rohan_ro', 'password': fxPass, 'label': 'FX Rohan Regional',
      'ro': 'BHOPAL RET RO', 'sales_areas': ['BHOPAL RETAIL SA']}), 'Rohan Regional Officer');
  await ok(await su.post('auth.php', {'action': 'outlet_add', 'sap_code': '41000048', 'password': fxPass, 'label': 'FX Outlet'}), 'outlet login');
  await ok(await su.post('auth.php', {'action': 'outlet_add', 'sap_code': '41000049', 'label': 'FX Rule Outlet'}), 'outlet login (rule password)');
  await ok(await su.post('auth.php', {'action': 'add_user', 'username': 'fx_entry', 'password': fxPass, 'label': 'FX Data Entry', 'role': 'entry', 'filter': null, 'hidden_cols': []}),
      'Data Entry operator');
  su.close();
}

// ── main ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────
Future<void> main(List<String> args) async {
  var base = 'http://127.0.0.1:8100/';
  var write = false, makeFx = false, e2e = false;
  Set<String>? e2eOnly;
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
      case '--e2e-only':
        e2e = true;
        e2eOnly = args[++i].split(',').toSet();
      case '--admin':
        final a = args[++i], k = a.indexOf(':');
        seeds[0] = [a.substring(0, k), a.substring(k + 1), 'rohan', 'admin'];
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
    bool run(String name) => e2e && (e2eOnly == null || e2eOnly.contains(name));
    if (run('lifecycle')) await lifecycleE2E(uri);
    if (run('docperms')) await docPermsE2E(uri);
    if (run('sapimport')) await sapImportE2E(uri);
    if (run('phase8')) await phase8E2E(uri);
    if (run('phase9')) await phase9E2E(uri);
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
