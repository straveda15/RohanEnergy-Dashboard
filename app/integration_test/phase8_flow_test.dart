// Phase 8 exit test (simulators): the Rohan Super Admin's order administration through the app's screens, against the local dev portal.
//   flutter test integration_test/phase8_flow_test.dart --flavor dev -d <device>
// Signs in as superadmin (seed: the app asks for a new password first; the seed password is put back at the end). A pending order is placed by
// fx_rohan_ro (the web's way, cookie) and corrected in the app; the minimum, a permission, the FOC list, a Tax Invoice, a price and a bulk upload are
// changed in the app and read back from the server the web uses. Everything is put back.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/config/flavor.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/files/file_actions.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/shell/live_updates.dart' show pollIntervalProvider, rootMessengerKey;
import 'package:portal/main.dart' show noRetry;
import 'package:portal/router.dart';

/// superadmin's dev password: the kit's (the app then asks for a new one first, put back at the end), unless --dart-define=SA_PASS=… says otherwise.
const sa = ['superadmin', String.fromEnvironment('SA_PASS', defaultValue: 'Admin#12345'), 'rohan'];
const saForced = String.fromEnvironment('SA_PASS') == '';

class FakeSource implements FileSource {
  PickedFile? next;
  @override
  Future<PickedFile?> camera() async => next;
  @override
  Future<PickedFile?> gallery() async => next;
  @override
  Future<PickedFile?> document(List<String> extensions) async => next;
}

/// A web (cookie) session of another user, for setting up data the web's way.
class WebSession {
  WebSession._(this.base, this.cookie, this.csrf);
  final String base, cookie, csrf;
  static Future<WebSession> login(String base, String u, String p, String org) async {
    final c = HttpClient();
    final rq = await c.postUrl(Uri.parse('${base}auth.php'));
    rq.headers.contentType = ContentType.json;
    rq.write(jsonEncode({'action': 'login', 'username': u, 'password': p, 'org': org}));
    final rs = await rq.close();
    final j = jsonDecode(await rs.transform(utf8.decoder).join()) as Map;
    final ck = rs.cookies.where((x) => x.name == 'PHPSESSID').last;
    c.close();
    return WebSession._(base, 'PHPSESSID=${ck.value}', '${j['csrf']}');
  }

  Future<Map> post(String action, Map<String, Object?> body) async {
    final c = HttpClient();
    final rq = await c.postUrl(Uri.parse('${base}orders.php?action=$action'));
    rq.headers.contentType = ContentType.json;
    rq.headers.set(HttpHeaders.cookieHeader, cookie);
    rq.write(jsonEncode({...body, 'action': action, 'csrf': csrf}));
    final rs = await rq.close();
    final j = jsonDecode(await rs.transform(utf8.decoder).join()) as Map;
    c.close();
    return j;
  }
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final source = FakeSource();
  const temp = 'Phase8#Temp2026';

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

  testWidgets('Super Admin: correct an order (FOC), minimum, permission, FOC list, Tax Invoice, price, bulk upload', (t) async {
    await SecureTokenStore().clear();
    final store = SecureTokenStore();
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: apiBase, store: store)),
        fileSourceProvider.overrideWithValue(source),
        fileActionsProvider.overrideWithValue(FileActions(share: (b, name, mime, _) async {}, save: (b, name, mime) async => true)),
        pollIntervalProvider.overrideWithValue(null),   // no 10 s check here (its "N new orders are waiting" notice would sit over the buttons; documents_flow tests it)
      ],
    );
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
    await pumpUntil(t, find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(const Key('login-tab-rohan')));
    await t.pump();
    await t.enterText(find.byKey(const Key('login-username')), sa[0]);
    await t.enterText(find.byKey(const Key('login-password')), sa[1]);
    await t.tap(find.byKey(const Key('login-submit')));
    if (saForced) {
      await pumpUntil(t, find.byKey(const Key('forced-change-notice')));
      await t.enterText(find.byKey(const Key('pw-current')), sa[1]);
      await t.enterText(find.byKey(const Key('pw-new')), temp);
      await t.enterText(find.byKey(const Key('pw-repeat')), temp);
      await t.tap(find.byKey(const Key('pw-submit')));
    }
    await pumpUntil(t, find.byKey(const Key('tab-more')), gone: find.byKey(const Key('forced-change-notice')));
    final api = container.read(apiClientProvider);
    final router = container.read(routerProvider);
    final meta0 = await api.get('orders.php', {'action': 'meta'});

    Future<void> show(String list, Finder f) async {
      // the keyboard closed, then scroll a lazily built page until the widget is wholly in view
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 8);
      final sc = find.descendant(of: find.byKey(Key(list)), matching: find.byType(Scrollable)).first;
      if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 250, scrollable: sc);
      await t.ensureVisible(f);
      await settle(t);
    }

    Future<void> tap(Finder f) async {   // a notice ("Order … updated", "N new orders…") never sits over the button
      rootMessengerKey.currentState?.clearSnackBars();
      await t.pump();
      await t.pump(const Duration(milliseconds: 400));
      await t.tap(f);
    }

    try {
      // ── 1. correct a pending order: the FOC of its line typed by hand ──
      final ro = await WebSession.login(apiBase, 'fx_rohan_ro', 'Fixture#2026', 'rohan');
      final min = ((meta0['min_order'] as Map)['ea'] as num).toInt();
      final qty = min > 100 ? min : 100;
      final placed = await ro.post('save', {
        'id': 0,
        'sap_code': '41000048',
        'remarks': 'phase8 itest correction',
        'submit': true,
        'items': [
          {'item': 'HP DEF - 1X20L', 'ea': qty},
        ],
      });
      final oid = (placed['order'] as Map)['id'] as int;
      final ref = '${(placed['order'] as Map)['ref']}';
      try {
        router.push('/order/$oid');
        await pumpUntil(t, find.byKey(const Key('act-correct')), timeout: const Duration(seconds: 20));
        await show('order-detail', find.byKey(const Key('review-HP DEF - 1X20L'))); // the review figures of an order the Super Admin decides
        await t.fling(find.descendant(of: find.byKey(const Key('order-detail')), matching: find.byType(Scrollable)).first, const Offset(0, 3000), 4000); // back to the top
        await pumpUntil(t, find.byKey(const Key('act-correct')));
        await t.ensureVisible(find.byKey(const Key('act-correct')));
        await settle(t);
        await t.tap(find.byKey(const Key('act-correct')));
        await pumpUntil(t, find.byKey(const Key('correct-foc-HP DEF - 1X20L')), timeout: const Duration(seconds: 20));
        await t.enterText(find.byKey(const Key('correct-foc-HP DEF - 1X20L')), '9');
        await pumpUntil(t, find.text('+ 9 EA FOC (free of cost) = ${qty + 9} EA'), timeout: const Duration(seconds: 15));
        await show('correct-list', find.byKey(const Key('correct-save')));
        await tap(find.byKey(const Key('correct-save')));
        await pumpUntil(t, find.text('Order $ref updated'), timeout: const Duration(seconds: 20));
        final o = (await api.get('orders.php', {'action': 'get', 'id': oid}))['order'] as Map;
        final it = (o['items'] as List).first as Map;
        expect([it['paid'], it['foc'], it['ea'], o['status']], [qty, 9, qty + 9, 'pending'], reason: 'the server (and the web) has the correction; still pending');
        router.go('/home/approvals');
        await settle(t, 10);
      } finally {
        final o = (await api.get('orders.php', {'action': 'get', 'id': oid}))['order'] as Map;
        await api.post('orders.php', {'action': 'reject', 'id': oid, 'comment': 'phase8 integration test', 'seen_updated_at': o['updated_at'] ?? ''});
      }

      // ── 2. the minimum order (Inventory), with the server's hint ──
      final newMin = min + 7;
      try {
        router.go('/home/inventory');
        await pumpUntil(t, find.byKey(const Key('min-ea')), timeout: const Duration(seconds: 20));
        await t.enterText(find.byKey(const Key('min-ea')), '$newMin');
        await pumpUntil(t, find.text('${newMin * 20} litres'.replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+\d\b)'), (m) => '${m[1]},')), timeout: const Duration(seconds: 10));
        FocusManager.instance.primaryFocus?.unfocus();
        await settle(t, 8);
        await tap(find.byKey(const Key('min-save-ea')));
        await pumpUntil(t, find.text('Minimum order set to $newMin EA'));
        expect(((await api.get('orders.php', {'action': 'meta'}))['min_order'] as Map)['ea'], newMin);
      } finally {
        await api.post('orders.php', {'action': 'set_min_order', 'min_ea': min});
      }

      // ── 3. a permission switch ──
      final perms0 = Map<String, Object?>.from(meta0['perms'] as Map)..removeWhere((k, v) => v is! bool);
      try {
        router.go('/home/perms');
        await pumpUntil(t, find.byKey(const Key('perm-hpcl_edit_rates')), timeout: const Duration(seconds: 20));
        await t.tap(find.byKey(const Key('perm-hpcl_edit_rates')));
        await settle(t);
        await show('perms-list', find.byKey(const Key('perms-save')));
        await tap(find.byKey(const Key('perms-save')));
        await pumpUntil(t, find.text('Permissions saved'));
        expect(((await api.get('orders.php', {'action': 'meta'}))['perms'] as Map)['hpcl_edit_rates'], !(perms0['hpcl_edit_rates'] as bool));
      } finally {
        await api.post('orders.php', {'action': 'set_perms', 'perms': perms0});
      }

      // ── 4. the FOC list: a row added in the app ──
      final cards0 = (await api.get('orders.php', {'action': 'foc_page'}))['cards'] as List;
      final card0 = cards0.first as Map;
      try {
        router.go('/home/foc');
        await pumpUntil(t, find.byKey(const Key('foc-edit')), timeout: const Duration(seconds: 20));
        await t.tap(find.byKey(const Key('foc-edit')));
        await settle(t);
        await show('foc-list', find.byKey(const Key('foc-row-add')));
        await t.tap(find.byKey(const Key('foc-row-add')));
        await settle(t, 10);
        final n = (card0['rows'] as List).length;
        final p = find.byKey(Key('foc-p-$n-0')), f = find.byKey(Key('foc-f-$n-0'));
        await show('foc-list', p);
        await t.enterText(p, '9999');
        await t.enterText(f, '999');
        await pumpUntil(t, find.byKey(Key('foc-pct-$n')), timeout: const Duration(seconds: 10));
        expect(find.text('FOC %: 9.99%'), findsOneWidget, reason: 'the row\'s figures, from the server');
        await show('foc-list', find.byKey(const Key('foc-save')));
        await tap(find.byKey(const Key('foc-save')));
        await pumpUntil(t, find.text('FOC list saved'));
        final now = ((await api.get('orders.php', {'action': 'foc_page'}))['cards'] as List).first as Map;
        expect((now['rows'] as List).cast<Map>().any((r) => r['p'] == '9999' && r['f'] == '999'), isTrue);
      } finally {
        final v = (await api.post('orders.php', {'action': 'foc_view', 'pid': card0['pid'], ...(card0['draft'] as Map), 'rows': card0['save_rows']}))['foc'] as Map;
        await api.post('orders.php', {'action': 'save_foc_list', ...(v['save'] as Map)});
      }

      // ── 5. a Tax Invoice corrected, then put back as generated ──
      final list = (await api.get('orders.php', {'action': 'list', 'status': 'approved', 'limit': 200}))['orders'] as List;
      final inv = list.cast<Map>().where((o) => (o['can'] as Map)['edit_invoice'] == true && o['invoice_edits'] == null).firstOrNull;
      if (inv != null) {
        try {
          router.push('/order/${inv['id']}');
          await pumpUntil(t, find.byKey(const Key('order-detail')), timeout: const Duration(seconds: 20));
          await show('order-detail', find.byKey(const Key('doc-edit-invoice')));
          await t.tap(find.byKey(const Key('doc-edit-invoice')));
          await pumpUntil(t, find.byKey(const Key('ie-irn')), timeout: const Duration(seconds: 20));
          await t.enterText(find.byKey(const Key('ie-irn')), 'ITEST-IRN-8');
          await show('invoice-edit-list', find.byKey(const Key('ie-save')));
          await tap(find.byKey(const Key('ie-save')));
          await pumpUntil(t, find.text('Tax Invoice saved'), timeout: const Duration(seconds: 20));
          var o = (await api.get('orders.php', {'action': 'get', 'id': inv['id']}))['order'] as Map;
          expect(o['invoice_edits'], {'irn': 'ITEST-IRN-8'}, reason: 'only the field changed is a correction');
          await t.fling(find.descendant(of: find.byKey(const Key('order-detail')), matching: find.byType(Scrollable)).first, const Offset(0, 3000), 4000);   // back to the top
          await pumpUntil(t, find.byKey(const Key('invoice-edited')), timeout: const Duration(seconds: 20));
          await show('order-detail', find.byKey(const Key('doc-edit-invoice')));
          await t.tap(find.byKey(const Key('doc-edit-invoice')));
          await pumpUntil(t, find.byKey(const Key('ie-irn')), timeout: const Duration(seconds: 20));
          await show('invoice-edit-list', find.byKey(const Key('ie-reset')));
          await tap(find.byKey(const Key('ie-reset')));
          await pumpUntil(t, find.byKey(const Key('confirm-ok')));
          await t.tap(find.byKey(const Key('confirm-ok')));
          await pumpUntil(t, find.text('Tax Invoice saved'), timeout: const Duration(seconds: 20));
          o = (await api.get('orders.php', {'action': 'get', 'id': inv['id']}))['order'] as Map;
          expect(o['invoice_edits'], isNull);
          router.go('/home/approvals');
          await settle(t, 10);
        } finally {
          await api.post('orders.php', {'action': 'edit_invoice', 'id': inv['id'], 'edits': <String, Object?>{}});
        }
      }

      // ── 6. a price (DLP) set in the app: the server keeps the rate before GST ──
      final prices0 = (meta0['prices'] as List).cast<Map>();
      try {
        router.go('/home/neworder');
        await pumpUntil(t, find.byKey(const Key('open-prices')), timeout: const Duration(seconds: 20));
        await t.tap(find.byKey(const Key('open-prices')));
        final box = find.byKey(Key('price-dlp-${prices0.first['item']}'));
        await pumpUntil(t, box, timeout: const Duration(seconds: 20));
        await t.enterText(box, '1770');
        await t.enterText(find.byKey(Key('price-gst-${prices0.first['item']}')), '18');
        await show('prices-list', find.byKey(const Key('prices-save')));
        await tap(find.byKey(const Key('prices-save')));
        await pumpUntil(t, find.text('Prices saved'), timeout: const Duration(seconds: 20));
        final p = ((await api.get('orders.php', {'action': 'meta'}))['prices'] as List).first as Map;
        expect([p['rate'], p['gst']], [1500, 18], reason: 'DLP 1,770 incl. 18% GST = rate 1,500');
      } finally {
        await api.post('orders.php', {
          'action': 'set_prices',
          'prices': [
            for (final p in prices0) {'item': p['item'], 'rate': p['rate'] == null ? '' : (p['rate'] as num).toStringAsFixed(2), 'gst': p['gst_set'] == true ? '${p['gst']}' : ''},
          ],
        });
      }

      // ── 7. a bulk upload: the file, the preview, one draft created; then deleted ──
      final d = DateTime.now();
      final day = '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
      source.next = PickedFile('bulk.csv', Uint8List.fromList(utf8.encode('PO Date,ORDER Qty,Brand,SAP_CODE\n$day,$qty,HP DEF,41000048\n')));
      int? made;
      try {
        await settle(t, 10);
        router.go('/home/neworder');
        await pumpUntil(t, find.byKey(const Key('open-bulk')), timeout: const Duration(seconds: 20));
        await t.tap(find.byKey(const Key('open-bulk')));
        await pumpUntil(t, find.byKey(const Key('bulk-choose')));
        await t.tap(find.byKey(const Key('bulk-choose')));
        await pumpUntil(t, find.byKey(const Key('bulk-summary')), timeout: const Duration(seconds: 30));
        expect(find.textContaining('HP DEF - 1X20L × '), findsOneWidget, reason: 'the server\'s preview of the order');
        await show('bulk-list', find.byKey(const Key('bulk-drafts')));
        await tap(find.byKey(const Key('bulk-drafts')));
        await pumpUntil(t, find.text('1 order created'), timeout: const Duration(seconds: 30));
        final drafts = (await api.get('orders.php', {'action': 'list', 'status': 'draft', 'limit': 50}))['orders'] as List;
        made = drafts.cast<Map>().where((o) => o['created_by'] == 'superadmin' && o['remarks'] == 'Bulk upload.').map((o) => o['id'] as int).firstOrNull;
        expect(made, isNotNull, reason: 'the draft is on the server');
      } finally {
        if (made != null) await api.post('orders.php', {'action': 'delete', 'id': made});
      }
    } finally {
      if (saForced) await api.post('auth.php', {'action': 'change_password', 'current_password': temp, 'new_password': sa[1]}); // the seed password back
    }
  });
}
