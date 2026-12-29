import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/distributor/po_pages.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

void main() {
  late FakePortal portal;

  Map<String, Object?> po(int id, String status, {String brand = 'hp'}) => {
        'id': id, 'po_no': 'PO-0000$id', 'status': status, 'brand': brand, 'brand_name': brand == 'hp' ? 'HP DEF' : 'TATA MOTORS',
        'dist': 'Shree Traders', 'dist_user': 'shree', 'created_at': '2026-12-28 10:00:00', 'ea': 106, 'foc': 6, 'litres': 2120, 'amount': 165200.0,
        'items': [
          {'pid': 0, 'item': brand == 'hp' ? 'HP DEF - 1X20L' : 'TATA DEF 20L', 'gst': 18, 'ea': 106, 'paid': 100, 'foc': 6, 'has_foc': true, 'litres': 2120, 'rate_incl': 1652.0, 'amount': 165200.0},
        ],
        'files': <String, Object?>{}, 'log': <Object?>[], 'remarks': '', 'decided_by': '', 'decided_at': '', 'review_comment': '', 'utr': '',
      };

  var pos = <Map<String, Object?>>[];

  (int, Map<String, Object?>) server(FakeRequest r) => switch (r.action) {
        'po_list' => (200, {'ok': true, 'pos': pos, 'pending': 0}),
        'po_meta' => (200, {
            'ok': true,
            'me': {'label': 'Shree Traders', 'brands': ['hp', 'tata']},
            'products': [
              {'pid': 0, 'name': 'HP DEF - 1X20L', 'brand': 'hp', 'litres': 20, 'rate_incl': 1652.0},
              {'pid': 1, 'name': 'TATA DEF 20L', 'brand': 'tata', 'litres': 20, 'rate_incl': 1652.0},
            ],
            'receipt': {'max_bytes': 5000000, 'types': ['pdf']},
          }),
        'po_quote' => (200, {
            'ok': true,
            'lines': [
              {'pid': 0, 'item': 'HP DEF - 1X20L', 'brand': 'hp', 'paid': 100, 'foc': 6, 'ea': 106, 'litres': 2120, 'amount': 165200.0},
              {'pid': 1, 'item': 'TATA DEF 20L', 'brand': 'tata', 'paid': 54, 'foc': 3, 'ea': 57, 'litres': 1140, 'amount': 89208.0},
            ],
            'totals': {'paid': 154, 'foc': 9, 'ea': 163, 'litres': 3260, 'amount': 254408.0},
          }),
        'po_decide' => (200, {'ok': true, 'po': po(1, 'approved')}),
        'po_edit' => (200, {'ok': true, 'po': po(1, 'pending'), 'lines': [{'pid': 0, 'foc': 7, 'ea': 127, 'litres': 2540, 'amount': 192000.0}], 'totals': {'ea': 127, 'foc': 7, 'litres': 2540, 'amount': 192000.0}}),
        _ => (200, {'ok': true}),
      };

  Future<void> pump(WidgetTester t, Widget home) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    await t.pumpWidget(ProviderScope(
      retry: noRetry,
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: portal)),
      ],
      child: MaterialApp(home: Scaffold(body: home)),
    ));
    await t.pumpAndSettle();
  }

  testWidgets('a pending Purchase Order is only reviewed from the list; Edit order saves the figures; then it is approved', (t) async {
    pos = [po(1, 'pending'), po(2, 'approved', brand: 'tata'), po(3, 'paid'), po(4, 'pod')];
    await pump(t, const PoListPage(admin: true));
    expect(find.text('Upload POD'), findsOneWidget);
    expect(find.text('Upload receipt'), findsOneWidget);
    expect(find.byKey(const Key('po-q-pay-4')), findsNothing); // the payment is the Distributor's to confirm
    expect(find.text('Approve'), findsNothing);
    await t.tap(find.byKey(const Key('po-q-review-1')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('po-edit')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('pe-ea-0')), '120');
    await t.enterText(find.byKey(const Key('pe-rate-0')), '1600');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    final asked = portal.requests.lastWhere((r) => r.action == 'po_edit').body;
    expect([asked['preview'], (asked['items'] as List).single], [1, {'pid': 0, 'ea': '120', 'foc': '', 'rate': '1600', 'gst': '18'}]); // a new quantity: the FOC list
    await t.enterText(find.byKey(const Key('pe-foc-0')), '10');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pe-save')));
    await t.pumpAndSettle();
    final sent = portal.requests.lastWhere((r) => r.action == 'po_edit').body;
    expect([sent.containsKey('preview'), (sent['items'] as List).single], [false, {'pid': 0, 'ea': '120', 'foc': '10', 'rate': '1600', 'gst': '18'}]);
    expect(portal.count('po_decide'), 0);
    expect(find.text('Review'), findsOneWidget); // the same cards as a normal order waiting for approval
    expect(find.text('Edit order & rates'), findsOneWidget);
    await t.tap(find.byKey(const Key('po-approve')));
    await t.pumpAndSettle();
    expect(portal.count('po_decide'), 0); // asked once more, with the comment
    await t.tap(find.byKey(const Key('po-decide-ok')));
    await t.pumpAndSettle();
    expect(portal.requests.lastWhere((r) => r.action == 'po_decide').body['approve'], true);
  });

  testWidgets('quick buttons of the Distributor: Confirm payment after the invoice', (t) async {
    pos = [po(4, 'pod'), po(2, 'approved', brand: 'tata')];
    await pump(t, const PoListPage(admin: false));
    expect(find.byKey(const Key('po-q-upload-2')), findsOneWidget);
    await t.tap(find.byKey(const Key('po-q-pay-4')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('po-utr')), 'UTR123456');
    await t.tap(find.byKey(const Key('po-pay-ok')));
    await t.pumpAndSettle();
    expect(portal.requests.singleWhere((r) => r.action == 'po_pay').body['utr'], 'UTR123456');
  });

  testWidgets('a TATA Motors Purchase Order has one step after approval: the Proof of Delivery', (t) async {
    pos = [po(2, 'approved', brand: 'tata')];
    await pump(t, const PoDetailPage(id: 2, admin: false));
    expect(find.byKey(const Key('po-upload-pod')), findsOneWidget);
    expect(find.text('Upload Proof of Delivery'), findsOneWidget);
    expect(find.text('Confirm payment'), findsNothing);
    expect(find.text('Payment receipt'), findsNothing);
  });

  testWidgets('New Purchase: FOC and totals are the server\'s; both brands are announced as two Purchase Orders', (t) async {
    await pump(t, const NewPurchasePage());
    await t.enterText(find.byKey(const Key('np-qty-0')), '100');
    await t.enterText(find.byKey(const Key('np-qty-1')), '54');
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
    expect(find.textContaining('+ 6 EA FOC = 106 EA'), findsOneWidget);
    expect(find.textContaining('Total: 163 EA (incl. 9 FOC)'), findsOneWidget);
    await t.tap(find.byKey(const Key('np-place')));
    await t.pumpAndSettle();
    expect(find.text('HP DEF and TATA Motors are placed as two separate Purchase Orders.'), findsOneWidget);
    expect(portal.count('po_create'), 0);
  });
}
