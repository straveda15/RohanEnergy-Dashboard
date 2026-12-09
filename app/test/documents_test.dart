import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/files/documents_section.dart';
import 'package:portal/features/orders/presentation/order_detail_page.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

/// Phase 6 on the phone side: the Documents card follows the server's can flags, the PDF comes from doc_pdf and is shown / shared / saved as it came;
/// the badges and the "new orders waiting" message follow orders.php meta every 10 s, like the web.
void main() {
  late FakePortal portal;
  late MemoryTokenStore store;
  late Map<String, Object?> can;
  final pdf = Uint8List.fromList('%PDF-1.3\n% fake sales order\n%%EOF'.codeUnits);
  String? shared, saved;
  List<int>? sharedBytes, shown;

  Map<String, Object?> order(int id) => {
        'id': id, 'ref': 'RE-ORD-000007', 'status': 'approved', 'doc_type': 'so', 'delivery_stage': 'transit', 'outlet': 'TEST OUTLET', 'sap_code': '41000048',
        'total_ea': 106, 'total_vol': 2120, 'created_by': 'fx_rohan_ro', 'approvers_label': 'X', 'voucher_no': 'RCSO2/26-27/36', 'invoice_no': 'RETI/26-27/36',
        'tax_inv': true, 'items': [{'item': 'HP DEF - 1X20L', 'ea': 106, 'vol': 2120, 'foc': 6, 'paid': 100}], 'events': [], 'can': can,
      };

  (int, Map<String, Object?>) server(FakeRequest r) => switch (r.action) {
        'get' => (200, {'ok': true, 'order': order(7)}),
        'meta' => (200, {'ok': true, 'me': {'username': 'fx', 'kind': 'rohan'}, 'awaiting': {'count': 0}}),
        'doc_pdf' => (404, {'ok': false, 'error': 'This order has no Tax Invoice.'}),
        _ => (200, {'ok': true}),
      };

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    can = {'sales_order': true, 'tax_invoice': true};
    shared = saved = null;
    sharedBytes = shown = null;
  });

  List<Override> overrides(HttpClientAdapter adapter) => [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: adapter)),
        docActionsProvider.overrideWithValue(DocActions(
          viewer: (b, name) {
            shown = b;
            return Center(child: Text('viewer: ${b.length} bytes', key: const Key('fake-viewer')));
          },
          share: (b, name, _) async {
            shared = name;
            sharedBytes = b;
          },
          save: (b, name) async {
            saved = name;
            return true;
          },
        )),
      ];

  Future<void> pump(WidgetTester t, {HttpClientAdapter? adapter}) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final router = GoRouter(initialLocation: '/order/7', routes: [
      GoRoute(path: '/order/:id', builder: (_, st) => OrderDetailPage(id: int.parse(st.pathParameters['id']!)), routes: [
        GoRoute(path: 'doc/:doc', builder: (_, st) => DocumentScreen(orderId: int.parse(st.pathParameters['id']!), doc: st.pathParameters['doc']!)),
      ]),
    ]);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(adapter ?? _PdfPortal(portal, pdf)), child: MaterialApp.router(routerConfig: router)));
    await t.pumpAndSettle();
  }

  testWidgets('no document flag: no Documents card', (t) async {
    can = {'sales_order': false, 'tax_invoice': false};
    await pump(t);
    expect(find.text('RE-ORD-000007'), findsOneWidget);
    expect(find.byKey(const Key('documents')), findsNothing);
  });

  testWidgets('only the documents the server allows are offered', (t) async {
    can = {'sales_order': true, 'tax_invoice': false};
    await pump(t);
    expect(find.byKey(const Key('doc-open-so')), findsOneWidget);
    expect(find.byKey(const Key('doc-open-invoice')), findsNothing);
    expect(find.text('RCSO2/26-27/36'), findsWidgets);
  });

  testWidgets('View: the server\'s PDF and name, shown, shared and saved unchanged', (t) async {
    await pump(t);
    await t.tap(find.byKey(const Key('doc-open-so')));
    await t.pumpAndSettle();
    final req = portal.requests.lastWhere((r) => r.action == 'doc_pdf');
    expect(req.query['id'], 7);
    expect(req.query['doc'], 'so');
    expect(find.text('Sales Order'), findsOneWidget);
    expect(find.text('M S SIDDHI FUEL POINT.pdf'), findsOneWidget);
    expect(shown, pdf);
    await t.tap(find.byTooltip('Share'));
    await t.pumpAndSettle();
    expect(shared, 'M S SIDDHI FUEL POINT.pdf');
    expect(sharedBytes, pdf);
    await t.tap(find.byKey(const Key('doc-save')));
    await t.pumpAndSettle();
    expect(saved, 'M S SIDDHI FUEL POINT.pdf');
    expect(find.text('M S SIDDHI FUEL POINT.pdf saved'), findsOneWidget);
  });

  testWidgets('a refusal shows the server\'s words, with Try again', (t) async {
    await pump(t, adapter: portal);   // the plain fake: doc_pdf answers 404 JSON
    await t.tap(find.byKey(const Key('doc-open-invoice')));
    await t.pumpAndSettle();
    expect(portal.requests.lastWhere((r) => r.action == 'doc_pdf').query['doc'], 'invoice');
    expect(find.text('This order has no Tax Invoice.'), findsOneWidget);
    expect(find.byKey(const Key('fake-viewer')), findsNothing);
    final before = portal.count('doc_pdf');
    await t.tap(find.text('Try again'));
    await t.pumpAndSettle();
    expect(portal.count('doc_pdf'), before + 1);
  });

  group('live updates (the web\'s 10 s check)', () {
    late int awaiting, pending;
    (int, Map<String, Object?>) live(FakeRequest r) => switch (r.action) {
          'app_version' => (200, {'ok': true, 'min_app_version': '1.0.0', 'latest': '1.0.0', 'update_url': '', 'message': ''}),
          'check' => (200, {'ok': true, ...tokenJson('1')}),
          'meta' => (200, {
              'ok': true, 'me': {'username': 'rohan_c1', 'kind': 'rohan'}, 'awaiting': {'count': awaiting}, 'counts': {'pending': {'count': pending}},
              'ret': {'can_decide': false, 'awaiting': 0},
            }),
          'list' => (200, {'ok': true, 'orders': [], 'has_more': false, 'offset': 0, 'limit': 30}),
          _ => (200, {'ok': true}),
        };

    testWidgets('badges follow the server; more orders waiting -> the web\'s message; nothing in the background', (t) async {
      awaiting = 1;
      pending = 3;
      portal.handler = live;
      await t.pumpWidget(ProviderScope(
        retry: noRetry,
        overrides: [
          tokenStoreProvider.overrideWithValue(store),
          apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: portal)),
          currentAppVersionProvider.overrideWith((ref) async => '1.0.0'),
        ],
        child: const PortalApp(),
      ));
      await t.pumpAndSettle();
      // Approvals is in "More" (Dashboard and Raw Data come first): its count shows on "More"
      expect((t.widget(find.byKey(const Key('more-badge'))) as Text).data, '1');
      expect(find.byKey(const Key('myorders-badge')), findsOneWidget);   // My Orders = pending orders, as on the web

      awaiting = 3;
      pending = 4;
      final metas = portal.count('meta');
      await t.pump(const Duration(seconds: 10));
      await t.pumpAndSettle();
      expect(portal.count('meta'), greaterThan(metas));
      expect(find.text('2 new orders are waiting for your approval'), findsOneWidget);
      expect((t.widget(find.byKey(const Key('more-badge'))) as Text).data, '3');
      expect((t.widget(find.byKey(const Key('myorders-badge'))) as Text).data, '4');
      await t.tap(find.byKey(const Key('tab-more')));
      await t.pumpAndSettle();
      expect((t.widget(find.byKey(const Key('approvals-badge'))) as Text).data, '3');   // and on Approvals in the list

      // in the background nothing is asked; coming back asks at once
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      final paused = portal.count('meta');
      await t.pump(const Duration(seconds: 35));
      expect(portal.count('meta'), paused);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await t.pumpAndSettle();
      expect(portal.count('meta'), paused + 1);
    });
  });
}

/// doc_pdf answers with the PDF itself, like orders.php.
class _PdfPortal implements HttpClientAdapter {
  _PdfPortal(this.inner, this.pdf);
  final FakePortal inner;
  final List<int> pdf;
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    if (o.queryParameters['action'] == 'doc_pdf') {
      inner.requests.add(FakeRequest(o.method, o.path, o.queryParameters, const {}, o.headers));
      return ResponseBody.fromBytes(pdf, 200, headers: {
        Headers.contentTypeHeader: ['application/pdf'],
        'content-disposition': ['attachment; filename="M S SIDDHI FUEL POINT.pdf"'],
      });
    }
    return inner.fetch(o, s, c);
  }

  @override
  void close({bool force = false}) {}
}
