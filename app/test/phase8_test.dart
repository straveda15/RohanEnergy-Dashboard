import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/admin/bulk_screen.dart';
import 'package:portal/features/admin/correct_order_screen.dart';
import 'package:portal/features/admin/foc_page.dart';
import 'package:portal/features/admin/inventory_page.dart';
import 'package:portal/features/admin/invoice_edit_screen.dart';
import 'package:portal/features/admin/perms_page.dart';
import 'package:portal/features/admin/prices.dart';
import 'package:portal/features/files/file_actions.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/orders/presentation/order_detail_page.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

class FakeSource implements FileSource {
  PickedFile? next;
  @override
  Future<PickedFile?> camera() async => next;
  @override
  Future<PickedFile?> gallery() async => next;
  @override
  Future<PickedFile?> document(List<String> extensions) async => next;
}

/// The fake portal that can also drop the connection for one action.
class FlakyPortal implements HttpClientAdapter {
  FlakyPortal(this.inner);
  final FakePortal inner;
  String? dropOnce;
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final r = await inner.fetch(o, s, c);
    final a = '${o.queryParameters['action']}';
    if (dropOnce == a) {
      dropOnce = null;
      throw DioException.connectionError(requestOptions: o, reason: 'dropped after the server got it');
    }
    return r;
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> cline(
  String item, {
  String qty = '100',
  String foc = '6',
  bool manual = false,
  bool rates = false,
  String rate = '',
  String gst = '',
  String fin = '',
  Map<String, Object?>? save,
}) => {
  'item': item,
  'unit': item.contains('5L') ? 'cartons' : 'EA',
  'per_carton': item.contains('5L') ? 4 : 1,
  'qty': qty,
  'foc': foc,
  'manual': manual,
  'foc_editable': !item.contains('5L'),
  'rate': rate,
  'gst': gst,
  'final': fin,
  'gst0': gst,
  'vol': '2,120',
  'list_rate': rates ? null : '1,652.00',
  'amount': '1,65,200.00',
  'gst_amount': rates ? '25,200.00' : null,
  'foc_note': foc == '0' ? '' : '+ $foc EA FOC (free of cost) = 106 EA',
  'calc_note': 'DLP 1,652.00 × 100 = 1,558.49 after FOC × 106 = 1,65,200.00 (incl. GST)',
  'ctn_note': '',
  'available': '',
  'over_error': '',
  'min_error': '',
  'save': save ?? {'item': item, 'ea': int.tryParse(qty) ?? 0, 'foc': int.tryParse(foc) ?? 0},
};

void main() {
  late FakePortal portal;
  late FlakyPortal flaky;
  late MemoryTokenStore store;
  late FakeSource source;
  late (int, Map<String, Object?>) Function(FakeRequest) extra;
  late bool rates;
  late Map<String, Object?> perms;

  Map<String, Object?> quote(FakeRequest r) {
    final items = (r.body['items'] as List?)?.cast<Map>();
    final lines = items == null
        ? [cline('HP DEF - 1X20L', rates: rates, rate: rates ? '1400' : '', gst: rates ? '18' : '', fin: rates ? '1652' : ''), cline('HP DEF - 1X5L', qty: '15', foc: '0', rates: rates)]
        : [
            for (final i in items)
              cline(
                '${i['item']}',
                qty: '${i['qty']}',
                foc: i['foc'] == null ? (i['qty'] == '200' ? '14' : '6') : '${i['foc']}',
                manual: i['foc'] != null,
                rates: rates,
                rate: i['sync'] == 'final' ? '1400.42' : '${i['rate'] ?? (rates ? '1400' : '')}',
                gst: '${i['gst'] ?? (rates ? '18' : '')}',
                fin: i['sync'] == 'rate' ? '1653.18' : '${i['final'] ?? (rates ? '1652' : '')}',
              ),
          ];
    final bad = items != null && items.any((i) => i['qty'] == '');
    return {
      'ok': true,
      'quote': {
        'mode': 'correct',
        'rates': rates,
        'stock_on': false,
        'order': {'id': 7, 'ref': 'RE-ORD-000007', 'zone': 'Central Zone', 'doc_type': rates ? 'invoice' : 'so', 'order_date': '2026-12-04', 'remarks': 'please', 'updated_at': '2026-12-04 10:00:00'},
        'sap_code': '${r.body['sap_code'] ?? '41000048'}',
        'outlet': {'sap_code': '41000048', 'outlet': 'M/S IBRAHIM', 'zone': 'Central Zone', 'ro': 'BHOPAL RET RO'},
        'sap_error': null,
        'lines': lines,
        'totals': {'ea': '166 EA', 'foc': '6', 'vol': '2,420 L', 'amount': '1,91,600.00', 'gst': rates ? '29,227.12' : null},
        'free_items': ['TATA MOTORS HP GENUINE DEF 20L'],
        'errors': bad ? {'item_0': 'Enter a quantity greater than 0'} : {},
        'can_save': !bad,
        'banner': rates ? 'This order was placed by HPCL and is waiting for your confirmation.' : 'This order is waiting for approval.',
      },
    };
  }

  Map<String, Object?> order({bool correct = true, bool editInvoice = false, bool decide = true}) => {
    'id': 7,
    'ref': 'RE-ORD-000007',
    'status': editInvoice ? 'approved' : 'pending',
    'doc_type': 'so',
    'delivery_stage': editInvoice ? 'transit' : '',
    'items': [],
    'tax_inv': editInvoice,
    'invoice_mode': 'auto',
    'invoice_edits': editInvoice ? {'irn': 'X'} : null,
    'invoice_no': 'RETI/26-27/9',
    'voucher_no': 'SO/1',
    'can': {'correct': correct, 'decide': decide && !editInvoice, 'edit_invoice': editInvoice, 'sales_order': editInvoice, 'tax_invoice': editInvoice},
    'can_decide': decide && !editInvoice,
    'events': [],
    'approvers_label': 'HPCL Zone Officer',
    'updated_at': '2026-12-04 10:00:00',
    'figures': {
      'priced': true,
      'items': {
        'lines': [
          {
            'item': 'HP DEF - 1X20L',
            'qty': '106',
            'vol': '2,120',
            'rate': '1,652.00*',
            'gst': '18%',
            'amount': '1,65,200.00',
            'foc_note': '100 ordered + 6 EA FOC (free of cost)',
            'calc_note': 'DLP 1,652.00 × 100 = 1,558.49 after FOC × 106 = 1,65,200.00 (incl. GST)',
          },
        ],
        'total': {'qty': '106', 'vol': '2,120', 'amount': '1,65,200.00'},
        'note': '* Current list price set by Rohan Energy.',
      },
      'review': editInvoice
          ? null
          : {
              'lines': [
                {'item': 'HP DEF - 1X20L', 'ordered': '100', 'foc': '6', 'total': '106', 'vol': '2,120', 'rate_after_foc': '1,558.49*', 'gst': '18%', 'amount': '1,65,200.00', 'calc_note': ''},
              ],
              'total': {'total': '106', 'vol': '2,120', 'amount': '1,65,200.00'},
              'notes': ['To change the FOC of a line, use Edit order & rates — it has a FOC column.'],
            },
    },
  };

  Map<String, Object?> meta() => {
    'ok': true,
    'me': {'username': 'superadmin', 'kind': 'admin', 'zones': []},
    'min_order': {'ea': 20, 'ctn': 15, 'by': 'Super Admin', 'at': '2026-12-01 10:00:00', 'ctn_by': '', 'ctn_at': null, 'max': 100000},
    'stock': [
      {'pid': 0, 'item': 'HP DEF - 1X20L', 'ea': 80, 'total': 100, 'used': 20, 'by': 'Super Admin', 'at': '2026-12-01 10:00:00'},
      {'pid': 3, 'item': 'HP DEF - 1X5L', 'ea': null, 'total': null, 'used': 0},
    ],
    'stock_enabled': true,
    'brands': {
      'hp': {'name': 'HP DEF', 'same_party': true},
      'tata': {'name': 'TATA MOTORS', 'same_party': false},
    },
    'products': [
      {'pid': 0, 'name': 'HP DEF - 1X20L', 'brand': 'hp'},
      {'pid': 3, 'name': 'HP DEF - 1X5L', 'brand': 'hp'},
    ],
    'perms': perms,
    'app_caps': {'set_prices': true, 'bulk': true},
    'foc_edit': true,
  };

  (int, Map<String, Object?>) server(FakeRequest r) {
    final x = extra(r);
    if (x.$1 != 0) return x;
    return switch (r.action) {
      'quote' => (200, quote(r)),
      'save' => (
        200,
        {
          'ok': true,
          'order': {'id': 7, 'ref': 'RE-ORD-000007', 'status': 'pending'},
        },
      ),
      'get' => (200, {'ok': true, 'order': order()}),
      'meta' => (200, meta()),
      'invoice_form' => (
        200,
        {
          'ok': true,
          'form': {
            'id': 7,
            'title': 'Edit Tax Invoice RETI/26-27/9',
            'note': 'Change what is printed on the invoice.',
            'edited': true,
            'groups': [
              {
                'title': 'e-Invoice',
                'fields': [
                  {'key': 'irn', 'label': 'IRN', 'type': 'text', 'value': 'X'},
                  {'key': 'ack_date', 'label': 'Ack Date', 'type': 'date', 'value': '2026-12-01'},
                ],
              },
              {
                'title': 'Buyer (bill to)',
                'fields': [
                  {'key': 'buyer_gstin', 'label': 'GSTIN', 'type': 'gstin', 'value': ''},
                ],
              },
            ],
            'items': [
              {'item': 'HP DEF - 1X20L', 'label': 'HP DEF - 1X20L — 106 EA', 'rate': '1400', 'gst': '18'},
            ],
          },
        },
      ),
      'prices_form' => (
        200,
        {
          'ok': true,
          'hpcl_may_edit': false,
          'last': {'by': 'Rohan Central 1', 'at': '2026-11-04 13:39:46'},
          'prices': [
            {'pid': 0, 'item': 'HP DEF - 1X20L', 'dlp': '1652', 'gst': '18', 'per_can': null},
            {'pid': 3, 'item': 'HP DEF - 1X5L', 'dlp': '440', 'gst': '18', 'per_can': 'per can · 1 carton = 4 cans'},
          ],
        },
      ),
      'min_hint' => (
        200,
        {
          'ok': true,
          'ea': {'hint': r.query['ea'] == 'x' ? 'No minimum set' : '${r.query['ea']}0 litres', 'error': null, 'value': int.tryParse('${r.query['ea']}') ?? 0},
          'ctn': {'hint': 'No minimum set', 'error': '${r.query['ctn']}' == '100001' ? 'Enter a whole number between 0 and 1,00,000.' : null, 'value': int.tryParse('${r.query['ctn']}') ?? 0},
        },
      ),
      'set_min_order' => (
        200,
        {
          'ok': true,
          'min_order': {'ea': r.body['min_ea'] ?? 20, 'ctn': r.body['min_ctn'] ?? 15},
        },
      ),
      'foc_page' => (
        200,
        {
          'ok': true,
          'cards': [focCard()],
        },
      ),
      'foc_view' => (200, {'ok': true, 'foc': focCard(rows: (r.body['rows'] as List).cast<Map>())}),
      'bulk' =>
        r.body['mode'] == 'preview'
            ? (
                200,
                {
                  'ok': true,
                  'mode': 'preview',
                  'errors': [
                    {'row': 4, 'sap_code': '', 'name': 'X', 'error': 'SAP code is missing or not valid.'},
                  ],
                  'created': 0,
                  'submitted': 0,
                  'min': 20,
                  'orders': [
                    {
                      'rows': [2, 3],
                      'sap_code': '41000048',
                      'outlet': 'M/S IBRAHIM',
                      'date': '2026-12-04',
                      'items_text': ['HP DEF - 1X20L × 106', 'HP DEF - 1X5L × 60 (15 cartons)'],
                      'qty_text': '166',
                      'vol_text': '2,420',
                      'notes_text': [
                        {'text': 'Includes 6 FOC', 'warn': false},
                      ],
                      'below_min': false,
                    },
                  ],
                  'sum': {'orders': 1, 'ea': '166', 'vol': '2,420', 'small': 0},
                  'rows': [
                    {'row': 2},
                    {'row': 3},
                    {'row': 4},
                  ],
                },
              )
            : (
                200,
                {
                  'ok': true,
                  'mode': r.body['mode'],
                  'errors': [],
                  'created': 1,
                  'submitted': 0,
                  'min': 20,
                  'sum': {'orders': 1, 'ea': '166', 'vol': '2,420', 'small': 0},
                  'orders': [
                    {
                      'id': 77,
                      'ref': 'RE-ORD-000077',
                      'status': 'draft',
                      'rows': [2, 3],
                      'sap_code': '41000048',
                      'outlet': 'M/S IBRAHIM',
                      'date': '2026-12-04',
                      'items_text': ['HP DEF - 1X20L × 106'],
                      'qty_text': '166',
                      'vol_text': '2,420',
                      'notes_text': [],
                    },
                  ],
                },
              ),
      _ => (200, {'ok': true}),
    };
  }

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    flaky = FlakyPortal(portal);
    source = FakeSource();
    extra = (_) => (0, {});
    rates = false;
    perms = {
      'hpcl_edit_rates': false,
      'auto_invoice': true,
      'hpcl_receipt': true,
      'payment_step': true,
      'hpcl_tax_invoice': true,
      'ret_rohan_admin': true,
      'ret_rohan_zone': false,
      'ret_rohan_regional': false,
      'ret_hpcl_admin': false,
      'ret_hpcl_zone': false,
      'ret_hpcl_regional': false,
      'by': '',
      'at': null,
    };
  });

  List<Override> overrides() => [
    tokenStoreProvider.overrideWithValue(store),
    apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: flaky)),
    fileSourceProvider.overrideWithValue(source),
    fileActionsProvider.overrideWithValue(FileActions(share: (b, name, mime, _) async {}, save: (b, name, mime) async => true)),
  ];

  Future<GoRouter> pump(WidgetTester t, String start, {Widget? home}) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final router = GoRouter(
      initialLocation: start,
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(body: home ?? const SizedBox()),
        ),
        GoRoute(
          path: '/order/:id',
          builder: (_, st) => OrderDetailPage(id: int.parse(st.pathParameters['id']!)),
          routes: [
            GoRoute(
              path: 'correct',
              builder: (_, st) => CorrectOrderScreen(id: int.parse(st.pathParameters['id']!)),
            ),
            GoRoute(
              path: 'invoice',
              builder: (_, st) => InvoiceEditScreen(id: int.parse(st.pathParameters['id']!)),
            ),
          ],
        ),
        GoRoute(path: '/prices', builder: (_, _) => const PricesScreen()),
        GoRoute(path: '/bulk', builder: (_, _) => const BulkScreen()),
        GoRoute(
          path: '/changelog/:area',
          builder: (_, st) => Scaffold(body: Text('log ${st.pathParameters['area']}')),
        ),
      ],
    );
    await t.pumpWidget(
      ProviderScope(
        retry: noRetry,
        overrides: overrides(),
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await t.pumpAndSettle();
    return router;
  }

  Future<void> settle(WidgetTester t) async {
    await t.pump(const Duration(milliseconds: 400));
    await t.pumpAndSettle();
  }

  group('Edit order & rates (the Super Admin\'s corrections)', () {
    testWidgets('FOC mode: the server works the form out; a typed FOC is sent as typed, otherwise it follows the FOC list; Save sends what the server said', (t) async {
      final router = await pump(t, '/order/7');
      expect(find.text('1,558.49*'), findsOneWidget); // the review's rate after FOC, from the server
      expect(find.text('100 ordered + 6 EA FOC (free of cost)'), findsOneWidget);
      await t.tap(find.byKey(const Key('act-correct')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('correct-banner')), findsOneWidget);
      expect(find.text('1,65,200.00'), findsWidgets);
      expect(portal.requests.lastWhere((r) => r.action == 'quote').body['open'], true);
      await t.enterText(find.byKey(const Key('correct-qty-HP DEF - 1X20L')), '200');
      await settle(t);
      var sent = (portal.requests.lastWhere((r) => r.action == 'quote').body['items'] as List).cast<Map>();
      expect(sent.first['qty'], '200');
      expect(sent.first['foc'], isNull); // follows the FOC list
      expect(find.text('14'), findsOneWidget); // the FOC box shows the server's FOC
      await t.enterText(find.byKey(const Key('correct-foc-HP DEF - 1X20L')), '9');
      await settle(t);
      sent = (portal.requests.lastWhere((r) => r.action == 'quote').body['items'] as List).cast<Map>();
      expect(sent.first['foc'], '9');
      await t.tap(find.byKey(const Key('correct-save')));
      await t.pumpAndSettle();
      final save = portal.requests.lastWhere((r) => r.action == 'save').body;
      expect(save['id'], 7);
      expect(save['submit'], false);
      expect((save['items'] as List).first, {'item': 'HP DEF - 1X20L', 'ea': 200, 'foc': 9});
      expect(save['date'], '2026-12-04');
      expect(find.text('Order RE-ORD-000007 updated'), findsOneWidget);
      expect(router.state.matchedLocation, '/order/7');
    });

    testWidgets('rate mode: the final rate typed -> the server works out the rate before GST; the form\'s checks stop Save', (t) async {
      rates = true;
      await pump(t, '/order/7/correct');
      expect(find.textContaining('placed by HPCL'), findsOneWidget);
      await t.enterText(find.byKey(const Key('correct-final-HP DEF - 1X20L')), '1652.5');
      await settle(t);
      final sent = (portal.requests.lastWhere((r) => r.action == 'quote').body['items'] as List).cast<Map>().first;
      expect(sent['sync'], 'final');
      expect(sent['final'], '1652.5');
      expect(find.text('1400.42'), findsOneWidget); // the rate box filled from the server's answer
      await t.enterText(find.byKey(const Key('correct-qty-HP DEF - 1X20L')), '');
      await settle(t);
      await t.tap(find.byKey(const Key('correct-save')));
      await t.pumpAndSettle();
      expect(find.text('Enter a quantity greater than 0'), findsOneWidget);
      expect(portal.count('save'), 0);
    });
  });

  group('Tax Invoice corrections', () {
    testWidgets('the form shows the values; Save sends every field as shown; the server\'s field errors are listed; Put back sends no corrections', (t) async {
      extra = (r) => r.action == 'get' ? (200, {'ok': true, 'order': order(editInvoice: true)}) : (0, {});
      await pump(t, '/order/7');
      expect(find.byKey(const Key('invoice-edited')), findsOneWidget);
      await t.tap(find.byKey(const Key('doc-edit-invoice')));
      await t.pumpAndSettle();
      expect(find.text('Edit Tax Invoice RETI/26-27/9'), findsOneWidget);
      expect(find.text('1 Dec 2026'), findsOneWidget);
      await t.enterText(find.byKey(const Key('ie-irn')), 'IRN-2');
      await t.enterText(find.byKey(const Key('ie-rate-0')), '1399');
      extra = (r) => r.action == 'edit_invoice' && r.body['form'] != null
          ? (
              422,
              {
                'ok': false,
                'error': 'Please correct the highlighted fields.',
                'fields': {'rate:HP DEF - 1X20L': 'Enter a rate between 0.01 and 1,00,000.'},
              },
            )
          : (r.action == 'get' ? (200, {'ok': true, 'order': order(editInvoice: true)}) : (0, {}));
      await t.tap(find.byKey(const Key('ie-save')));
      await t.pumpAndSettle();
      final b = portal.requests.lastWhere((r) => r.action == 'edit_invoice').body;
      expect((b['form'] as Map)['fields'], {'irn': 'IRN-2', 'ack_date': '2026-12-01', 'buyer_gstin': ''});
      expect((b['form'] as Map)['items'], {
        'HP DEF - 1X20L': {'rate': '1399', 'gst': '18'},
      });
      expect(find.text('HP DEF - 1X20L rate: Enter a rate between 0.01 and 1,00,000.'), findsOneWidget);
      extra = (r) => r.action == 'get' ? (200, {'ok': true, 'order': order(editInvoice: true)}) : (0, {});
      await t.tap(find.byKey(const Key('ie-reset')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('confirm-ok')));
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'edit_invoice').body['edits'], <String, Object?>{});
      expect(find.text('Tax Invoice saved'), findsOneWidget);
    });
  });

  group('Set prices, Inventory', () {
    testWidgets('Set prices: the DLP and GST % shown; Save sends them (what is not a number goes empty, as in the web\'s number box); field errors under the boxes', (t) async {
      await pump(t, '/prices');
      expect(find.text('1652'), findsOneWidget);
      await t.enterText(find.byKey(const Key('price-dlp-HP DEF - 1X20L')), '1700');
      await t.enterText(find.byKey(const Key('price-dlp-HP DEF - 1X5L')), '4,40');
      extra = (r) => r.action == 'set_prices'
          ? (
              422,
              {
                'ok': false,
                'error': 'Please correct the highlighted prices.',
                'fields': {'rate_3': 'Price is required.'},
              },
            )
          : (0, {});
      await t.tap(find.byKey(const Key('prices-save')));
      await t.pumpAndSettle();
      final sent = (portal.requests.lastWhere((r) => r.action == 'set_prices').body['prices'] as List).cast<Map>();
      expect(sent, [
        {'item': 'HP DEF - 1X20L', 'dlp': '1700', 'gst': '18'},
        {'item': 'HP DEF - 1X5L', 'dlp': '', 'gst': '18'},
      ]);
      expect(find.text('Price is required.'), findsOneWidget);
    });

    testWidgets('Inventory: the minimum hints come from the server; Save checks with it first; stock and SKUs', (t) async {
      await pump(t, '/', home: const InventoryPage());
      await settle(t); // the hints are asked for after a short pause, as the user types
      expect(find.text('200 litres'), findsOneWidget);
      expect(find.text('Last changed by Super Admin on 1 Dec 2026, 10:00'), findsWidgets);
      await t.enterText(find.byKey(const Key('min-ctn')), '100001');
      await settle(t);
      await t.tap(find.byKey(const Key('min-save-ctn')));
      await t.pumpAndSettle();
      expect(find.text('Enter a whole number between 0 and 1,00,000.'), findsOneWidget);
      expect(portal.count('set_min_order'), 0);
      await t.enterText(find.byKey(const Key('min-ea')), '30');
      await settle(t);
      await t.tap(find.byKey(const Key('min-save-ea')));
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'set_min_order').body['min_ea'], 30);
      expect(find.text('Minimum order set to 30 EA'), findsOneWidget);
      expect(find.text('100 EA set on 1 Dec 2026, 10:00 − 20 EA approved since'), findsOneWidget);
      await t.enterText(find.byKey(const Key('stock-HP DEF - 1X5L')), '400');
      await t.tap(find.byKey(const Key('stock-save')));
      await t.pumpAndSettle();
      final st = portal.requests.lastWhere((r) => r.action == 'set_stock').body;
      expect(st['enabled'], true);
      expect(st['stock'], [
        {'item': 'HP DEF - 1X20L', 'ea': '80'},
        {'item': 'HP DEF - 1X5L', 'ea': '400'},
      ]);
      await t.tap(find.byKey(const Key('sku-add')));
      await t.pumpAndSettle();
      expect(find.text('Enter the SKU name.'), findsOneWidget);
      await t.tap(find.byKey(const Key('sku-delete-HP DEF - 1X5L')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('confirm-ok')));
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'delete_product').body['pid'], 3);
    });
  });

  group('FOC page and Permissions', () {
    testWidgets('FOC: the figures are the server\'s; typing asks for them; Save sends what the server says (or marks the cells to fix)', (t) async {
      await pump(t, '/', home: const FocPage());
      expect(find.text('FOC %: 6.00%'), findsOneWidget);
      await t.tap(find.byKey(const Key('foc-edit')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('foc-row-add')));
      await settle(t);
      final rows = (portal.requests.lastWhere((r) => r.action == 'foc_view').body['rows'] as List).cast<Map>();
      expect(rows.last, {'p': '', 'f': ''});
      await t.enterText(find.byKey(const Key('foc-p-1-0')), '100');
      await settle(t);
      await t.tap(find.byKey(const Key('foc-save')));
      await t.pumpAndSettle();
      expect(find.text('Please fix the highlighted cells (hover a cell for the reason).'), findsOneWidget);
      expect(find.text('This Purchase Qty is already in the list.'), findsOneWidget);
      expect(portal.count('save_foc_list'), 0);
      await t.enterText(find.byKey(const Key('foc-p-1-1')), '200');
      await settle(t);
      await t.tap(find.byKey(const Key('foc-save')));
      await t.pumpAndSettle();
      final save = portal.requests.lastWhere((r) => r.action == 'save_foc_list').body;
      expect(save['rows'], [
        {'purchase': 100, 'free': 6},
        {'purchase': 200, 'free': 0},
      ]);
      expect(find.text('FOC list saved'), findsOneWidget);
    });

    testWidgets('Permissions: the web\'s words for on / off; Save sends every switch', (t) async {
      await pump(t, '/', home: const PermsPage());
      expect(find.textContaining('Only Rohan Energy officers set the product prices'), findsOneWidget);
      await t.tap(find.byKey(const Key('perm-hpcl_edit_rates')));
      await t.pumpAndSettle();
      expect(find.textContaining('HPCL officers get the “₹ Set prices & GST %” button'), findsOneWidget);
      await t.tap(find.byKey(const Key('perm-ret_rohan_admin')));
      await t.pumpAndSettle();
      expect(find.text('⚠ Nobody is ticked: returns can be requested but nobody can approve them.'), findsOneWidget);
      await t.tap(find.byKey(const Key('perms-save')));
      await t.pumpAndSettle();
      final p = portal.requests.lastWhere((r) => r.action == 'set_perms').body['perms'] as Map;
      expect(p.length, 17);
      expect(p['hpcl_edit_rates'], true);
      expect(p['ret_rohan_admin'], false);
      expect(find.text('Permissions saved'), findsOneWidget);
    });
  });

  group('Bulk order', () {
    testWidgets('the file goes to the server; its preview; Create sends the rows it read with a client_ref, the same one again after a dropped connection', (t) async {
      source.next = PickedFile('bulk.xlsx', Uint8List.fromList([1, 2, 3]));
      await pump(t, '/bulk');
      await t.tap(find.byKey(const Key('bulk-choose')));
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'bulk').body['file_name'], 'bulk.xlsx');
      expect(find.text('HP DEF - 1X5L × 60 (15 cartons)'), findsOneWidget);
      expect(find.text('1 row not created'), findsOneWidget);
      flaky.dropOnce = 'bulk';
      await t.tap(find.byKey(const Key('bulk-drafts')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('bulk-message')), findsOneWidget);
      final first = portal.requests.lastWhere((r) => r.action == 'bulk').body;
      expect(first['rows'], [
        {'row': 2},
        {'row': 3},
        {'row': 4},
      ]);
      expect(first['mode'], 'draft');
      await t.tap(find.byKey(const Key('bulk-drafts')));
      await t.pumpAndSettle();
      final second = portal.requests.lastWhere((r) => r.action == 'bulk').body;
      expect(second['client_ref'], first['client_ref']);
      expect(find.text('1 order created'), findsOneWidget);
      expect(find.text('RE-ORD-000077'), findsOneWidget);
    });
  });
}

Map<String, Object?> focCard({List<Map>? rows}) {
  final rs =
      rows ??
      [
        {'p': '100', 'f': '6'},
      ];
  final dup = rs.where((r) => r['p'] == '100').length > 1;
  final cells = {
    '100': ['6.00%', '1,558', '77.92', '1,65,200', '106'],
    '200': ['0.00%', '1,652', '82.60', '3,30,400', '200'],
  };
  return {
    'pid': 0,
    'name': 'HP DEF - 1X20L',
    'brand': 'HP DEF',
    'litres': 20,
    'draft': {'mrp_type': 'MRP', 'mrp': '1790', 'gst': '18', 'dlp': '1652'},
    'mrp': '1,790.00',
    'dlp': '1,652.00',
    'gst': '18%',
    'rows': [
      for (final r in rs)
        {
          'p': r['p'],
          'f': r['f'],
          'cells': cells[r['p']] ?? ['—', '—', '—', '—', '—'],
        },
    ],
    'save_rows': [
      for (final r in rs)
        if (r['p'] != '' || r['f'] != '') {'p': r['p'], 'f': r['f']},
    ],
    'errors': dup ? {'p1': 'This Purchase Qty is already in the list.'} : <String, Object?>{},
    'error': dup ? 'Please fix the highlighted cells (hover a cell for the reason).' : null,
    'save': dup
        ? null
        : {
            'pid': 0,
            'gst': '18',
            'dlp': '1652',
            'mrp': '1790',
            'mrp_type': 'MRP',
            'rows': [
              for (final r in rs) {'purchase': int.tryParse('${r['p']}') ?? 0, 'free': int.tryParse('${r['f']}') ?? 0},
            ],
          },
  };
}
