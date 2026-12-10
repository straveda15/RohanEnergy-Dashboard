// Phase 3 exit test: New Order against the local dev portal (main/dev/mac/start.sh, fixtures made by the contract check).
//   flutter test integration_test/order_flow_test.dart --flavor dev -d <device>
// Signs in as the dev fixture Rohan Regional Officer (fx_rohan_ro, SAP 41000048 is in its sales area).
// Note: the submit tests leave pending orders in the dev database (pending orders cannot be deleted); main/dev/mac/reset.sh clears them.
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/config/flavor.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/orders/application/new_order_controller.dart';
import 'package:portal/main.dart' show noRetry;

const user = ['fx_rohan_ro', 'Fixture#2026', 'rohan'];
const sap = '41000048';
const hp20 = 'HP DEF - 1X20L', hp5 = 'HP DEF - 1X5L';

/// Lets the request reach the server, then reports a dropped connection instead of the answer (once, for the first save).
class DropFirstSave implements HttpClientAdapter {
  final _real = IOHttpClientAdapter();
  bool dropped = false;

  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? body, Future<void>? cancel) async {
    final r = await _real.fetch(o, body, cancel);
    if (!dropped && o.queryParameters['action'] == 'save') {
      dropped = true;
      await r.stream.drain<void>();
      throw DioException.connectionError(requestOptions: o, reason: 'test: connection dropped after the server got the request');
    }
    return r;
  }

  @override
  void close({bool force = false}) => _real.close(force: force);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  final marker = 'itest-${DateTime.now().millisecondsSinceEpoch}';

  Future<void> pumpUntil(WidgetTester t, Finder f, {Finder? gone, Duration timeout = const Duration(seconds: 20)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty && (gone == null || gone.evaluate().isEmpty)) {
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        return;
      }
    }
    final shown = [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data].whereType<String>().take(30).toList();
    fail('Timed out waiting for ${f.describeMatch(Plurality.one)}. On screen: $shown');
  }

  Future<void> launch(WidgetTester t, {HttpClientAdapter? adapter}) async {
    final store = SecureTokenStore();
    container = ProviderContainer(retry: noRetry, overrides: [
      tokenStoreProvider.overrideWithValue(store),
      if (adapter != null) apiClientProvider.overrideWithValue(ApiClient(baseUrl: apiBase, store: store, adapter: adapter)),
    ]);
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    container.dispose();
  }

  Future<void> signIn(WidgetTester t) async {
    await pumpUntil(t, find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(Key('login-tab-${user[2]}')));
    await t.pump();
    await t.enterText(find.byKey(const Key('login-username')), user[0]);
    await t.enterText(find.byKey(const Key('login-password')), user[1]);
    await t.tap(find.byKey(const Key('login-submit')));
    // since Phase 10 the first tab is the Dashboard (the server's page order): open New Order
    await pumpUntil(t, find.byKey(const Key('tab-neworder')), gone: find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(const Key('tab-neworder')));
    await pumpUntil(t, find.byKey(const Key('order-sap')));
  }

  final list = find.descendant(of: find.byKey(const Key('new-order-list')), matching: find.byType(Scrollable)).first;
  /// Brings [f] on screen and waits for the list to stop: a list that is still moving ignores taps on its contents.
  Future<void> show(WidgetTester t, Finder f) async {
    if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 300, scrollable: list);
    await t.ensureVisible(f);
    for (var i = 0; i < 8; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  /// Waits until the server's quote for the current form is on screen (the totals stop showing the spinner).
  Future<void> quoted(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 600));
    final end = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(end)) {
      final s = container.read(newOrderProvider);
      if (!s.quoting && s.quote != null && s.quote!.lines.length == s.lines.length) break;
      await t.pump(const Duration(milliseconds: 100));
    }
    await t.pump(const Duration(milliseconds: 300));
  }

  Future<void> addItem(WidgetTester t, String item, String qty) async {
    await show(t, find.byKey(const Key('add-item')));
    await t.tap(find.byKey(const Key('add-item')));
    await pumpUntil(t, find.byKey(Key('pick-$item')));
    await t.tap(find.byKey(Key('pick-$item')));
    await pumpUntil(t, find.byKey(Key('qty-$item')));
    await show(t, find.byKey(Key('qty-$item')));
    await t.enterText(find.byKey(Key('qty-$item')), qty);
  }

  Future<void> fillForm(WidgetTester t, {String remarks = ''}) async {
    await t.enterText(find.byKey(const Key('order-sap')), sap);
    await pumpUntil(t, find.byKey(const Key('outlet-name')));
    await addItem(t, hp20, '100');
    await addItem(t, hp5, '15');
    await quoted(t);
    if (remarks.isNotEmpty) {
      await show(t, find.byKey(const Key('order-remarks')));
      await t.enterText(find.byKey(const Key('order-remarks')), remarks);
    }
  }

  ApiClient api() => container.read(apiClientProvider);
  Future<List<Map>> ordersWith(String remarks, String status) async =>
      [for (final o in ((await api().get('orders.php', {'action': 'list', 'status': status}))['orders'] as List)) if ((o as Map)['remarks'] == remarks) o];

  setUp(() async => SecureTokenStore().clear());

  testWidgets('the form shows the server\'s FOC, cans and totals; the saved draft equals the same order made the web\'s way', (t) async {
    await launch(t);
    await signIn(t);
    // drafts left by an earlier, interrupted run of this test
    for (final o in ((await api().get('orders.php', {'action': 'list', 'status': 'draft'}))['orders'] as List)) {
      if ('${(o as Map)['remarks']}'.startsWith('itest-') && o['created_by'] == user[0]) await api().post('orders.php', {'action': 'delete', 'id': o['id']});
    }
    await fillForm(t, remarks: '$marker draft');
    // the real FOC chart (100 EA of HP DEF 20 L -> 6 free) and the 5 L in cartons (15 cartons -> 60 cans), as worked out by the server
    await show(t, find.byKey(const Key('foc-$hp20')));
    expect(find.text('+ 6 EA FOC (free of cost) = 106 EA'), findsOneWidget);
    expect(find.text('= 60 cans'), findsOneWidget);
    await show(t, find.byKey(const Key('total-ea')));
    expect(find.text('166 EA'), findsOneWidget); // 106 + 60
    expect(find.text('₹1,91,600.00'), findsOneWidget); // 100 x 1,652 + 60 x 440

    await show(t, find.byKey(const Key('save-draft')));
    await t.tap(find.byKey(const Key('save-draft')));
    await pumpUntil(t, find.byKey(const Key('saved-dialog')));
    expect(find.textContaining('Draft RE-ORD-'), findsOneWidget);
    await t.tap(find.byKey(const Key('saved-ok')));
    await t.pump(const Duration(seconds: 1));

    // the same order, made the way the web makes it (auth.php sign-in with a cookie, the browser's payload: EA = cartons x 4)
    final login = await api().raw('POST', 'auth.php', query: {'action': 'login'}, body: {'action': 'login', 'username': user[0], 'password': user[1], 'org': user[2]});
    final cookie = 'PHPSESSID=${login.phpSession}';
    final web = await api().raw('POST', 'orders.php', query: {'action': 'save'}, cookie: cookie, body: {
      'action': 'save', 'csrf': login.json['csrf'], 'id': 0, 'sap_code': sap, 'remarks': '$marker draft',
      'items': [{'item': hp20, 'ea': 100}, {'item': hp5, 'ea': 15 * 4}],
    });
    expect(web.status, 200, reason: jsonEncode(web.json));
    final drafts = await ordersWith('$marker draft', 'draft');
    expect(drafts, hasLength(2));
    String lines(Map o) => jsonEncode([
          for (final i in (o['items'] as List)..sort((a, b) => '${a['item']}'.compareTo('${b['item']}')))
            {for (final k in ['item', 'paid', 'foc', 'ea', 'vol', 'rate', 'gst']) k: i[k]},
        ]);
    String head(Map o) => jsonEncode({for (final k in ['sap_code', 'outlet', 'zone', 'state', 'ro', 'total_ea', 'total_vol', 'status', 'created_by']) k: o[k]});
    expect(lines(drafts[0]), lines(drafts[1]), reason: 'app order = web order, line by line');
    expect(head(drafts[0]), head(drafts[1]));
    expect(drafts[0]['total_ea'], 166);
    for (final d in drafts) {
      await api().post('orders.php', {'action': 'delete', 'id': d['id']});
    }
    await close(t);
  });

  testWidgets('a draft opens again with its quantities (5 L in cartons), is changed and saved; then deleted from the list', (t) async {
    await launch(t);
    await signIn(t);
    await fillForm(t, remarks: '$marker edit');
    await show(t, find.byKey(const Key('save-draft')));
    await t.tap(find.byKey(const Key('save-draft')));
    await pumpUntil(t, find.byKey(const Key('saved-dialog')));
    await t.tap(find.byKey(const Key('saved-ok')));
    await pumpUntil(t, find.byKey(const Key('order-sap')), gone: find.byKey(const Key('saved-dialog')));

    final ref = (await ordersWith('$marker edit', 'draft')).single['ref'];
    await show(t, find.byKey(const Key('drafts')));
    await t.tap(find.byKey(const Key('drafts')));
    await pumpUntil(t, find.byKey(Key('draft-$ref')));
    await t.tap(find.byKey(Key('draft-$ref')));
    await pumpUntil(t, find.byKey(const Key('editing-draft')));
    await quoted(t);
    expect({for (final l in container.read(newOrderProvider).lines) l.item: l.qtyText}, {hp20: '100', hp5: '15'}, reason: 'the 5 L comes back in cartons, not cans');
    await show(t, find.byKey(const Key('qty-$hp5')));
    expect(find.descendant(of: find.byKey(const Key('qty-$hp5')), matching: find.text('15')), findsOneWidget);

    await show(t, find.byKey(const Key('qty-$hp20')));
    await t.enterText(find.byKey(const Key('qty-$hp20')), '33');
    await quoted(t);
    await show(t, find.byKey(const Key('foc-$hp20')));
    expect(find.text('+ 1 EA FOC (free of cost) = 34 EA'), findsOneWidget);
    await show(t, find.byKey(const Key('save-draft')));
    await t.tap(find.byKey(const Key('save-draft')));
    await pumpUntil(t, find.byKey(const Key('saved-dialog')));
    await t.tap(find.byKey(const Key('saved-ok')));
    await t.pump(const Duration(seconds: 1));
    final saved = (await ordersWith('$marker edit', 'draft')).single;
    expect(saved['ref'], ref, reason: 'the same draft was updated, not a new one made');
    expect(saved['total_ea'], 34 + 60);

    // delete it from the drafts list
    await t.scrollUntilVisible(find.byKey(const Key('drafts')), -300, scrollable: list);
    await show(t, find.byKey(const Key('drafts')));
    if (find.byKey(Key('draft-menu-$ref')).evaluate().isEmpty) await t.tap(find.byKey(const Key('drafts'))); // open the list
    await pumpUntil(t, find.byKey(Key('draft-menu-$ref')));
    await t.tap(find.byKey(Key('draft-menu-$ref')));
    await pumpUntil(t, find.text('Delete'));
    await t.tap(find.text('Delete'));
    await pumpUntil(t, find.byKey(const Key('confirm-delete')));
    await t.tap(find.byKey(const Key('confirm-delete')));
    await pumpUntil(t, find.text('Draft $ref deleted'));
    expect(await ordersWith('$marker edit', 'draft'), isEmpty);
    await close(t);
  });

  testWidgets('double tap on Submit makes ONE order', (t) async {
    await launch(t);
    await signIn(t);
    await fillForm(t, remarks: '$marker double');
    await show(t, find.byKey(const Key('submit-order')));
    await t.tap(find.byKey(const Key('submit-order')));
    await pumpUntil(t, find.byKey(const Key('confirm-submit')));
    await t.tap(find.byKey(const Key('confirm-submit')));
    await t.tap(find.byKey(const Key('submit-order')), warnIfMissed: false); // a second, impatient tap
    await t.tap(find.byKey(const Key('submit-order')), warnIfMissed: false);
    await pumpUntil(t, find.byKey(const Key('saved-dialog')));
    expect(find.textContaining('submitted for approval'), findsOneWidget);
    await t.tap(find.byKey(const Key('saved-ok')));
    await t.pump(const Duration(seconds: 2));
    expect(await ordersWith('$marker double', 'pending'), hasLength(1));
    await close(t);
  });

  testWidgets('connection drops after the server saved the order: the app says so, the retry makes no second order', (t) async {
    final drop = DropFirstSave();
    await launch(t, adapter: drop);
    await signIn(t);
    await fillForm(t, remarks: '$marker drop');
    await show(t, find.byKey(const Key('submit-order')));
    await t.tap(find.byKey(const Key('submit-order')));
    await pumpUntil(t, find.byKey(const Key('confirm-submit')));
    await t.tap(find.byKey(const Key('confirm-submit')));
    final end = DateTime.now().add(const Duration(seconds: 20));
    while (DateTime.now().isBefore(end) && !container.read(newOrderProvider).uncertain) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(drop.dropped, isTrue);
    expect(container.read(newOrderProvider).uncertain, isTrue);
    await show(t, find.byKey(const Key('form-error')));
    // the message is in the form (on Android the page can move after the scroll: look offstage too)
    expect(t.widget<Text>(find.descendant(of: find.byKey(const Key('form-error'), skipOffstage: false), matching: find.byType(Text), skipOffstage: false)).data, contains('the order will not be saved twice'));
    expect(await ordersWith('$marker drop', 'pending'), hasLength(1), reason: 'the server did save it');

    await show(t, find.byKey(const Key('submit-order')));
    await t.tap(find.byKey(const Key('submit-order')));
    await pumpUntil(t, find.byKey(const Key('confirm-submit')));
    await t.tap(find.byKey(const Key('confirm-submit')));
    await pumpUntil(t, find.byKey(const Key('saved-dialog')));
    await t.tap(find.byKey(const Key('saved-ok')));
    await t.pump(const Duration(seconds: 1));
    expect(await ordersWith('$marker drop', 'pending'), hasLength(1), reason: 'still one order after the retry');
    await close(t);
  });
}
