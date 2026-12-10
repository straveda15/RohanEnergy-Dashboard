// Phase 4 exit test: an order's life across roles, through the app's screens, against the local dev portal; then the same flow the web's way
// (cookie sessions, the browser's requests) and the two end states compared.
//   flutter test integration_test/lifecycle_test.dart --flavor dev -d <device>
// Accounts (dev fixtures): fx_rohan_ro (Rohan Regional Officer, places the order) and fx_hsuper (HPCL Super Admin, decides it).
// Leaves approved orders in the dev database (main/dev/mac/reset.sh clears them).
import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/orders/application/new_order_controller.dart';
import 'package:portal/main.dart' show noRetry;

const placer = ['fx_rohan_ro', 'Fixture#2026', 'rohan'];
const approver = ['fx_hsuper', 'Fixture#2026', 'hpcl'];
const sap = '41000048';
const hp20 = 'HP DEF - 1X20L';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  final marker = 'itest-life-${DateTime.now().millisecondsSinceEpoch}';

  Future<void> settle(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpUntil(WidgetTester t, Finder f, {Finder? gone, Duration timeout = const Duration(seconds: 20)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty && (gone == null || gone.evaluate().isEmpty)) return settle(t);
    }
    final shown = [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data].whereType<String>().take(40).toList();
    fail('Timed out waiting for ${f.describeMatch(Plurality.one)}. On screen: $shown');
  }

  Future<void> launch(WidgetTester t) async {
    container = ProviderContainer(retry: noRetry);
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    container.dispose();
  }

  Future<void> signIn(WidgetTester t, List<String> who) async {
    await SecureTokenStore().clear();
    await launch(t);
    await pumpUntil(t, find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(Key('login-tab-${who[2]}')));
    await t.pump();
    await t.enterText(find.byKey(const Key('login-username')), who[0]);
    await t.enterText(find.byKey(const Key('login-password')), who[1]);
    await t.tap(find.byKey(const Key('login-submit')));
    await pumpUntil(t, find.byKey(const Key('tab-more')), gone: find.byKey(const Key('login-submit')));
  }

  ApiClient api() => container.read(apiClientProvider);
  Future<Map> byMarker() async {
    for (final st in ['pending', 'rejected', 'approved']) {
      for (final o in ((await api().get('orders.php', {'action': 'list', 'status': st}))['orders'] as List)) {
        if ((o as Map)['remarks'] == marker) return o;
      }
    }
    throw StateError('order $marker not found');
  }

  /// Opens the order from a list tab (My Orders: searched by its number; Approvals: newest first, scrolled to).
  Future<void> openFromList(WidgetTester t, String tab, String ref) async {
    await t.tap(find.byKey(Key('tab-$tab')));
    await settle(t, 10);
    if (tab != 'approvals') {
      await t.enterText(find.byKey(Key('list-search-$tab')), ref);
      await settle(t, 8);
    }
    final card = find.byKey(Key('order-$ref'));
    await pumpUntil(t, find.byKey(Key('order-list-$tab')));
    await t.scrollUntilVisible(card, 300, scrollable: find.descendant(of: find.byKey(Key('order-list-$tab')), matching: find.byType(Scrollable)).first);
    await settle(t);
    await t.tap(card);
    await pumpUntil(t, find.byKey(const Key('order-detail')));
  }

  Future<void> answer(WidgetTester t, String text, {Key ok = const Key('ask-ok')}) async {
    await pumpUntil(t, find.byKey(const Key('ask-field')));
    await t.enterText(find.byKey(const Key('ask-field')), text);
    await t.tap(find.byKey(ok));
    await settle(t, 10);
  }

  testWidgets('place -> reject -> edit & resubmit -> approve -> payment rejected -> confirmed, through the app; = the same flow on the web', (t) async {
    // 1. the Regional Officer places and submits the order
    await signIn(t, placer);
    await t.tap(find.byKey(const Key('tab-neworder')));   // since Phase 10 the first tab is the Dashboard
    await pumpUntil(t, find.byKey(const Key('new-order-list')));
    final list = find.descendant(of: find.byKey(const Key('new-order-list')), matching: find.byType(Scrollable)).first;
    Future<void> show(Finder f) async {
      if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 300, scrollable: list);
      await t.ensureVisible(f);
      await settle(t, 8);
    }

    await t.enterText(find.byKey(const Key('order-sap')), sap);
    await pumpUntil(t, find.byKey(const Key('outlet-name')));
    await show(find.byKey(const Key('add-item')));
    await t.tap(find.byKey(const Key('add-item')));
    await pumpUntil(t, find.byKey(const Key('pick-$hp20')));
    await t.tap(find.byKey(const Key('pick-$hp20')));
    await pumpUntil(t, find.byKey(const Key('qty-$hp20')));
    await t.enterText(find.byKey(const Key('qty-$hp20')), '100');
    await show(find.byKey(const Key('order-remarks')));
    await t.enterText(find.byKey(const Key('order-remarks')), marker);
    await show(find.byKey(const Key('submit-order')));
    await t.tap(find.byKey(const Key('submit-order')));
    await pumpUntil(t, find.byKey(const Key('confirm-submit')));
    await t.tap(find.byKey(const Key('confirm-submit')));
    await pumpUntil(t, find.byKey(const Key('saved-dialog')));
    await t.tap(find.byKey(const Key('saved-ok')));
    await settle(t, 10);
    final ref = '${(await byMarker())['ref']}';

    // the placer may not decide it: no approve / reject on its page
    await openFromList(t, 'myorders', ref);
    expect(find.text('Pending approval'), findsWidgets);
    expect(find.byKey(const Key('act-approve')), findsNothing);
    expect(find.byKey(const Key('act-reject')), findsNothing);
    await close(t);

    // 2. the HPCL Super Admin finds it under Approvals (badge) and rejects it with a reason
    await signIn(t, approver);
    await openFromList(t, 'approvals', ref);
    await t.tap(find.byKey(const Key('act-reject')));
    await answer(t, 'Please order 200 EA');
    await pumpUntil(t, find.text('Rejected'));
    expect(find.byKey(const Key('act-approve')), findsNothing, reason: 'decided: no more buttons');
    await close(t);

    // 3. the officer edits and resubmits it (Edit & resubmit opens it in the order form)
    await signIn(t, placer);
    await openFromList(t, 'myorders', ref);
    expect(find.textContaining('Please order 200 EA'), findsWidgets); // the "Rejected by" note and the history
    await t.tap(find.byKey(const Key('act-edit')));
    await pumpUntil(t, find.byKey(const Key('editing-draft')));
    final end = DateTime.now().add(const Duration(seconds: 15));
    while (DateTime.now().isBefore(end) && container.read(newOrderProvider).lines.firstOrNull?.qtyText != '100') {
      await t.pump(const Duration(milliseconds: 100));
    }
    await show(find.byKey(const Key('qty-$hp20')));
    await t.enterText(find.byKey(const Key('qty-$hp20')), '200');
    await settle(t, 8);
    await show(find.byKey(const Key('submit-order')));
    expect(find.text('Resubmit for approval →'), findsOneWidget);
    await t.tap(find.byKey(const Key('submit-order')));
    await pumpUntil(t, find.byKey(const Key('confirm-submit')));
    await t.tap(find.byKey(const Key('confirm-submit')));
    await pumpUntil(t, find.byKey(const Key('saved-dialog')));
    expect(find.text('Total 214 EA · 4,280 L'), findsOneWidget); // 200 + 14 FOC, the server's figures
    await t.tap(find.byKey(const Key('saved-ok')));
    await settle(t, 10);
    await close(t);

    // 4. the HPCL Super Admin approves it
    await signIn(t, approver);
    await openFromList(t, 'approvals', ref);
    await t.tap(find.byKey(const Key('act-approve')));
    await answer(t, '', ok: const Key('approve-ok'));
    await pumpUntil(t, find.text('In transit'));
    await close(t);

    // 5. the officer rejects the payment once, then confirms it with the UTR
    await signIn(t, placer);
    await openFromList(t, 'myorders', ref);
    await t.tap(find.byKey(const Key('act-pay-reject')));
    await answer(t, 'Not received yet');
    await pumpUntil(t, find.text('Payment rejected'));
    expect(find.byKey(const Key('act-pay-reject')), findsNothing, reason: 'already rejected: only confirm is left');
    await t.tap(find.byKey(const Key('act-pay-confirm')));
    await answer(t, 'UTRAPP123456');
    await pumpUntil(t, find.text('Payment confirmed'));
    expect(find.byKey(const Key('act-pay-confirm')), findsNothing);
    final appOrder = (await api().get('orders.php', {'action': 'get', 'id': '${(await byMarker())['id']}'}))['order'] as Map;

    // 6. the same flow the web's way (cookie sessions and the browser's requests)
    Future<(String, String)> webLogin(List<String> who) async {
      final r = await api().raw('POST', 'auth.php', query: {'action': 'login'}, body: {'action': 'login', 'username': who[0], 'password': who[1], 'org': who[2]});
      return ('PHPSESSID=${r.phpSession}', '${r.json['csrf']}');
    }

    Future<Map> post(String cookie, String csrf, Map<String, Object?> body) async =>
        (await api().raw('POST', 'orders.php', query: {'action': body['action']}, cookie: cookie, body: {...body, 'csrf': csrf})).json;
    Future<Map> get(String cookie, Object? id) async => (await api().raw('GET', 'orders.php', query: {'action': 'get', 'id': '$id'}, cookie: cookie)).json['order'] as Map;

    final (pc, pt) = await webLogin(placer);
    final (ac, at) = await webLogin(approver);
    final webMarker = '$marker web';
    var w = (await post(pc, pt, {'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': webMarker, 'submit': true, 'items': [{'item': hp20, 'ea': 100}]}))['order'] as Map;
    await post(ac, at, {'action': 'reject', 'id': w['id'], 'comment': 'Please order 200 EA', 'seen_updated_at': (await get(ac, w['id']))['updated_at']});
    await post(pc, pt, {'action': 'save', 'id': w['id'], 'sap_code': sap, 'remarks': webMarker, 'submit': true, 'items': [{'item': hp20, 'ea': 200}]});
    await post(ac, at, {'action': 'approve', 'id': w['id'], 'comment': '', 'seen_updated_at': (await get(ac, w['id']))['updated_at']});
    await post(pc, pt, {'action': 'reject_payment', 'id': w['id'], 'reason': 'Not received yet'});
    await post(pc, pt, {'action': 'confirm_payment', 'id': w['id'], 'utr': 'UTRWEB123456'});
    final webOrder = await get(pc, w['id']);

    String norm(Map o) => jsonEncode({
          for (final k in ['status', 'delivery_stage', 'doc_type', 'zone', 'state', 'ro', 'sap_code', 'outlet', 'total_ea', 'total_vol', 'created_by', 'decided_by', 'review_comment', 'placed_role', 'tax_inv'])
            k: o[k],
          'pay': {'status': (o['pay'] as Map?)?['status'], 'by': (o['pay'] as Map?)?['by']},
          'items': [for (final i in (o['items'] as List)) {for (final k in ['item', 'paid', 'foc', 'ea', 'vol', 'rate', 'gst']) k: (i as Map)[k]}],
          'events': [for (final e in (o['events'] as List)) '${(e as Map)['action']}:${e['from_status']}>${e['to_status']}:${e['user_label']}'],
        });
    expect(norm(appOrder), norm(webOrder), reason: 'the app flow and the web flow end in the same state');
    expect(appOrder['status'], 'approved');
    expect((appOrder['pay'] as Map)['status'], 'confirmed');
    expect(appOrder['total_ea'], 214);
    await close(t);
  });
}
