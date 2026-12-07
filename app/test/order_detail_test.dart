import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/orders/presentation/order_detail_page.dart';
import 'package:portal/features/orders/presentation/order_list_page.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

void main() {
  late FakePortal portal;
  late MemoryTokenStore store;
  late Map<String, Object?> can;
  late String status;

  Map<String, Object?> order(int id) => {
        'id': id, 'ref': 'RE-ORD-${id.toString().padLeft(6, '0')}', 'status': status, 'doc_type': 'so', 'delivery_stage': status == 'approved' ? 'transit' : '',
        'outlet': 'TEST OUTLET', 'sap_code': '41000048', 'total_ea': 106, 'total_vol': 2120, 'created_by': 'fx_rohan_ro', 'approvers_label': 'TEST APPROVERS',
        'updated_at': '2026-12-02 10:00:00', 'items': [{'item': 'HP DEF - 1X20L', 'ea': 106, 'vol': 2120, 'foc': 6, 'paid': 100}],
        'events': [{'action': 'created', 'from_status': null, 'to_status': 'draft', 'username': 'fx_rohan_ro', 'user_label': 'FX', 'org': 'rohan', 'comment': null, 'created_at': '2026-12-02 09:00:00'}],
        'can': can,
      };

  (int, Map<String, Object?>) server(FakeRequest r) => switch (r.action) {
        'get' => (200, {'ok': true, 'order': order(int.parse('${r.query['id']}'))}),
        'list' => (200, {
            'ok': true,
            'orders': [for (var i = 0; i < 30; i++) order(1000 + int.parse('${r.query['offset'] ?? 0}') + i)],
            'has_more': r.query['offset'] == '0', 'offset': int.parse('${r.query['offset']}'), 'limit': 30,
          }),
        'meta' => (200, {'ok': true, 'me': {'username': 'fx', 'kind': 'rohan'}, 'perms': {'payment_step': true}, 'awaiting': {'count': 2}}),
        _ => (200, {'ok': true, 'order': order(7)}),
      };

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    status = 'pending';
    can = {'edit': false, 'correct': false, 'submit': false, 'delete': false, 'decide': false, 'pay_confirm': false, 'pay_reject': false};
  });

  List<Override> overrides() => [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: portal)),
      ];

  Future<void> pump(WidgetTester t, Widget w) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(), child: MaterialApp(home: w)));
    await t.pumpAndSettle();
  }

  const actions = ['act-approve', 'act-reject', 'act-edit', 'act-submit', 'act-delete', 'act-pay-confirm', 'act-pay-reject'];

  testWidgets('no "can" flag: no action button at all', (t) async {
    await pump(t, const OrderDetailPage(id: 7));
    expect(find.text('RE-ORD-000007'), findsOneWidget);
    for (final a in actions) {
      expect(find.byKey(Key(a)), findsNothing, reason: a);
    }
  });

  testWidgets('decide: approve sends the version the user saw; reject needs a reason', (t) async {
    can['decide'] = true;
    await pump(t, const OrderDetailPage(id: 7));
    expect(find.byKey(const Key('act-edit')), findsNothing);
    await t.tap(find.byKey(const Key('act-reject')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ask-ok')));
    await t.pumpAndSettle();
    expect(find.text('Please enter a reason for rejecting this order.'), findsOneWidget);
    expect(portal.count('reject'), 0);
    await t.enterText(find.byKey(const Key('ask-field')), 'Wrong outlet');
    await t.tap(find.byKey(const Key('ask-ok')));
    await t.pumpAndSettle();
    final r = portal.requests.singleWhere((r) => r.action == 'reject');
    expect(r.body['comment'], 'Wrong outlet');
    expect(r.body['seen_updated_at'], '2026-12-02 10:00:00');

    await t.tap(find.byKey(const Key('act-approve')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('approve-ok')));
    await t.pumpAndSettle();
    expect(portal.requests.singleWhere((r) => r.action == 'approve').body['seen_updated_at'], '2026-12-02 10:00:00');
  });

  testWidgets('payment: confirm sends the UTR, reject sends the reason', (t) async {
    status = 'approved';
    can['pay_confirm'] = true;
    can['pay_reject'] = true;
    await pump(t, const OrderDetailPage(id: 7));
    await t.tap(find.byKey(const Key('act-pay-confirm')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('ask-field')), 'UTR123456');
    await t.tap(find.byKey(const Key('ask-ok')));
    await t.pumpAndSettle();
    expect(portal.requests.singleWhere((r) => r.action == 'confirm_payment').body['utr'], 'UTR123456');
    await t.tap(find.byKey(const Key('act-pay-reject')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('ask-field')), 'Not received');
    await t.tap(find.byKey(const Key('ask-ok')));
    await t.pumpAndSettle();
    expect(portal.requests.singleWhere((r) => r.action == 'reject_payment').body['reason'], 'Not received');
  });

  testWidgets('own draft: edit, submit and delete; the timeline lists what is still to come', (t) async {
    status = 'draft';
    can..['edit'] = true..['submit'] = true..['delete'] = true;
    await pump(t, const OrderDetailPage(id: 7));
    for (final a in ['act-edit', 'act-submit', 'act-delete']) {
      expect(find.byKey(Key(a)), findsOneWidget);
    }
    expect(find.text('Draft created'), findsOneWidget);
    expect(find.text('Submitted for approval'), findsOneWidget);
    expect(find.text('Confirm payment'), findsOneWidget);
  });

  testWidgets('list: 30 at a time, the next page when scrolled to the end', (t) async {
    await pump(t, const Scaffold(body: OrderListPage(page: 'allorders')));
    expect(portal.requests.where((r) => r.action == 'list').first.query['limit'], '30');
    await t.drag(find.byKey(const Key('order-list-allorders')), const Offset(0, -20000));
    await t.pumpAndSettle();
    await t.drag(find.byKey(const Key('order-list-allorders')), const Offset(0, -20000));
    await t.pumpAndSettle();
    expect(portal.requests.where((r) => r.action == 'list').map((r) => r.query['offset']), containsAll(['0', '30']));
    expect(find.text('60 orders'), findsOneWidget);
  });

  testWidgets('approvals: the web\'s query (pending, waiting for me), no filters', (t) async {
    await pump(t, const Scaffold(body: OrderListPage(page: 'approvals')));
    final q = portal.requests.firstWhere((r) => r.action == 'list').query;
    expect(q['status'], 'pending');
    expect(q['awaiting'], '1');
    expect(find.byKey(const Key('list-search-approvals')), findsNothing);
  });
}
