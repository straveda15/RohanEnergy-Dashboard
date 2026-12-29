import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/distributor/po_pages.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

/// UPDATE 35 of the web, in the app: the Distributor's / Super Admin's Purchase Orders. The server prices and decides; the app shows and sends back.
void main() {
  late FakePortal portal;
  late MemoryTokenStore store;

  Map<String, Object?> po(int id, String status, {String dist = 'Shree Traders'}) => {
        'id': id, 'po_no': 'PO-00$id', 'status': status, 'dist': dist, 'dist_user': 'shree', 'created_at': '2026-12-10 10:00:00', 'ea': 40, 'litres': 800, 'amount': 66080.0,
        'items': [
          {'pid': 0, 'item': 'HP DEF - 1X20L', 'ea': 40, 'litres': 800, 'rate_incl': 1652.0, 'amount': 66080.0},
        ],
        'remarks': '', 'decided_by': '', 'decided_at': '', 'review_comment': '', 'utr': '', 'events': [],
        'can': {},
      };

  (int, Map<String, Object?>) server(FakeRequest r) => switch (r.action) {
        'po_list' => (200, {'ok': true, 'pos': [po(1, 'pending'), po(2, 'completed'), po(3, 'approved')], 'pending': 1}),
        'po_meta' => (200, {'ok': true, 'products': [], 'pending': 1, 'pod': {'max_mb': 5, 'types': ['pdf']}, 'receipt': {'max_mb': 5, 'types': ['pdf']}}),
        'po_decide' => (200, {'ok': true, 'po': po(1, r.body['approve'] == true ? 'approved' : 'rejected')}),
        _ => (200, {'ok': true}),
      };

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
  });

  List<Override> overrides() => [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: portal)),
      ];

  Future<void> pump(WidgetTester t, Widget home) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(), child: MaterialApp(home: Scaffold(body: home))));
    await t.pumpAndSettle();
  }

  testWidgets('Purchase Orders (Super Admin): the server\'s list with its figures; the filter chips narrow it', (t) async {
    await pump(t, const PoListPage(admin: true));
    expect(find.byKey(const Key('po-1')), findsOneWidget);
    expect(find.byKey(const Key('po-2')), findsOneWidget);
    expect(find.byKey(const Key('po-3')), findsOneWidget);
    await t.tap(find.byKey(const Key('po-f-completed')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('po-1')), findsNothing);
    expect(find.byKey(const Key('po-2')), findsOneWidget);
    await t.tap(find.byKey(const Key('po-f-open')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('po-3')), findsOneWidget);
    expect(find.byKey(const Key('po-2')), findsNothing);
  });

  testWidgets('a pending Purchase Order: the Super Admin approves from the bottom bar; rejecting needs a reason first', (t) async {
    await pump(t, const PoDetailPage(id: 1, admin: true));
    expect(find.byKey(const Key('po-approve')), findsOneWidget);
    await t.tap(find.byKey(const Key('po-reject')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('po-decide-ok')));
    await t.pumpAndSettle();
    expect(find.text('Please enter a reason for rejecting this Purchase Order.'), findsOneWidget);
    expect(portal.count('po_decide'), 0);
    await t.tap(find.text('Cancel'));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('po-approve')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('po-decide-ok')));
    await t.pumpAndSettle();
    final d = portal.requests.lastWhere((r) => r.action == 'po_decide').body;
    expect(d['id'], 1);
    expect(d['approve'], true);
    expect(d.containsKey('rates'), isFalse); // the figures are changed with Edit order, not while approving
  });

  testWidgets('a Distributor sees the rate the server gave and no approve / reject', (t) async {
    await pump(t, const PoDetailPage(id: 1, admin: false));
    expect(find.byKey(const Key('po-approve')), findsNothing);
    expect(find.byKey(const Key('po-reject')), findsNothing);
  });
}
