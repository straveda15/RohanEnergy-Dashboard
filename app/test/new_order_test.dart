import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/orders/application/new_order_controller.dart';
import 'package:portal/features/orders/presentation/new_order_page.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

/// The fake server's numbers are deliberately NOT the real FOC chart: the test proves the app shows the server's figures and sends back the
/// server's EA, and never works anything out itself.
void main() {
  late FakePortal portal;
  late MemoryTokenStore store;
  Map<String, Object?> saveAnswer = {};
  int saveStatus = 200;
  bool rateFoc = false; // a user who may type the rate / GST % and the FOC of a line (meta.rate_foc)

  Map<String, Object?> quote(FakeRequest r) {
    final sap = '${r.body['sap_code'] ?? ''}';
    final ok = sap == '41000048';
    final lines = <Map<String, Object?>>[];
    var ea = 0, foc = 0, vol = 0;
    for (final it in (r.body['items'] as List? ?? [])) {
      final m = it as Map;
      final per = '${m['item']}'.contains('5L') ? 4 : 1;
      final q = m['qty'] as int? ?? (m['ea'] is int ? (m['ea'] as int) ~/ per : null);
      final paid = (q ?? 0) * per, f = m['foc'] != null ? int.parse('${m['foc']}') : (q != null && q >= 100 ? 7 : 0); // 7: not the real chart
      lines.add({
        'item': m['item'], 'unit': per > 1 ? 'cartons' : 'EA', 'per_carton': per, 'litres_per_ea': per > 1 ? 5 : 20, 'qty': q, 'paid': paid, 'foc': f,
        'ea': paid + f, 'vol': (paid + f) * 20, 'dlp': 1000.5, 'amount': paid * 1000.5, 'min': 20, 'available': null,
        'error': q == null ? 'Enter a quantity greater than 0.' : null, 'min_error': null,
        if (rateFoc) ...{
          'foc_editable': per == 1, 'manual_foc': m['foc'] != null, 'final': m['final'], 'gst': '${m['gst'] ?? '18'}',
          'save': {if (m['foc'] != null) 'foc': '${m['foc']}', if (m['final'] != null) 'rate': 847.4576, 'gst': '${m['gst'] ?? '18'}'},   // what the server wants Save to send
        },
      });
      if (q != null) {
        ea += paid + f;
        foc += f;
        vol += (paid + f) * 20;
      }
    }
    final errs = <String, String>{if (!ok) 'sap_code': 'Enter the SAP code.', if (lines.isEmpty) 'items': 'Add at least one item before submitting.'};
    return {
      'ok': true,
      'quote': {
        'date': '2026-12-02', 'date_editable': false, 'date_error': null, 'sap_fixed': false,
        'outlet': ok ? {'sap_code': sap, 'outlet': 'TEST OUTLET', 'zone': 'Central Zone', 'ro': 'BHOPAL RET RO'} : null,
        'sap_error': ok || sap.isEmpty ? null : 'SAP code not found in the outlet list.',
        'lines': lines, 'totals': {'paid': ea - foc, 'foc': foc, 'ea': ea, 'vol': vol, 'amount': (ea - foc) * 1000.5},
        'submit_errors': errs, 'can_submit': errs.isEmpty && lines.every((l) => l['error'] == null), 'approvers_text': 'HPCL TEST APPROVER', 'final_on_submit': false, 'rate_foc': rateFoc,
      },
    };
  }

  (int, Map<String, Object?>) server(FakeRequest r) => switch (r.action) {
        'meta' => (200, {
            'ok': true,
            'me': {'username': 'rohan_c1', 'kind': 'rohan', 'level': 'zone', 'hsuper': false, 'sap_code': ''},
            'products': [
              {'name': 'HP DEF - 1X20L', 'brand': 'hp', 'brand_name': 'HP DEF', 'per_carton': 1, 'litres': 20},
              {'name': 'HP DEF - 1X5L', 'brand': 'hp', 'brand_name': 'HP DEF', 'per_carton': 4, 'litres': 5},
            ],
            'prices': [
              {'item': 'HP DEF - 1X20L', 'rate': 1000, 'gst_set': true},
              {'item': 'HP DEF - 1X5L', 'rate': 100, 'gst_set': true},
            ],
            'stock': [], 'stock_enabled': false, 'rate_foc': rateFoc,
          }),
        'quote' => (200, quote(r)),
        'list' => (200, {'ok': true, 'orders': []}),
        'save' => (saveStatus, saveAnswer),
        _ => (200, {'ok': true}),
      };

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    saveStatus = 200;
    rateFoc = false;
    saveAnswer = {
      'ok': true, 'submitted': true,
      'order': {'id': 7, 'ref': 'RE-ORD-000007', 'status': 'pending', 'outlet': 'TEST OUTLET', 'total_ea': 107, 'total_vol': 2140, 'created_by': 'rohan_c1',
        'items': [{'item': 'HP DEF - 1X20L', 'ea': 107, 'vol': 2140, 'foc': 7, 'paid': 100}]},
    };
  });

  List<Override> overrides() => [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: portal)),
      ];

  Future<void> pumpPage(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(), child: const MaterialApp(home: Scaffold(body: NewOrderPage()))));
    await t.pumpAndSettle();
  }

  Future<void> settle(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 400)); // the quote is asked 350 ms after typing stops
    await t.pumpAndSettle();
  }

  Future<void> fill(WidgetTester t) async {
    await t.enterText(find.byKey(const Key('order-sap')), '41000048');
    await settle(t);
    await t.tap(find.byKey(const Key('add-item')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pick-HP DEF - 1X20L')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('qty-HP DEF - 1X20L')), '100');
    await settle(t);
  }

  testWidgets('shows the outlet, the FOC and the totals the server worked out', (t) async {
    await pumpPage(t);
    await fill(t);
    expect(find.byKey(const Key('outlet-name')), findsOneWidget);
    expect(find.text('TEST OUTLET'), findsOneWidget);
    expect(find.text('+ 7 EA FOC (free of cost) = 107 EA'), findsOneWidget);
    expect(find.text('107 EA'), findsOneWidget);
    expect(find.text('₹1,00,050.00'), findsWidgets); // 100 x 1000.50, as the server said
    expect(portal.requests.last.body['items'], [{'item': 'HP DEF - 1X20L', 'qty': 100}]);
  });

  testWidgets('rate / FOC on the line: a user who may sees the boxes; what is typed goes to the server, and Save sends what the server says', (t) async {
    rateFoc = true;
    await pumpPage(t);
    await fill(t);
    expect(find.byKey(const Key('foc-in-HP DEF - 1X20L')), findsOneWidget);
    expect(find.byKey(const Key('final-in-HP DEF - 1X20L')), findsOneWidget);
    expect(find.byKey(const Key('gst-in-HP DEF - 1X20L')), findsOneWidget);
    expect(portal.requests.last.body['items'], [{'item': 'HP DEF - 1X20L', 'qty': 100}]); // nothing typed: the lists are used
    await t.enterText(find.byKey(const Key('foc-in-HP DEF - 1X20L')), '3');
    await settle(t);
    await t.enterText(find.byKey(const Key('final-in-HP DEF - 1X20L')), '1000');
    await settle(t);
    expect(portal.requests.last.body['items'], [{'item': 'HP DEF - 1X20L', 'qty': 100, 'foc': '3', 'final': '1000'}]);
    expect(find.text('+ 3 EA FOC (free of cost) = 103 EA'), findsOneWidget);
    await t.tap(find.byKey(const Key('save-draft')));
    await t.pumpAndSettle();
    expect(portal.requests.lastWhere((r) => r.action == 'save').body['items'], [{'item': 'HP DEF - 1X20L', 'ea': 100, 'foc': '3', 'rate': 847.4576, 'gst': '18'}]);
  });

  testWidgets('without the permission there are no rate / FOC boxes', (t) async {
    await pumpPage(t);
    await fill(t);
    expect(find.byKey(const Key('foc-in-HP DEF - 1X20L')), findsNothing);
    expect(find.byKey(const Key('final-in-HP DEF - 1X20L')), findsNothing);
  });

  testWidgets('the 5 L is typed in cartons and the server turns it into cans', (t) async {
    await pumpPage(t);
    await t.tap(find.byKey(const Key('add-item')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('pick-HP DEF - 1X5L')));
    await t.pumpAndSettle();
    expect(find.text('Quantity (cartons)'), findsOneWidget);
    await t.enterText(find.byKey(const Key('qty-HP DEF - 1X5L')), '15');
    await settle(t);
    expect(find.text('= 60 cans'), findsOneWidget);
  });

  testWidgets('submit: confirm, then save sends the server\'s EA and a client_ref', (t) async {
    await pumpPage(t);
    await fill(t);
    await t.tap(find.byKey(const Key('submit-order')));
    await t.pumpAndSettle();
    expect(find.descendant(of: find.byType(AlertDialog), matching: find.textContaining('HPCL TEST APPROVER')), findsOneWidget);
    await t.tap(find.byKey(const Key('confirm-submit')));
    await t.pumpAndSettle();
    final save = portal.requests.where((r) => r.action == 'save').single;
    expect(save.body['items'], [{'item': 'HP DEF - 1X20L', 'ea': 100}]);
    expect(save.body['submit'], true);
    expect('${save.body['client_ref']}', matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(find.text('Order RE-ORD-000007 submitted for approval'), findsOneWidget);
  });

  testWidgets('submit is refused before any request when the server says it cannot be submitted', (t) async {
    await pumpPage(t);
    await t.tap(find.byKey(const Key('submit-order')));
    await t.pumpAndSettle();
    expect(find.text('Please fix the highlighted fields.'), findsOneWidget);
    expect(find.text('Enter the SAP code.'), findsOneWidget);
    expect(portal.count('save'), 0);
  });

  testWidgets('the server\'s field errors land on the right line', (t) async {
    saveStatus = 422;
    saveAnswer = {'ok': false, 'error': 'Please fix the highlighted fields.', 'fields': {'item_0': 'Only 10 EA of this product is available.'}};
    await pumpPage(t);
    await fill(t);
    await t.tap(find.byKey(const Key('save-draft')));
    await t.pumpAndSettle();
    expect(find.text('Only 10 EA of this product is available.'), findsOneWidget);
  });

  test('double tap: a second save while the first runs sends nothing; a retry after a network failure sends the same client_ref', () async {
    final c = ProviderContainer(retry: noRetry, overrides: overrides());
    addTearDown(c.dispose);
    final sub = c.listen(newOrderProvider, (_, _) {});
    addTearDown(sub.close);
    final n = c.read(newOrderProvider.notifier);
    await n.load();
    n.setSap('41000048');
    n.addItem('HP DEF - 1X20L');
    n.setQty(c.read(newOrderProvider).lines.first.key, '100');
    final q = await n.prepare(submit: true);
    expect(q, isNotNull);

    final both = await Future.wait([n.commit(submit: true, q: q!), n.commit(submit: true, q: q)]);
    expect(both.whereType<SaveDone>(), hasLength(1));
    expect(portal.count('save'), 1);

    // the connection drops: the app says so and keeps the client_ref; the next press sends the same one
    portal.offline = true;
    expect(await n.commit(submit: true, q: q), isNull);
    expect(c.read(newOrderProvider).uncertain, isTrue);
    portal.offline = false;
    await n.commit(submit: true, q: q);
    final refs = portal.requests.where((r) => r.action == 'save').map((r) => r.body['client_ref']).toSet();
    expect(refs, hasLength(1));
  });

  test('a draft leaves blank lines out', () async {
    final c = ProviderContainer(retry: noRetry, overrides: overrides());
    addTearDown(c.dispose);
    final sub = c.listen(newOrderProvider, (_, _) {});
    addTearDown(sub.close);
    final n = c.read(newOrderProvider.notifier);
    await n.load();
    n.setSap('41000048');
    n.addItem('HP DEF - 1X20L');
    n.addItem('HP DEF - 1X5L');
    n.setQty(c.read(newOrderProvider).lines.first.key, '100');
    final q = await n.prepare(submit: false);
    await n.commit(submit: false, q: q!);
    expect(portal.requests.lastWhere((r) => r.action == 'save').body['items'], [{'item': 'HP DEF - 1X20L', 'ea': 100}]);
  });
}
