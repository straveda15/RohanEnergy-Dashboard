import 'dart:convert';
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
import 'package:portal/core/util/json.dart';
import 'package:portal/features/dash/dash_exports.dart';
import 'package:portal/features/dash/dash_page.dart';
import 'package:portal/features/files/file_actions.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/mis/mis_page.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

// Made-up figures only (no client data): the shapes are api.php dash_view / raw_view / outlet_dive and mis.php get / read_upload.

class FakeSource implements FileSource {
  PickedFile? next;
  @override
  Future<PickedFile?> camera() async => next;
  @override
  Future<PickedFile?> gallery() async => next;
  @override
  Future<PickedFile?> document(List<String> extensions) async => next;
}

class BytesPortal implements HttpClientAdapter {
  BytesPortal(this.inner);
  final FakePortal inner;
  Map<String, (List<int>, String, String)> files = {};
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final f = files['${o.queryParameters['action']}'];
    if (f != null) {
      inner.requests.add(FakeRequest(o.method, o.path, o.queryParameters, const {}, o.headers));
      return ResponseBody.fromBytes(f.$1, 200, headers: {Headers.contentTypeHeader: [f.$2], 'content-disposition': ['attachment; filename="${f.$3}"']});
    }
    return inner.fetch(o, s, c);
  }

  @override
  void close({bool force = false}) {}
}

Map<String, Object?> opt(String v, [String? l]) => {'value': v, 'label': l ?? v};

Map<String, Object?> dashView(Map f) => {
      'ok': true,
      'filters': {
        'months': [opt('2026-12', 'December 2026'), opt('2026-11', 'November 2026')],
        'zones': [opt('Zone A')], 'states': [opt('State One'), opt('State Two')], 'ros': [opt('RO NORTH'), opt('RO SOUTH')],
        'items': [opt('ITEM X', 'Item X'), opt('ITEM Y', 'Item Y')], 'order_status': [], 'payment_status': [],
        'selected': {'m': f['m'] ?? [], 'z': [], 's': [], 'r': [], 'i': [], 'os': [], 'ps': [], 'q': f['q'] ?? ''},
      },
      'active_month': '', 'month_label': '— All months',
      'metrics': [
        {'key': 'mtd', 'report': 'mtd', 'arg': null, 'tone': 'bl', 'label': 'MTD Volume', 'badge': {'text': '▲ 12%', 'dir': 1}, 'value': '12.3 KL', 'sub': '12,300 litres', 'vs': 'vs 11.0 KL'},
        {'key': 'hp', 'report': 'item', 'arg': 'ITEM X', 'tone': 'gr', 'label': 'Item X', 'badge': null, 'value': '8.0 KL', 'sub': '65% of total', 'vs': null},
        {'key': 'pending', 'report': 'pending', 'arg': null, 'tone': '#d97706', 'label': 'Orders pending approval', 'badge': null, 'value': '3', 'sub': '1.2 KL • live', 'vs': null},
      ],
      'targets': [{'scope': 'Zone A', 'pct': 64, 'color': '#d97706', 'text': '64% (6.4 KL / 10.0 KL)'}],
      'mom': {'count': 2, 'latest': '2026-12', 'previous': '2026-11', 'alerts': [
        {'state': 'State One', 'pct': -20, 'dir': -1, 'prev': '5.0 KL', 'cur': '4.0 KL', 'change': '-20%'},
        {'state': 'State Two', 'pct': 50, 'dir': 1, 'prev': '2.0 KL', 'cur': '3.0 KL', 'change': '+50%'},
      ]},
      'charts': {
        'cumulative': {'labels': ['12-01', '12-02', '12-03'], 'series': [{'label': 'State One', 'color': '#3b82f6', 'data': [100, 300, 600]}, {'label': 'State Two', 'color': '#10b981', 'data': [0, 200, 200]}]},
        'state': {'labels': ['State One', 'State Two'], 'data': [600, 200], 'colors': ['#3b82f6', '#10b981']},
        'product': {'labels': ['Item X', 'Item Y'], 'data': [500, 300], 'colors': ['#1a56db', '#d97706'], 'tips': ['Item X: 0.5 KL (500L)', 'Item Y: 0.3 KL (300L)']},
        'product_daily': {'labels': ['12-01', '12-02'], 'series': [{'label': 'Item X', 'color': '#1a56db', 'data': [100, 400]}, {'label': 'Item Y', 'color': '#d97706', 'data': [0, 300]}]},
        'ro': {'labels': ['NORTH', 'SOUTH'], 'names': ['RO NORTH', 'RO SOUTH'], 'data': [500, 300]},
        'trend': {'labels': ['12-01', '12-02'], 'data': [100, 700]},
      },
      'heatmap': {'months': [opt('2026-11', 'November 2026'), opt('2026-12', 'December 2026')], 'rows': [
        {'state': 'State One', 'cells': [{'v': 0, 'text': '—', 'bg': '#f9fafb', 'fg': '#374151', 'title': 'State One November 2026: 0L'}, {'v': 600, 'text': '0.6 KL', 'bg': '#1e3a8a', 'fg': '#fff', 'title': 'x'}], 'total': '0.6 KL'},
      ]},
      'top': {'count_text': 'Top 2 of 2 outlets', 'rows': [
        {'rank': 1, 'outlet': 'OUTLET ONE', 'state': 'State One', 'state_class': 'bMP', 'color': '#d97706', 'district': 'D1', 'ro': 'RO NORTH', 'sales_area': 'SA 1', 'ea': '30', 'vol': '600'},
        {'rank': 2, 'outlet': 'OUTLET TWO', 'state': 'State Two', 'state_class': 'bUP', 'color': '#7c3aed', 'district': 'D2', 'ro': 'RO SOUTH', 'sales_area': 'SA 2', 'ea': '10', 'vol': '200'},
      ]},
      'raw_count': 2, 'raw_count_text': '— 2 records', 'orders': null, 'sig': 'sig1', 'rev': 1,
    };

Map<String, Object?> rawView(FakeRequest r) => {
      'ok': true,
      'cols': [{'key': 'date', 'label': 'Date'}, {'key': 'outlet', 'label': 'Outlet'}, {'key': 'state', 'label': 'State'}, {'key': 'vol', 'label': 'Vol (L)'}],
      'sort': r.query['sort'] ?? 'date', 'dir': int.parse('${r.query['dir'] ?? -1}'),
      'rows': [
        {'outlet': 'OUTLET ONE', 'state_class': 'bMP', 'cells': ['2026-12-02', 'OUTLET ONE', 'State One', '600']},
        {'outlet': 'OUTLET TWO', 'state_class': 'bUP', 'cells': ['2026-12-01', 'OUTLET TWO', 'State Two', '200']},
      ],
      'count': 400, 'count_text': '400 records', 'shown': 2, 'more_text': r.query['limit'] == '300' ? 'Showing 300 of 400 rows' : null, 'month_label': '— All months', 'q': '',
    };

Map<String, Object?> misRow(int id, {String o = 'OUTLET ONE', num e = 10}) => {
      'id': id, 'd': '2026-12-0${id % 9 + 1}', 't': 'HPCL Retail Outlet', 'o': o, 's': '4100000$id', 'l': 'LOC', 'di': 'D1', 'st': 'State One', 'sa': 'SA 1', 'ro': 'RO NORTH',
      'z': 'Zone A', 'i': 'ITEM X ', 'e': e, 'v': e * 20, 'src': id == 1 ? 'order' : 'manual', 'ver': 3,
    };

void main() {
  late FakePortal portal;
  late BytesPortal bytes;
  late MemoryTokenStore store;
  late FakeSource source;
  late bool misEdit;
  String? savedFile;
  var autoSave = false;

  // the Executive Summary as data (made-up figures; every target tone)
  const execParts = {
    'title': 'HPCL DEF Sales — Executive Summary', 'sub': 'All Months • Generated 1 December 2026 • Rohan Energy', 'brand': 'HPCL',
    'kpis': [{'label': 'Total Volume', 'value': '12.3 KL'}, {'label': 'HP DEF 1x20L', 'value': '10.0 KL'}, {'label': 'TM DEF 20L', 'value': '2.3 KL'}, {'label': 'Active Outlets', 'value': '7'}],
    'targets': [
      {'scope': 'Zone A', 'target': '10,000', 'actual': '9,500', 'pct': '95%', 'tone': 'green'},
      {'scope': 'State One', 'target': '10,000', 'actual': '7,000', 'pct': '70%', 'tone': 'orange'},
      {'scope': 'RO NORTH', 'target': '10,000', 'actual': '1,000', 'pct': '10%', 'tone': 'red'},
    ],
    'zones': [{'name': 'Zone A', 'vol': '12,300', 'share': '100%'}],
    'states': [{'name': 'State One', 'vol': '8,000', 'share': '65%'}, {'name': 'State Two', 'vol': '4,300', 'share': '35%'}],
    'top': [{'rank': 1, 'outlet': 'OUTLET ONE', 'state': 'State One', 'ro': 'RO NORTH', 'vol': '5,000'}],
    'footer': 'HPCL DEF Dashboard — Rohan Energy • Confidential',
  };

  (int, Map<String, Object?>) server(FakeRequest r) => switch (r.action) {
        'dash_view' => (200, dashView(jsonDecode('${r.query['f']}') as Map)),
        'dash_sig' => (200, {'ok': true, 'sig': 'sig1'}),
        'exec_html' => (200, {'ok': true, 'title': 'HPCL DEF Executive Summary', 'html': '<html></html>', 'parts': execParts}),
        'raw_view' => (200, rawView(r)),
        'outlet_dive' => (200, {
            'ok': true, 'found': true, 'title': '${r.query['name']}', 'meta': 'D1 • State One • RO NORTH • Zone A • SAP: 41000001',
            'cards': [{'label': 'Total Volume', 'value': '0.6 KL', 'color': '#1a56db'}, {'label': 'Total EA', 'value': '30', 'color': '#059669'}, {'label': 'Transactions', 'value': '2', 'color': '#7c3aed'}],
            'months': [{'label': 'December 2026', 'value': '0.6 KL', 'pct': 100}],
            'cols': ['Date', 'Item', 'EA', 'Volume (L)', 'Order Status', 'Invoice No.', 'Payment Status'],
            'rows': [['2026-12-02', 'ITEM X', '20', '400', 'Delivered', 'INV1', '---']],
          }),
        'get' => (200, {
            'ok': true, 'rev': 5, 'can_edit': misEdit, 'is_admin': misEdit, 'today': '2026-12-09', 'title': 'MIS MTD December 2026',
            'rows': r.query['pivots'] == '1' ? [] : [misRow(1), misRow(2, o: 'OUTLET TWO', e: 5)], 'total': 2, 'page': 1, 'pages': 1, 'per': 100,
            'sum': {'ea': 15, 'litres': 300}, 'months': [{'m': '2026-12', 'n': 2, 'lt': 300}], 'zones': ['Zone A'], 'states': ['State One'], 'warn': null,
            'last': {'by': 'someone', 'at': '2026-12-07 16:11:45'}, 'lists': {'t': ['HPCL Retail Outlet', 'Bazaar'], 'z': ['Zone A'], 'st': ['State One'], 'ro': ['RO NORTH'], 'sa': ['SA 1']},
            if (r.query['pivots'] == '1')
              'pivots': {
                '3': {'months': [11, 12], 'rows': [{'k': 'row', 'l': ['Zone A', 'RO NORTH'], 'c': {'11': null, '12': 300}, 't': 300}, {'k': 'sub', 'l': ['Zone A Total'], 'c': {'11': null, '12': 300}, 't': 300}, {'k': 'grand', 'l': [], 'c': {'11': null, '12': 300}, 't': 300}]},
                '4': {'months': [12], 'rows': [{'k': 'grand', 'l': [], 'c': {'12': 300}, 't': 300}]},
                '5': {'months': [], 'rows': []},
                '6': {'months': [12], 'rows': [{'k': 'grand', 'l': [], 'c': {'12': 300}, 't': 300}]},
              },
          }),
        'save_row' => (200, {'ok': true, 'rev': 6, 'row': {...misRow((r.body['id'] as num?)?.toInt() ?? 9), ...(r.body['f'] as Map).cast<String, Object?>(), 'ver': 4}}),
        'outlet' => (200, {'ok': true, 'found': false}),
        'read_upload' => (200, {
            'ok': true, 'file': 'up.csv', 'rows': [misRow(7), misRow(8)], 'sheet': 'Data', 'sheets': 1,
            'view': {
              'summary': [{'value': '2', 'label': 'rows found'}], 'info': 'Sheet Data · rows per month: Dec-26 (2)', 'skipped_note': null,
              'missing_note': 'Column not found in the file (left empty): Zone.', 'preview_head': ['Date', 'Outlet', 'SAP Code', 'Item', 'EA', 'Litres'],
              'preview': [['01/12/2026', 'UP ONE', '', 'ITEM X', '1', '20']],
              'modes': [
                {'value': 'replace', 'title': 'Replace all data', 'text': 'the MIS becomes exactly this file (the 2 rows it has now are removed).', 'checked': true},
                {'value': 'append', 'title': 'Add to the current data', 'text': 'keep the current rows and add these 2 rows.', 'checked': false},
              ],
              'note': 'note', 'button': 'Import 2 rows', 'replace_confirm': 'All current MIS rows will be replaced.',
            },
          }),
        'import' => (200, {'ok': true, 'rev': 7, 'imported': 2, 'skipped': 0}),
        _ => (200, {'ok': true}),
      };

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    bytes = BytesPortal(portal);
    source = FakeSource();
    misEdit = true;
    savedFile = null;
    autoSave = false;
    bytes.files = {
      'dash_report': ([0x50, 0x4B, 3, 4], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'HPCL-DEF_MTD-Volume.xlsx'),
      'dash_pending_xlsx': ([0x50, 0x4B, 3, 4], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'Pending.xlsx'),
    };
  });

  List<Override> overrides() => [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: bytes)),
        fileSourceProvider.overrideWithValue(source),
        fileActionsProvider.overrideWithValue(FileActions(autoSave: autoSave, share: (b, name, mime, _) async {}, save: (b, name, mime) async {
          savedFile = name;
          return true;
        })),
      ];

  Future<void> pump(WidgetTester t, Widget home) async {
    t.view.physicalSize = const Size(1080, 4800);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => Scaffold(appBar: AppBar(actions: const [DashExportButton()]), body: home)),
      GoRoute(path: '/changelog/:area', builder: (_, st) => Text('log ${st.pathParameters['area']}')),
    ]);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(), child: MaterialApp.router(routerConfig: router)));
    await t.pumpAndSettle();
  }

  FakeRequest last(String action) => portal.requests.lastWhere((r) => r.action == action);

  group('Dashboard', () {
    testWidgets('draws the server\'s figures, charts, heatmap and top outlets; a month picked goes to the server as f', (t) async {
      await pump(t, const DashboardPage());
      expect(t.takeException(), isNull);
      expect((t.widget(find.byKey(const Key('metric-mtd-value'))) as Text).data, '12.3 KL');
      expect(find.textContaining('▲ 12%', findRichText: true), findsOneWidget);
      expect(find.textContaining('vs 11.0 KL', findRichText: true), findsOneWidget);
      expect(find.text('64% (6.4 KL / 10.0 KL)'), findsOneWidget);
      expect(find.textContaining('MONTH-OVER-MONTH CHANGES', findRichText: true), findsOneWidget);
      for (final k in ['chart-daily', 'chart-state', 'chart-product', 'chart-product-daily', 'chart-ro', 'chart-trend', 'chart-heatmap', 'dash-top', 'dash-data']) {
        await t.scrollUntilVisible(find.byKey(Key(k)), 300, scrollable: find.byType(Scrollable).first);
        expect(find.byKey(Key(k)), findsOneWidget, reason: k);
      }
      expect(find.text('Item X: 0.5 KL (500L)'), findsOneWidget);
      expect(find.text('Top 2 of 2 outlets'), findsOneWidget);
      expect(t.takeException(), isNull);

      await t.scrollUntilVisible(find.byKey(const Key('filters-toggle')), -300, scrollable: find.byType(Scrollable).first);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('filters-toggle')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('dash-f-m')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('pick-2026-12')));
      await t.tap(find.byKey(const Key('pick-done')));
      await t.pumpAndSettle();
      expect((jsonDecode('${last('dash_view').query['f']}') as Map)['m'], ['2026-12']);
      expect(find.text('Month: December 2026'), findsOneWidget);
    });

    testWidgets('on Android a download is saved to Downloads without a second tap', (t) async {
      autoSave = true;
      await pump(t, const DashboardPage());
      await t.tap(find.descendant(of: find.byKey(const Key('metric-hp')), matching: find.byType(IconButton)));
      await t.pumpAndSettle();
      expect(savedFile, 'HPCL-DEF_MTD-Volume.xlsx');
      expect(find.byKey(const Key('file-ready-saved')), findsOneWidget);
      expect(find.byKey(const Key('file-ready-save')), findsNothing);
      expect(find.byKey(const Key('file-ready-open')), findsOneWidget);
    });

    testWidgets('a tile\'s download: the report with its key and product; "pending" is orders.php\'s list', (t) async {
      await pump(t, const DashboardPage());
      await t.tap(find.descendant(of: find.byKey(const Key('metric-hp')), matching: find.byType(IconButton)));
      await t.pumpAndSettle();
      expect(last('dash_report').query['key'], 'item');
      expect(last('dash_report').query['arg'], 'ITEM X');
      expect(find.text('HPCL-DEF_MTD-Volume.xlsx'), findsOneWidget);
      await t.tap(find.byKey(const Key('file-ready-save')));
      await t.pumpAndSettle();
      expect(savedFile, 'HPCL-DEF_MTD-Volume.xlsx');
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      await t.tap(find.descendant(of: find.byKey(const Key('metric-pending')), matching: find.byType(IconButton)));
      await t.pumpAndSettle();
      expect(portal.requests.last.action, 'dash_pending_xlsx');
      expect(portal.requests.last.script, contains('orders.php'));
    });

    testWidgets('Export menu: the Executive Summary is drawn on the phone from the server\'s page as data', (t) async {
      await pump(t, const DashboardPage());
      await t.tap(find.byKey(const Key('dash-export')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('exp-exec')));
      await t.pumpAndSettle();
      expect(last('exec_html').query['f'], isNotNull);
      expect(find.text('HPCL_DEF_Executive_Summary.pdf'), findsOneWidget);
    });

    test('the Dashboard, Executive Summary and Raw Data PDFs are made on the phone', () async {
      final d = await dashboardPdf(J(dashView({})));
      expect(ascii.decode(d.sublist(0, 4)), '%PDF');
      final e = await executivePdf(J(execParts));
      expect(ascii.decode(e.sublist(0, 4)), '%PDF');
      expect((await executivePdf(J({...execParts, 'targets': const []}))).length, lessThan(e.length));   // no targets: no table
      final r = await rawPdf(J(rawView(FakeRequest('GET', 'api.php', {'limit': '300'}, const {}, const {}))));
      expect(ascii.decode(r.sublist(0, 4)), '%PDF');
    });
  });

  group('Raw Data', () {
    testWidgets('sort by a heading (asc, then desc), show more, one outlet', (t) async {
      await pump(t, const RawDataPage());
      expect(find.text('400 records'), findsOneWidget);
      Future<void> sortByVolume() async {
        await t.tap(find.byKey(const Key('raw-sort')));
        await t.pumpAndSettle();
        await t.tap(find.byKey(const Key('raw-sort-vol')));
      }

      await sortByVolume();
      await t.pumpAndSettle();
      expect(last('raw_view').query['sort'], 'vol');
      expect(last('raw_view').query['dir'], '1');
      expect(find.text('Sorted by Vol (L)'), findsOneWidget);
      await sortByVolume();
      await t.pumpAndSettle();
      expect(last('raw_view').query['dir'], '-1');
      await t.tap(find.byKey(const Key('raw-more-500')));
      await t.pumpAndSettle();
      expect(last('raw_view').query['limit'], '800');
      expect(find.byKey(const Key('raw-more')), findsNothing);
      await t.tap(find.text('OUTLET ONE').first);
      await t.pumpAndSettle();
      expect(find.byKey(const Key('outlet-dive')), findsOneWidget);
      expect(find.text('D1 • State One • RO NORTH • Zone A • SAP: 41000001'), findsOneWidget);
      expect(find.text('TRANSACTIONS'), findsOneWidget);
    });
  });

  group('MIS', () {
    testWidgets('a reader (HPCL): the rows and totals, no Edit / Upload', (t) async {
      misEdit = false;
      await pump(t, const MisPage());
      expect(find.text('MIS MTD December 2026'), findsOneWidget);
      expect(find.text('View & download only'), findsOneWidget);
      expect(find.byKey(const Key('mis-edit')), findsNothing);
      expect(find.byKey(const Key('mis-upload')), findsNothing);
      expect((t.widget(find.byKey(const Key('mis-sum'))) as Text).textSpan!.toPlainText(), '2 rows · 15 EA · 300 litres');
      expect(find.text('ITEM X '), findsNWidgets(2));   // the workbook's NBSP is shown as a space
      await t.tap(find.byKey(const Key('mis-sheet-2')));
      await t.pumpAndSettle();
      expect(last('get').query['pivots'], '1');
      expect(find.byKey(const Key('mis-pivot-a')), findsOneWidget);
      expect(find.text('Grand Total'), findsWidgets);
      expect(find.text('Zone A Total'), findsOneWidget);
      await t.tap(find.byKey(const Key('mis-sheet-4')));
      await t.pumpAndSettle();
      expect(find.text('No data yet.'), findsOneWidget);   // pivot 5 is empty
    });

    testWidgets('the search goes to the server (after the web\'s 350 ms pause) and clears what was ticked', (t) async {
      await pump(t, const MisPage());
      await t.tap(find.byKey(const Key('mis-edit')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mis-chk-all')));
      await t.pump();
      expect(find.byKey(const Key('mis-selbar')), findsOneWidget);
      final before = portal.requests.where((r) => r.action == 'get').length;
      await t.enterText(find.byKey(const Key('mis-search')), '  outlet one ');
      await t.pump(const Duration(milliseconds: 200));
      expect(portal.requests.where((r) => r.action == 'get').length, before);   // not yet
      await t.pump(const Duration(milliseconds: 200));
      await t.pumpAndSettle();
      expect(last('get').query['q'], 'outlet one');
      expect(last('get').query['page'], '1');
      expect(find.byKey(const Key('mis-selbar')), findsNothing);   // a new filter clears the ticks (mis.js clearSel)
    });

    testWidgets('an editor: a field is saved with the row\'s version; the web\'s checks; delete selected', (t) async {
      await pump(t, const MisPage());
      await t.tap(find.byKey(const Key('mis-edit')));
      await t.pumpAndSettle();
      expect(find.text('Editing'), findsOneWidget);
      await t.tap(find.byKey(const Key('mis-row-2')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mis-field-e')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('mis-field-input')), '-3');
      await t.tap(find.byKey(const Key('mis-field-save')));
      await t.pumpAndSettle();
      expect(find.text('Enter a number, 0 or more.'), findsOneWidget);
      expect(portal.count('save_row'), 0);
      await t.tap(find.byKey(const Key('mis-field-e')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('mis-field-input')), '8');
      await t.tap(find.byKey(const Key('mis-field-save')));
      await t.pumpAndSettle();
      final s = last('save_row').body;
      expect(s['id'], 2);
      expect(s['f'], {'e': 8});
      expect(s['ver'], 3);
      await t.tapAt(const Offset(10, 10));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('mis-chk-1')));
      await t.pumpAndSettle();
      expect(find.text('1 row selected'), findsOneWidget);
      await t.tap(find.byKey(const Key('mis-delsel')));
      await t.pumpAndSettle();
      expect(find.textContaining('Delete 1 selected row?'), findsOneWidget);
      await t.tap(find.byKey(const Key('confirm-ok')));
      await t.pumpAndSettle();
      expect(last('delete_rows').body['ids'], [1]);
    });

    testWidgets('upload: read on the server, the window, Replace asks first; Add sends the rows read', (t) async {
      await pump(t, const MisPage());
      source.next = PickedFile('up.csv', Uint8List.fromList(utf8.encode('a,b\n1,2\n')));
      await t.tap(find.byKey(const Key('mis-upload')));
      await t.pumpAndSettle();
      expect(last('read_upload').action, 'read_upload');
      expect(find.text('Column not found in the file (left empty): Zone.'), findsOneWidget);
      expect(find.text('UP ONE'), findsOneWidget);
      await t.tap(find.byKey(const Key('mis-up-go')));   // replace is checked (Super Admin): asked first
      await t.pumpAndSettle();
      expect(find.text('All current MIS rows will be replaced.'), findsOneWidget);
      await t.tap(find.text('Cancel').last);
      await t.pumpAndSettle();
      expect(portal.count('import'), 0);
      await t.tap(find.byKey(const Key('mis-up-append')));
      await t.tap(find.byKey(const Key('mis-up-go')));
      await t.pumpAndSettle();
      final b = last('import').body;
      expect(b['mode'], 'append');
      expect((b['rows'] as List).length, 2);
      expect(b['name'], 'up.csv');
      expect(find.text('2 rows imported'), findsOneWidget);
    });
  });
}
