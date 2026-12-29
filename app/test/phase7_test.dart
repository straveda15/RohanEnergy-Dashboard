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
import 'package:portal/features/changelog/change_log_screen.dart';
import 'package:portal/features/files/file_actions.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/people/people_screens.dart';
import 'package:portal/features/reports/ro_report_page.dart';
import 'package:portal/features/sap/sap_form_screen.dart';
import 'package:portal/features/sap/sap_page.dart';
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

/// The fake portal, plus binary answers (the RO Report's Excel file).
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

Map<String, Object?> sapRow(String code, {String ro = 'BHOPAL RET RO', String name = 'OUTLET'}) => {
      'sap_code': code, 'outlet_name': '$name $code', 'sheet_zone': 'Central Zone 1', 'zone': 'Central Zone', 'state': 'Madhya Pradesh', 'ro': ro, 'district': 'BHOPAL',
      'sales_area': 'BHOPAL RETAIL SA', 'address': 'ADDR', 'phone': '9425188747', 'pincode': '462021', 'gstin': '', 'pan': '', 'inv_name': '', 'inv_address': '', 'inv_state': '',
      'inv_pincode': '', 'inv_pan': '', 'inv_gstin': '', 'updated_by': null, 'updated_at': null,
    };

void main() {
  late FakePortal portal;
  late BytesPortal bytes;
  late MemoryTokenStore store;
  late FakeSource source;
  late bool canEdit, admin;
  late Map<String, Object?> preview;
  String? shared;
  late (int, Map<String, Object?>) Function(FakeRequest) extra;

  Map<String, Object?> sapList(FakeRequest r) => {
        'ok': true, 'rows': [for (var i = 0; i < 3; i++) sapRow('4100000$i')], 'total': 120, 'page': int.parse('${r.query['page'] ?? 1}'), 'pages': 3, 'per': 50,
        'can_edit': canEdit,
        'scope': {
          'total': 120,
          'regions': [
            {'ro': 'BHOPAL RET RO', 'sheet_zone': 'Central Zone 1', 'zone': 'Central Zone', 'state': 'Madhya Pradesh', 'count': 100},
            {'ro': 'INDORE RETAIL RO', 'sheet_zone': 'Central Zone 1', 'zone': 'Central Zone', 'state': 'Madhya Pradesh', 'count': 20},
            {'ro': 'RAIPUR RET RO', 'sheet_zone': 'Central Zone 2', 'zone': 'Central Zone', 'state': 'Chhattisgarh', 'count': 0},
          ],
          'districts': {'BHOPAL RET RO': ['BHOPAL', 'SEHORE'], 'INDORE RETAIL RO': ['INDORE']},
          'districts_n': 3,
          'sales_areas': {
            'BHOPAL RET RO': [{'name': 'BHOPAL RETAIL SA', 'count': 80}, {'name': 'SEHORE RETAIL SA', 'count': 20}],
          },
        },
        'edit_regions': canEdit ? [{'ro': 'BHOPAL RET RO', 'sheet_zone': 'Central Zone 1', 'zone': 'Central Zone', 'state': 'Madhya Pradesh'}] : [],
      };

  (int, Map<String, Object?>) server(FakeRequest r) {
    final x = extra(r);
    if (x.$1 != 0) return x;
    return switch (r.action) {
      'meta' => (200, {'ok': true, 'me': {'username': 'u', 'kind': admin ? 'admin' : 'rohan', 'zones': ['Central Zone']}}),
      'sap_list' => (200, sapList(r)),
      'sap_history' => (200, {'ok': true, 'history': [{'action': 'edited', 'changes': {'phone': ['1', '2']}, 'user_label': 'Zone Officer', 'created_at': '2026-12-03 10:00:00'}]}),
      'sap_import' => r.body['mode'] == 'apply' ? (200, {'ok': true, 'mode': 'apply', 'added': 1, 'updated': 1, 'removed': r.body['remove'] == true ? 2 : 0}) : (200, preview),
      _ => (200, {'ok': true}),
    };
  }

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    bytes = BytesPortal(portal);
    source = FakeSource();
    canEdit = true;
    admin = false;
    shared = null;
    extra = (_) => (0, {});
    preview = {
      'ok': true, 'mode': 'preview', 'summary': {'read': 4, 'new': 1, 'changed': 1, 'unchanged': 1, 'missing': 2, 'outside': 0, 'problems': 1, 'warn_rows': 0},
      'fields': {'phone': 1}, 'labels': {'phone': 'Phone'},
      'added': [{'sap': '41000009', 'name': 'NEW', 'ro': 'BHOPAL RET RO', 'sales_area': '', 'district': '', 'warn': [], 'row': 5}],
      'changed': [{'sap': '41000001', 'name': 'OLD', 'ro': 'BHOPAL RET RO', 'row': 2, 'warn': [], 'diff': [['phone', '1', '2']]}],
      'problems': [{'row': 4, 'sap': 'ABC', 'name': 'X', 'error': 'Not a valid SAP code (6 to 12 digits).'}], 'problems_n': 1,
      'missing': [{'sap': '41000007', 'name': 'GONE', 'ro': 'BHOPAL RET RO', 'sales_area': ''}], 'missing_n': 2,
      'rows': [{'r': 2, 'sap': '41000001'}, {'r': 3, 'sap': '41000002'}, {'r': 4, 'sap': 'ABC'}, {'r': 5, 'sap': ' 41000009 '}],
    };
  });

  List<Override> overrides() => [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: bytes)),
        fileSourceProvider.overrideWithValue(source),
        fileActionsProvider.overrideWithValue(FileActions(share: (b, name, mime, _) async => shared = '$name|$mime|${b.length}', save: (b, name, mime) async => true)),
      ];

  Future<void> pump(WidgetTester t, Widget home) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final router = GoRouter(routes: [
      GoRoute(path: '/', builder: (_, _) => Scaffold(body: home)),
      GoRoute(path: '/sap/new', builder: (_, _) => const SapFormScreen()),
      GoRoute(path: '/sap/edit', builder: (_, st) => SapFormScreen(row: st.extra as J)),
      GoRoute(path: '/changelog/:area', builder: (_, st) => ChangeLogScreen(area: st.pathParameters['area']!)),
      GoRoute(path: '/roreport/officer', builder: (_, st) => RoOfficerScreen(g: (st.extra as (J, J)).$1, o: (st.extra as (J, J)).$2)),
    ]);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(), child: MaterialApp.router(routerConfig: router)));
    await t.pumpAndSettle();
  }

  group('SAP Numbers', () {
    testWidgets('a Zone Officer: list, filters the web shows (no zone filter), search and paging go to the server', (t) async {
      await pump(t, const SapPage());
      expect(find.text('OUTLET 41000000'), findsOneWidget);
      expect(find.byKey(const Key('sap-upload')), findsOneWidget);
      expect(find.text('Zone'), findsNothing);   // not a Super Admin
      await t.tap(find.byKey(const Key('filters-toggle')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sap-f-state')), findsOneWidget);   // two states
      expect(find.byKey(const Key('sap-f-region')), findsOneWidget);
      expect((t.widget(find.byKey(const Key('sap-metric-States'))) as Text).data, '2');
      await t.enterText(find.byKey(const Key('sap-search')), 'fuel');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'sap_list').query['q'], 'fuel');
      expect(find.textContaining('found'), findsOneWidget);
      await t.tap(find.byKey(const Key('sap-next')));
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'sap_list').query['page'], '2');
    });

    testWidgets('Sales area filter: offered once a region is chosen; the chosen one goes to the server as sales_area; Sheet format downloads the server\'s workbook', (t) async {
      bytes.files['sap_template'] = ([80, 75, 3, 4], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'SAP numbers - sheet format.xlsx');
      await pump(t, const SapPage());
      await t.tap(find.byKey(const Key('filters-toggle')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sap-f-sa')), findsNothing);   // two regions, none chosen
      await t.tap(find.byKey(const Key('sap-f-region')));
      await t.pumpAndSettle();
      await t.tap(find.textContaining('Bhopal (100)'));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sap-f-sa')), findsOneWidget);
      await t.tap(find.byKey(const Key('sap-f-sa')));
      await t.pumpAndSettle();
      await t.tap(find.text('SEHORE RETAIL SA (20)'));
      await t.pumpAndSettle();
      final q = portal.requests.lastWhere((r) => r.action == 'sap_list').query;
      expect(q['sales_area'], 'SEHORE RETAIL SA');
      expect(q['ro'], 'BHOPAL RET RO');
      await t.tap(find.byKey(const Key('sap-template')));
      await t.pumpAndSettle();
      expect(portal.count('sap_template'), 1);
    });

    testWidgets('a viewer: no Add / Upload, the web\'s note, the form is read-only with its history', (t) async {
      canEdit = false;
      await pump(t, const SapPage());
      expect(find.byKey(const Key('sap-add')), findsNothing);
      expect(find.textContaining('Only the Super Admin and Zone Officers can add or change them'), findsOneWidget);
      await t.tap(find.byKey(const Key('sap-row-41000001')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sp-save')), findsNothing);
      expect(find.byKey(const Key('sap-history')), findsOneWidget);
      expect(find.textContaining('Phone: 1 → 2', findRichText: true), findsOneWidget);
    });

    testWidgets('the form: the web\'s own checks first, then the server\'s field errors; saved -> the list shows that SAP number', (t) async {
      await pump(t, const SapPage());
      await t.tap(find.byKey(const Key('sap-add')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sp-save')));
      await t.pumpAndSettle();
      expect(find.text('Enter a valid SAP code (6 to 12 digits).'), findsOneWidget);
      expect(find.text('District is required.'), findsOneWidget);
      expect(portal.count('sap_save'), 0);
      expect(find.text('Central Zone 1 · Central Zone · Madhya Pradesh'), findsOneWidget);   // the only region is chosen, its zone and state shown
      await t.enterText(find.byKey(const Key('sp-sap_code')), '41000099');
      await t.enterText(find.byKey(const Key('sp-outlet_name')), 'NEW OUTLET');
      await t.enterText(find.byKey(const Key('sp-district')), 'BHOPAL');
      await t.enterText(find.byKey(const Key('sp-pincode')), '12');
      extra = (r) => r.action == 'sap_save' ? (422, {'ok': false, 'error': 'Please fix the highlighted fields.', 'fields': {'pincode': 'Pincode must be 6 digits.'}}) : (0, {});
      await t.tap(find.byKey(const Key('sp-save')));
      await t.pumpAndSettle();
      expect(find.text('Pincode must be 6 digits.'), findsOneWidget);
      expect(portal.requests.lastWhere((r) => r.action == 'sap_save').body['ro'], 'BHOPAL RET RO');
      extra = (r) => r.action == 'sap_save' ? (200, {'ok': true, 'outlet': sapRow('41000099'), 'changed': ['sap_code'], 'created': true}) : (0, {});
      await t.enterText(find.byKey(const Key('sp-pincode')), '462021');
      await t.tap(find.byKey(const Key('sp-save')));
      await t.pumpAndSettle();
      expect(find.text('SAP number 41000099 added'), findsOneWidget);
      expect(portal.requests.lastWhere((r) => r.action == 'sap_list').query['q'], '41000099');
    });

    testWidgets('upload (Zone Officer): the file goes to the server; the new and changed outlets are applied with their rows, nothing removed', (t) async {
      source.next = PickedFile('outlets.xlsx', Uint8List.fromList([1, 2, 3]));
      await pump(t, const SapPage());
      await t.tap(find.byKey(const Key('sap-upload')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sapu-choose')));
      await t.pumpAndSettle();
      final up = portal.requests.firstWhere((r) => r.action == 'sap_import');
      expect(up.body['file_name'], 'outlets.xlsx');
      expect(up.body['mode'], 'preview');
      expect(find.byKey(const Key('sapu-done')), findsOneWidget);
      final ap = portal.requests.lastWhere((r) => r.action == 'sap_import');
      expect(ap.body['mode'], 'apply');
      expect(ap.body['remove'], isNull);
      expect([for (final x in ap.body['rows'] as List) (x as Map)['sap']], ['41000001', ' 41000009 ']);
    });

    testWidgets('upload (Super Admin): removing the outlets not in the sheet is asked first; declined -> the review; there the removal can be left out', (t) async {
      admin = true;
      source.next = PickedFile('outlets.xlsx', Uint8List.fromList([1, 2, 3]));
      await pump(t, const SapPage());
      await t.tap(find.byKey(const Key('sap-upload')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sapu-choose')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sapu-remove-ask')), findsOneWidget);
      expect(find.textContaining('2 outlets that are not in the sheet will be REMOVED'), findsOneWidget);
      await t.tap(find.text('Cancel'));
      await t.pumpAndSettle();
      expect(find.text('Excel upload review'), findsOneWidget);
      expect(find.text('phone: 1 → 2'.replaceFirst('phone', 'Phone')), findsOneWidget);
      expect(find.text('Apply 4 changes'), findsOneWidget);
      await t.tap(find.byKey(const Key('sapu-remove')));
      await t.pumpAndSettle();
      expect(find.text('Apply 2 changes'), findsOneWidget);
      await t.tap(find.byKey(const Key('sapu-tab-problems')));
      await t.pumpAndSettle();
      expect(find.text('Not a valid SAP code (6 to 12 digits).'), findsOneWidget);
      await t.tap(find.byKey(const Key('sapu-apply')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sapu-confirm')));
      await t.pumpAndSettle();
      final ap = portal.requests.lastWhere((r) => r.action == 'sap_import');
      expect(ap.body['mode'], 'apply');
      expect(ap.body['remove'], isNull);
      expect(find.byKey(const Key('sapu-done')), findsOneWidget);
    });

    testWidgets('upload (Super Admin) accepted: the whole sheet is sent with remove and the number reviewed', (t) async {
      admin = true;
      source.next = PickedFile('outlets.xlsx', Uint8List.fromList([1]));
      await pump(t, const SapPage());
      await t.tap(find.byKey(const Key('sap-upload')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sapu-choose')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sapu-confirm')));
      await t.pumpAndSettle();
      final ap = portal.requests.lastWhere((r) => r.action == 'sap_import');
      expect(ap.body['remove'], true);
      expect(ap.body['remove_n'], 2);
      expect((ap.body['rows'] as List).length, 4);
    });

    testWidgets('upload: nothing to change -> said so, nothing applied; a refused file -> the server\'s words', (t) async {
      preview = {...preview, 'summary': {'read': 4, 'new': 0, 'changed': 0, 'unchanged': 4, 'missing': 0, 'outside': 0, 'problems': 0, 'warn_rows': 0}};
      source.next = PickedFile('outlets.csv', Uint8List.fromList([1]));
      await pump(t, const SapPage());
      await t.tap(find.byKey(const Key('sap-upload')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sapu-choose')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sapu-nothing')), findsOneWidget);
      expect(portal.requests.where((r) => r.action == 'sap_import' && r.body['mode'] == 'apply'), isEmpty);
      await t.tap(find.text('Close'));
      await t.pumpAndSettle();
      extra = (r) => r.action == 'sap_import' ? (422, {'ok': false, 'error': 'This file could not be read as an Excel sheet.'}) : (0, {});
      await t.tap(find.byKey(const Key('sap-upload')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('sapu-choose')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('sapu-error')), findsOneWidget);
      expect(find.text('This file could not be read as an Excel sheet.'), findsOneWidget);
    });
  });

  testWidgets('change log: newest first, search, "Show older changes" reads the next page', (t) async {
    extra = (r) => r.action == 'change_log'
        ? (200, {
            'ok': true, 'area': 'sap', 'total': 51, 'page': int.parse('${r.query['page']}'), 'pages': 2,
            'rows': [{'id': 1, 'at': '2026-12-03 10:00:00', 'by': 'Zone Officer', 'role': '', 'action': 'edited', 'target': '41000001 - OUTLET', 'summary': 'SAP number edited', 'changes': [['Phone', '1', '2']], 'lines': [], 'note': ''}],
          })
        : (0, {});
    await pump(t, const ChangeLogScreen(area: 'sap'));
    expect(find.text('41000001 - OUTLET'), findsOneWidget);
    expect(find.text('51 changes'), findsOneWidget);
    await t.tap(find.byKey(const Key('chg-more')));
    await t.pumpAndSettle();
    expect(portal.requests.lastWhere((r) => r.action == 'change_log').query['page'], '2');
    expect(find.text('41000001 - OUTLET'), findsNWidgets(2));
    expect(find.byKey(const Key('chg-more')), findsNothing);
  });

  group('RO Report', () {
    final officer = {
      'username': 'ro1', 'label': 'RO One', 'region': 'BHOPAL RET RO', 'sales_areas': ['A SA', 'B SA', 'C SA', 'D SA'], 'done_pct': 22,
      'totals': {'total': 9, 'pending': 3, 'transit': 4, 'completed': 2, 'rejected': 0, 'litres': 1000, 'amount': 12345.5, 'last': '2026-12-03', 'oldest': '2026-12-01'},
      'by_sales_area': [{'sales_area': 'A SA', 'ro': 'BHOPAL RET RO', 'total': 9, 'pending': 3, 'transit': 4, 'completed': 2, 'rejected': 0, 'litres': 1000}],
      'orders': [{'id': 7, 'ref': 'RE-ORD-000007', 'date': '2026-12-03', 'type': 'Rohan order', 'status': 'approved', 'stage': 'transit', 'outlet': 'OUT', 'sap': '41000001', 'items': [{'item': 'HP DEF - 1X20L', 'ea': 10, 'vol': 200, 'rate': 1400, 'amount': 14000, 'gst': 18, 'gst_amount': 2520, 'line_total': 16520}], 'ea': 10, 'litres': 200, 'taxable': 14000, 'gst_amount': 2520, 'total': 16520, 'so_no': 'RCSO2/1', 'tax_inv': true, 'inv_mode': 'auto', 'inv_no': 'RETI/1'}],
    };
    (int, Map<String, Object?>) report(FakeRequest r) => r.action == 'ro_report'
        ? (200, {
            'ok': true, 'from': '', 'to': '', 'groups': [],
            'view': {
              'zones': ['Central Zone'], 'cards': {'n': 1, 'total': 9, 'pending': 3, 'transit': 4, 'completed': 2, 'rejected': 0, 'litres': 1000, 'amount': 12345.5},
              'groups': [{'username': 'zo', 'label': 'Zone Officer A', 'org': 'rohan', 'zone': 'Central Zone', 'sheet_zone': 'Central Zone 1', 'own': {'total': 0}, 'officers': [officer], 'team_totals': {'total': 9, 'done_pct': 22}}],
              'no_team': [{'label': 'Zone Officer B', 'org': 'hpcl', 'org_name': 'HPCL'}],
            },
          })
        : (0, {});

    testWidgets('the server\'s figures; search and month go to the server; Excel: downloaded, then shared as it came', (t) async {
      extra = report;
      bytes.files['ro_report_xlsx'] = ([80, 75, 3, 4, 9, 9], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'Regional Officer report.xlsx');
      await pump(t, const RoReportPage());
      expect((t.widget(find.byKey(const Key('ro-card-Orders handled'))) as Text).data, '9');
      expect(find.textContaining('₹12,345.50'), findsWidgets);
      expect(find.textContaining('22% done'), findsOneWidget);
      expect(find.textContaining('A SA, B SA, C SA + 1 more'), findsOneWidget);
      expect(find.byKey(const Key('ro-no-team')), findsOneWidget);
      await t.enterText(find.byKey(const Key('ro-search')), 'bhopal');
      await t.pump(const Duration(milliseconds: 400));
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'ro_report').query['q'], 'bhopal');
      await t.tap(find.byKey(const Key('ro-excel')));
      await t.pumpAndSettle();
      final x = portal.requests.lastWhere((r) => r.action == 'ro_report_xlsx');
      expect(x.query['q'], 'bhopal');
      expect(find.text('Regional Officer report.xlsx'), findsOneWidget);
      await t.tap(find.byKey(const Key('file-ready-share')));
      await t.pumpAndSettle();
      expect(shared, 'Regional Officer report.xlsx|application/vnd.openxmlformats-officedocument.spreadsheetml.sheet|6');
    });

    testWidgets('an officer: every order with its details and line totals (the server\'s); his own Excel', (t) async {
      extra = report;
      bytes.files['ro_report_xlsx'] = ([80, 75], 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', 'Regional Officer report - RO One.xlsx');
      await pump(t, const RoReportPage());
      await t.tap(find.byKey(const Key('ro-officer-ro1')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ro-order-RE-ORD-000007')));
      await t.pumpAndSettle();
      expect(find.textContaining('line total 16,520.00'), findsOneWidget);
      expect(find.text('Sales Order'), findsOneWidget);
      await t.tap(find.byKey(const Key('ro-officer-xlsx')));
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'ro_report_xlsx').query['only'], 'ro1');
    });
  });

  group('people', () {
    testWidgets('profile: the details; mobile and e-mail saved through update_contact; a refusal shows the server\'s words', (t) async {
      extra = (r) => switch (r.action) {
            'profile' => (200, {'ok': true, 'profile': {'name': 'Rohan Central 1', 'username': 'rohan_c1', 'org_name': 'Rohan Energy', 'role_name': 'Zone Officer', 'email': '', 'mobile': '9000000000', 'zones': ['Central Zone 1'], 'regions': [], 'sales_areas': [], 'sap_count': 2767, 'regional_officers': []}}),
            'update_contact' => r.body['email'] == 'bad' ? (200, {'ok': false, 'error': 'Enter a valid e-mail address.'}) : (200, {'ok': true, 'mobile': r.body['mobile'], 'email': r.body['email']}),
            _ => (0, {}),
          };
      await pump(t, const ProfileScreen());
      expect(find.text('Rohan Central 1'), findsOneWidget);
      expect(find.text('2,767'), findsOneWidget);
      expect(find.text('Whole zone'), findsOneWidget);
      await t.tap(find.byKey(const Key('profile-edit')));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('profile-email')), 'bad');
      await t.tap(find.byKey(const Key('profile-save')));
      await t.pumpAndSettle();
      expect(find.text('Enter a valid e-mail address.'), findsOneWidget);
      await t.enterText(find.byKey(const Key('profile-email')), 'zo@example.com');
      await t.tap(find.byKey(const Key('profile-save')));
      await t.pumpAndSettle();
      final u = portal.requests.lastWhere((r) => r.action == 'update_contact');
      expect(u.script, contains('auth.php'));
      expect(u.body['email'], 'zo@example.com');
      expect(u.body['mobile'], '9000000000');
      expect(find.text('Contact details saved'), findsOneWidget);
    });

    testWidgets('superiors: top of the hierarchy first, down to you', (t) async {
      extra = (r) => r.action == 'superiors'
          ? (200, {
              'ok': true, 'top': false,
              'me': {'name': 'FX Rohan Regional', 'designation': 'Regional Officer', 'org': 'rohan', 'org_name': 'Rohan Energy', 'area': '', 'email': '', 'mobile': ''},
              'chains': [{'org': 'rohan', 'org_name': 'Rohan Energy', 'tiers': [{'key': 'super', 'title': 'Super Admin', 'people': [{'name': 'Super Admin', 'designation': 'Super Admin', 'org': 'rohan', 'mobile': '9999999999', 'email': ''}]}, {'key': 'zone', 'title': 'Zone Officer', 'people': [{'name': 'Rohan Central 1', 'creator': true, 'org': 'rohan'}]}]}],
            })
          : (0, {});
      await pump(t, const SuperiorsScreen());
      expect(find.text('Super Admin (1)'), findsOneWidget);
      expect(find.textContaining('created your account'), findsOneWidget);
      expect(find.text('☎ 9999999999'), findsOneWidget);
      expect(find.text('You'), findsOneWidget);
    });

    testWidgets('my officers (outlet login)', (t) async {
      extra = (r) => switch (r.action) {
            'outlet_officers' => (200, {'ok': true, 'sap': '41000048', 'officers': [{'name': 'HPCL Central 1', 'org_name': 'HPCL', 'level_name': 'Zone Officer', 'area': 'Central Zone', 'mobile': '', 'email': 'h@x.in'}]}),
            'profile' => (200, {'ok': true, 'profile': {'name': 'Outlet', 'outlet': {'name': 'M/S IBRAHIM', 'address': 'KHAJURI', 'zone': 'Central Zone'}}}),
            _ => (0, {}),
          };
      await pump(t, const OfficersPage());
      expect(find.textContaining('41000048'), findsOneWidget);
      expect(find.text('HPCL Central 1'), findsOneWidget);
      expect(find.text('✉ h@x.in'), findsOneWidget);
    });
  });
}
