// Phase 9 exit test (simulators): accounts made and changed through the app's screens sign in on the web and in the app with the same pages.
//   flutter test integration_test/phase9_flow_test.dart --flavor dev -d <device>
// fx_rsuper (Rohan Energy Super Admin fixture) adds an HPCL Zone Officer on Users & Zones and resets its password; that Zone Officer then signs
// in to the app, adds a Regional Officer on Regional Officers and an outlet profile on Outlet Profiles. Each new account signs in on the web
// (cookie) and the app's way (token) and gets the same pages there. Everything made here is removed at the end.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/config/flavor.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/auth/application/session_controller.dart';
import 'package:portal/features/shell/live_updates.dart' show pollIntervalProvider, rootMessengerKey;
import 'package:portal/main.dart' show noRetry;
import 'package:portal/router.dart';

const rsuper = ['fx_rsuper', 'Fixture#2026', 'rohan'];

/// A cookie session (the web's way), or the app's token made from it (token_issue), for checks and the clean-up.
class Web {
  Web._(this.cookie, this.csrf, this.bearer);
  final String cookie, csrf;
  String bearer;

  static Future<(int, Map)> _send(String method, String url, {Map<String, Object?>? body, String cookie = '', String bearer = '', List<Cookie>? got}) async {
    final c = HttpClient();
    final rq = method == 'GET' ? await c.getUrl(Uri.parse(url)) : await c.postUrl(Uri.parse(url));
    rq.headers.contentType = ContentType.json;
    if (cookie.isNotEmpty) rq.headers.set(HttpHeaders.cookieHeader, cookie);
    if (bearer.isNotEmpty) rq.headers.set(HttpHeaders.authorizationHeader, 'Bearer $bearer');
    if (body != null) rq.write(jsonEncode(body));
    final rs = await rq.close();
    got?.addAll(rs.cookies);
    final text = await rs.transform(utf8.decoder).join();
    c.close();
    Map j;
    try {
      j = jsonDecode(text) as Map;
    } catch (_) {
      j = {'raw': text};
    }
    return (rs.statusCode, j);
  }

  /// Signs in the web's way; null when the sign-in is refused.
  static Future<Web?> login(String u, String p, String org) async {
    final ck = <Cookie>[];
    final (st, j) = await _send('POST', '${apiBase}auth.php', body: {'action': 'login', 'username': u, 'password': p, 'org': org}, got: ck);
    if (st != 200 || j['ok'] != true) return null;
    return Web._('PHPSESSID=${ck.where((x) => x.name == 'PHPSESSID').last.value}', '${j['csrf']}', '');
  }

  Future<(int, Map)> get(String script, String action) => _send('GET', '$apiBase$script?action=$action', cookie: bearer.isEmpty ? cookie : '', bearer: bearer);
  Future<(int, Map)> post(String script, Map<String, Object?> body) =>
      _send('POST', '$apiBase$script?action=${body['action']}', body: {...body, 'csrf': csrf}, cookie: bearer.isEmpty ? cookie : '', bearer: bearer);

  /// The pages auth.php check gives this session.
  Future<List<String>> pages() async => [for (final p in ((await get('auth.php', 'check')).$2['pages'] as List? ?? [])) '${(p as Map)['id']}'];
}

/// The pages of [u] on the web (cookie) and in the app (token), each from its own sign-in.
Future<(List<String>, List<String>)> pagesBoth(String u, String p, String org) async {
  final w = await Web.login(u, p, org);
  final web = w == null ? ['<sign-in refused>'] : await w.pages();
  final a = await Web.login(u, p, org);
  if (a == null) return (web, ['<sign-in refused>']);
  final (st, j) = await a.post('app.php', {'action': 'token_issue', 'device': 'phase9_flow', 'platform': Platform.isIOS ? 'ios' : 'android'});
  if (st != 200) return (web, ['<token_issue $st>']);
  a.bearer = '${j['access_token']}';
  final app = await a.pages();
  await a.post('app.php', {'action': 'token_revoke'});
  return (web, app);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpUntil(WidgetTester t, Finder f, {Finder? gone, Duration timeout = const Duration(seconds: 30)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty && (gone == null || gone.evaluate().isEmpty)) return settle(t);
    }
    final texts = [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data].whereType<String>().take(40).toList();
    fail('Timed out waiting for ${f.describeMatch(Plurality.one)}. On screen: $texts');
  }

  testWidgets('Users & Zones, Regional Officers, Outlet Profiles: accounts made in the app sign in on the web and the app with the same pages', (t) async {
    await SecureTokenStore().clear();
    final store = SecureTokenStore();
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: apiBase, store: store)),
        pollIntervalProvider.overrideWithValue(null),
      ],
    );
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
    final router = container.read(routerProvider);
    final stamp = DateTime.now().millisecondsSinceEpoch % 1000000;
    final zo = 'it_zo$stamp', ro = 'it_ro$stamp';
    const pw = 'Phase9#Flow1', pw2 = 'Phase9#Flow2', roPw = 'Phase9#Flow3';
    String? sap;
    final admin = await Web.login(rsuper[0], rsuper[1], rsuper[2]);
    expect(admin, isNotNull, reason: 'fx_rsuper signs in on the web (contract_check --fixtures makes it)');

    Future<void> signIn(String org, String u, String p) async {
      await pumpUntil(t, find.byKey(const Key('login-submit')));
      await t.tap(find.byKey(Key('login-tab-$org')));
      await t.pump();
      await t.enterText(find.byKey(const Key('login-username')), u);
      await t.enterText(find.byKey(const Key('login-password')), p);
      await t.tap(find.byKey(const Key('login-submit')));
      await pumpUntil(t, find.byKey(const Key('tab-more')));
    }

    Future<void> show(String list, Finder f) async {
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 8);
      if (find.byKey(Key(list)).evaluate().isEmpty) await pumpUntil(t, find.byKey(Key(list)));
      final sc = find.descendant(of: find.byKey(Key(list)), matching: find.byType(Scrollable)).first;
      // drag near the bottom of the page: the zone cards near the top have lists of their own that take a drag
      for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
        final r = t.getRect(sc);
        await t.dragFrom(Offset(r.center.dx, r.bottom - 40), const Offset(0, -250));
        await settle(t, 3);
      }
      await t.ensureVisible(f);
      await settle(t);
    }

    Future<void> tap(Finder f) async {
      rootMessengerKey.currentState?.clearSnackBars();
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(f);
      await settle(t);
    }

    Future<void> enter(String label, String text) async {
      final f = find.widgetWithText(TextField, label).first;
      await t.ensureVisible(f);
      await t.enterText(f, text);
    }

    Future<void> choose(String current, String pick) async {
      final f = find.text(current).last;
      await t.ensureVisible(f);
      await t.tap(f);
      await settle(t);
      await t.tap(find.text(pick).last);
      await settle(t);
    }

    try {
      // an outlet without a profile, and the zone it is in (the Zone Officer made below covers it)
      String? sapRo;
      for (var pg = 1; pg <= 5 && sap == null; pg++) {
        for (final x in ((await admin!.get('orders.php', 'sap_list&page=$pg')).$2['rows'] as List? ?? []).cast<Map>()) {
          final (_, h) = await admin.post('auth.php', {'action': 'outlet_hint', 'sap_code': x['sap_code']});
          if (h['ok_hint'] == true) {
            sap = '${x['sap_code']}';
            sapRo = '${x['ro']}';
            break;
          }
        }
      }
      expect(sap, isNotNull, reason: 'an outlet without a profile');
      final form = (await admin!.get('auth.php', 'user_form&form=zo')).$2;
      final zone = (form['zones'] as List).cast<Map>().firstWhere((z) => (z['regions'] as List).any((x) => (x as Map)['value'] == sapRo));
      final zoneName = '${zone['name']}';

      // ── 1. the Super Admin adds an HPCL Zone Officer on Users & Zones ──
      await signIn('rohan', rsuper[0], rsuper[1]);
      router.go('/home/zones');
      await pumpUntil(t, find.byKey(const Key('add-zo')));
      await tap(find.byKey(const Key('add-zo')));
      await pumpUntil(t, find.byKey(const Key('form-list')));
      await enter('Full name', 'IT Zone Officer $stamp');
      await enter('Username', zo);
      await enter('Password', pw);
      await choose('Rohan Energy', 'HPCL');
      final zbox = find.byKey(Key('zp-zone-$zoneName'));
      await show('form-list', zbox);
      await tap(zbox);
      await show('form-list', find.byKey(const Key('form-save')));
      await tap(find.byKey(const Key('form-save')));
      await pumpUntil(t, find.byKey(const Key('zones-list')), gone: find.byKey(const Key('form-list')));
      final users = (await admin.get('auth.php', 'list_users')).$2['users'] as Map;
      expect((users[zo] as Map?)?['org'], 'hpcl');
      expect(((users[zo] as Map)['sheet_zones'] as List).join(), zoneName);
      var (web, app) = await pagesBoth(zo, pw, 'hpcl');
      expect(app, web, reason: 'the new Zone Officer: the same pages on the web and in the app');
      expect(web, containsAll(['team', 'outlets']));

      // the list shows it (search), with the readable password; Reset password in the app
      await show('zones-list', find.byKey(const Key('users-q')));
      await t.enterText(find.byKey(const Key('users-q')), zo);
      await pumpUntil(t, find.byKey(Key('acts-$zo')));
      await show('zones-list', find.byKey(Key('acts-$zo')));
      await tap(find.byKey(Key('pw-eye-$zo')));
      expect(find.text(pw), findsOneWidget);
      await tap(find.byKey(Key('acts-$zo')));
      await tap(find.text('Reset password').last);
      await t.enterText(find.byKey(const Key('reset-pw')), pw2);
      await tap(find.byKey(const Key('reset-pw-save')));
      await pumpUntil(t, find.text('Password reset'));
      expect(await Web.login(zo, pw, 'hpcl'), isNull, reason: 'the old password no longer signs in');
      (web, app) = await pagesBoth(zo, pw2, 'hpcl');
      expect(app, web);

      // ── 2. the Zone Officer signs in to the app and adds a Regional Officer ──
      await container.read(sessionProvider.notifier).signOut();
      await signIn('hpcl', zo, pw2);
      final mine = [for (final p in (container.read(sessionProvider).value as AuthSignedIn).session.pages) p.id];
      expect(mine, web, reason: 'the app shows the Zone Officer the pages the web gives');
      router.go('/home/team');
      await pumpUntil(t, find.byKey(const Key('add-ro')));
      await tap(find.byKey(const Key('add-ro')));
      await pumpUntil(t, find.byKey(const Key('form-list')));
      await enter('Full name', 'IT Regional Officer $stamp');
      await enter('Username', ro);
      await enter('Password', roPw);
      await show('form-list', find.text('Select region…'));
      await tap(find.text('Select region…'));
      await tap(find.byType(DropdownMenuItem<String>).last);
      await show('form-list', find.byKey(const Key('sa-all')));
      await tap(find.byKey(const Key('sa-all')));
      await show('form-list', find.byKey(const Key('form-save')));
      await tap(find.byKey(const Key('form-save')));
      await pumpUntil(t, find.byKey(const Key('team-list')), gone: find.byKey(const Key('form-list')));
      await show('team-list', find.byKey(Key('user-$ro')));
      final ru = ((await admin.get('auth.php', 'list_users')).$2['users'] as Map)[ro] as Map?;
      expect(ru?['created_by'], zo);
      expect((ru?['sales_areas'] as List?)?.isNotEmpty, true);
      (web, app) = await pagesBoth(ro, roPw, 'hpcl');
      expect(app, web, reason: 'the new Regional Officer: the same pages on the web and in the app');
      expect(web.contains('team'), false);

      // ── 3. the Zone Officer adds an outlet profile; it signs in on the SAP No. tab ──
      router.go('/home/outlets');
      await pumpUntil(t, find.byKey(const Key('ou-sap')));
      await t.enterText(find.byKey(const Key('ou-sap')), sap!);
      await pumpUntil(t, find.textContaining(RegExp('goes under .*IT Zone Officer $stamp')));
      final outPw = t.widget<TextField>(find.descendant(of: find.byKey(const Key('ou-pass')), matching: find.byType(TextField))).controller!.text;
      expect(outPw.length >= 8, true, reason: 'the suggested password is filled in');
      await show('outlets-list', find.byKey(const Key('ou-add')));
      await tap(find.byKey(const Key('ou-add')));
      await pumpUntil(t, find.byKey(Key('ou-$sap')));
      (web, app) = await pagesBoth(sap, outPw, 'sap');
      expect(app, web, reason: 'the new outlet login: the same pages on the web and in the app');
      expect(web, isNot(contains('<sign-in refused>')));

      // and deletes it again (asked first)
      await show('outlets-list', find.byKey(Key('ou-acts-$sap')));
      await tap(find.byKey(Key('ou-acts-$sap')));
      await tap(find.text('Delete').last);
      await tap(find.text('Delete').last);
      await pumpUntil(t, find.text('1 outlet profile deleted'));
      expect(await Web.login(sap, outPw, 'sap'), isNull, reason: 'a deleted outlet profile no longer signs in');
      sap = null;

      // ── 4. who may manage whom is the server's: the Zone Officer cannot remove a Super Admin's account ──
      final zs = await Web.login(zo, pw2, 'hpcl');
      final (st, j) = await zs!.post('auth.php', {'action': 'delete_user', 'username': rsuper[0]});
      expect(st == 403 || j['ok'] != true, true, reason: 'refused: $st $j');
    } finally {
      final a = await Web.login(rsuper[0], rsuper[1], rsuper[2]);
      if (a != null) {
        if (sap != null) await a.post('auth.php', {'action': 'outlet_delete', 'sap_codes': [sap]});
        await a.post('auth.php', {'action': 'delete_user', 'username': ro});
        await a.post('auth.php', {'action': 'delete_user', 'username': zo});
        final left = ((await a.get('auth.php', 'list_users')).$2['users'] as Map? ?? {}).keys.where((k) => '$k'.endsWith('$stamp'));
        expect(left, isEmpty, reason: 'nothing made here is left');
      }
      await container.read(sessionProvider.notifier).signOut();
      await settle(t);
    }
  });
}
