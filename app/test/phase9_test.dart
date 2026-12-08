import 'dart:async';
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
import 'package:portal/features/files/file_actions.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/outlets/outlet_import.dart';
import 'package:portal/features/outlets/outlets_page.dart';
import 'package:portal/features/users/officer_import.dart';
import 'package:portal/features/users/user_forms.dart';
import 'package:portal/features/users/users_data.dart';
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

/// The fake portal whose answer to one request can be held back (a slow network): [hold] decides, [release] lets the held answers arrive.
class GatedPortal implements HttpClientAdapter {
  GatedPortal(this.inner);
  final FakePortal inner;
  bool Function(FakeRequest r) hold = (_) => false;
  final _gate = <Completer<void>>[];
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final r = await inner.fetch(o, s, c);
    if (hold(inner.requests.last)) {
      final g = Completer<void>();
      _gate.add(g);
      await g.future;
    }
    return r;
  }

  void release() {
    for (final g in _gate) {
      g.complete();
    }
    _gate.clear();
  }

  @override
  void close({bool force = false}) {}
}

J j(Map<String, Object?> m) => J(m);

List<PickZone> twoZones() => PickZone.of([
  j({
    'name': 'Central',
    'zone': 'Central Zone',
    'regions': [
      {'value': 'BHOPAL RET RO', 'name': 'Bhopal', 'on': false},
      {'value': 'INDORE RET RO', 'name': 'Indore', 'on': false},
    ],
  }),
  j({
    'name': 'West',
    'zone': 'West Zone',
    'regions': [
      {'value': 'PUNE RET RO', 'name': 'Pune', 'on': false},
    ],
  }),
]);

Map<String, Object?> zoForm() => {
  'ok': true,
  'form': 'zo',
  'user': null,
  'orgs': [
    {'value': 'rohan', 'label': 'Rohan Energy'},
    {'value': 'hpcl', 'label': 'HPCL'},
  ],
  'zones': [
    {
      'name': 'Central',
      'zone': 'Central Zone',
      'regions': [
        {'value': 'BHOPAL RET RO', 'name': 'Bhopal', 'on': false},
        {'value': 'INDORE RET RO', 'name': 'Indore', 'on': false},
      ],
    },
  ],
  'send_ros': 'partial',
  'kids': 0,
  'org_hint': '',
  'zones_hint': 'Tick every zone this officer covers.',
  'org_confirm': null,
  'pages': null,
};

Map<String, Object?> outletRow(String sap, {String pw = 'shop_123'}) => {
  'sap_code': sap,
  'label': 'Shop $sap',
  'region': 'Bhopal',
  'sales_area': 'Bhopal SA',
  'under': 'HPCL Central',
  'under_all': 'HPCL Central',
  'password': {'value': pw, 'own': false, 'who': 'Set by superadmin', 'when': '8 Dec, 10:00'},
};

void main() {
  // ── the web's own steps, on the server's form ──
  group('form steps (orders.js zpBody, state picker, pagesPicked)', () {
    test('a whole zone ticked: only sheet_zones; a region left out: the regions too; HPCL Super Admin: the regions every time', () {
      final z = twoZones();
      expect(zoneBody(z, 'partial'), isNull);
      pickZone(z, z[0], true);
      expect(zoneBody(z, 'partial'), {'sheet_zones': ['Central']});
      expect(zoneBody(z, 'always'), {'sheet_zones': ['Central'], 'ros': ['BHOPAL RET RO', 'INDORE RET RO']});
      pickBox(z, z[0].boxes[1], false);
      expect(z[0].head, isNull);   // the web's "indeterminate"
      expect(zoneBody(z, 'partial'), {'sheet_zones': ['Central'], 'ros': ['BHOPAL RET RO']});
    });

    test('states: a state listed under two zones is one state; all ticked = every state', () {
      final z = PickZone.of([
        j({'name': 'North', 'zone': '', 'regions': [{'value': 'DELHI', 'name': 'DELHI', 'on': true}, {'value': 'UP', 'name': 'UP', 'on': true}]}),
        j({'name': 'Central', 'zone': '', 'regions': [{'value': 'UP', 'name': 'UP', 'on': true}, {'value': 'MP', 'name': 'MP', 'on': true}]}),
      ]);
      expect(statesPicked(z).states, ['DELHI', 'UP', 'MP']);
      expect(statesPicked(z).all, true);
      pickBox(z, z[0].boxes[1], false, states: true);
      expect(z[1].boxes[0].on, false);   // kept in step
      expect(statesPicked(z).states, ['DELHI', 'MP']);
      expect(statesPicked(z).all, false);
      pickZone(z, z[1], true, states: true);
      expect(z[0].boxes[1].on, true);
    });

    test('page access: the unticked pages are sent; none ticked -> the web\'s message', () {
      final p = PageBox.of(j({'pages': [{'id': 'sap', 'label': 'SAP Numbers', 'on': true}, {'id': 'team', 'label': 'Regional Officers', 'on': false}]}))!;
      expect(pagesPicked(p).hidden, ['team']);
      expect(pagesPicked(p).error, isNull);
      p[0].on = false;
      expect(pagesPicked(p).error, 'Tick at least one page the user can see.');
      expect(PageBox.of(j({'pages': null})), isNull);
    });

    test('outlet import totals add up every slice; at most 50 missing codes are kept', () {
      final t = OutletTotals();
      t.add(j({'created': 100, 'kept': 50, 'missing_n': 30, 'missing': List.generate(30, (i) => '$i')}));
      t.add(j({'created': 5, 'updated': 2, 'outside': 1, 'missing_n': 30, 'missing': List.generate(30, (i) => 'b$i')}));
      expect([t.created, t.updated, t.kept, t.outside, t.missingN, t.missing.length], [105, 2, 50, 1, 60, 50]);
    });
  });

  // ── the screens ──
  late FakePortal portal;
  late GatedPortal gated;
  late MemoryTokenStore store;
  late FakeSource source;
  late (int, Map<String, Object?>) Function(FakeRequest) server;

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    server = (_) => (200, {'ok': true});
    portal = FakePortal((r) => server(r));
    gated = GatedPortal(portal);
    source = FakeSource();
  });

  List<Override> overrides() => [
    tokenStoreProvider.overrideWithValue(store),
    apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: gated)),
    fileSourceProvider.overrideWithValue(source),
    fileActionsProvider.overrideWithValue(FileActions(share: (b, name, mime, _) async {}, save: (b, name, mime) async => true)),
  ];

  /// [screen] is opened on top of a home page, so its pop result can be seen.
  Future<List<Object?>> pump(WidgetTester t, Widget screen) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    final popped = <Object?>[];
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (c, _) => Scaffold(
            body: Center(child: TextButton(onPressed: () async => popped.add(await c.push<Object?>('/s')), child: const Text('open'))),
          ),
        ),
        GoRoute(path: '/s', builder: (_, _) => screen),
      ],
    );
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(), child: MaterialApp.router(routerConfig: router)));
    await t.pumpAndSettle();
    await t.tap(find.text('open'));
    await t.pumpAndSettle();
    return popped;
  }

  Future<void> pumpOutlets(WidgetTester t) async {
    t.view.physicalSize = const Size(1080, 6000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(), child: const MaterialApp(home: Scaffold(body: OutletsPage()))));
  }

  Future<void> settle(WidgetTester t, [int ms = 400]) async {
    await t.pump(Duration(milliseconds: ms));
    await t.pumpAndSettle();
  }

  group('Zone Officer form', () {
    testWidgets('the web\'s checks before Save, then add_user with the zone and the region left out', (t) async {
      server = (r) => r.action == 'user_form' ? (200, zoForm()) : (200, {'ok': true});
      final popped = await pump(t, const ZoneOfficerForm());
      expect(portal.requests.single.query, containsPair('form', 'zo'));
      await t.tap(find.byKey(const Key('form-save')));
      await t.pumpAndSettle();
      expect(find.text('Fill in name, username and password.'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Full name'), 'Asha Rao');
      await t.enterText(find.widgetWithText(TextField, 'Username'), 'asha_r');
      await t.enterText(find.widgetWithText(TextField, 'Password'), 'short');
      await t.tap(find.byKey(const Key('form-save')));
      await t.pumpAndSettle();
      expect(find.text('The password must be at least 8 characters.'), findsOneWidget);
      await t.enterText(find.widgetWithText(TextField, 'Password'), 'Longer#2026');
      await t.tap(find.byKey(const Key('form-save')));
      await t.pumpAndSettle();
      expect(find.text('Tick at least one zone (or region).'), findsOneWidget);
      expect(portal.count('add_user'), 0);
      await t.tap(find.byKey(const Key('zp-zone-Central')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('zp-open-Central')));   // open the zone: its regions
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('zp-box-Central-INDORE RET RO')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('form-save')));
      await t.pumpAndSettle();
      final b = portal.requests.lastWhere((r) => r.action == 'add_user').body;
      expect(b, containsPair('username', 'asha_r'));
      expect(b, containsPair('org', 'rohan'));
      expect(b, containsPair('role', 'zone'));
      expect(b['sheet_zones'], ['Central']);
      expect(b['ros'], ['BHOPAL RET RO']);
      expect(popped, [true]);
      expect(find.text('Zone Officer asha_r created'), findsOneWidget);
    });

    testWidgets('the server\'s refusal is shown under the form and nothing closes', (t) async {
      server = (r) => r.action == 'user_form' ? (200, zoForm()) : (409, {'ok': false, 'error': 'That username is already taken.'});
      final popped = await pump(t, const ZoneOfficerForm());
      await t.enterText(find.widgetWithText(TextField, 'Full name'), 'Asha Rao');
      await t.enterText(find.widgetWithText(TextField, 'Username'), 'asha_r');
      await t.enterText(find.widgetWithText(TextField, 'Password'), 'Longer#2026');
      await t.tap(find.byKey(const Key('zp-zone-Central')));
      await t.tap(find.byKey(const Key('form-save')));
      await t.pumpAndSettle();
      expect(find.text('That username is already taken.'), findsOneWidget);
      expect(popped, isEmpty);
    });
  });

  group('Super Admin form', () {
    testWidgets('every state ticked: no states are sent (every state); one left out: the states', (t) async {
      server = (r) => r.action == 'user_form'
          ? (200, {
              'ok': true,
              'form': 'sa',
              'user': null,
              'types': [{'value': 'rohan', 'label': 'Rohan Energy Super Admin'}, {'value': 'hpcl', 'label': 'HPCL Super Admin'}],
              'states': [
                {'name': 'Central', 'zone': '', 'regions': [{'value': 'MP', 'name': 'MP', 'on': true}, {'value': 'CG', 'name': 'CG', 'on': true}]},
              ],
              'pages': null,
            })
          : (200, {'ok': true});
      await pump(t, const SuperAdminForm());
      await t.enterText(find.widgetWithText(TextField, 'Full name'), 'Dinesh');
      await t.enterText(find.widgetWithText(TextField, 'Username'), 'dinesh');
      await t.enterText(find.widgetWithText(TextField, 'Password'), 'Longer#2026');
      await t.tap(find.byKey(const Key('form-save')));
      await t.pumpAndSettle();
      var b = portal.requests.lastWhere((r) => r.action == 'add_super_admin').body;
      expect(b.containsKey('states'), false);
      expect(b['org'], 'rohan');
      expect(find.text('Rohan Energy Super Admin dinesh created'), findsOneWidget);

      // again, with a state left out and the HPCL type
      await t.tap(find.text('open'));
      await t.pumpAndSettle();
      await t.enterText(find.widgetWithText(TextField, 'Full name'), 'Hari');
      await t.enterText(find.widgetWithText(TextField, 'Username'), 'hari');
      await t.enterText(find.widgetWithText(TextField, 'Password'), 'Longer#2026');
      await t.tap(find.text('Rohan Energy Super Admin'));
      await t.pumpAndSettle();
      await t.tap(find.text('HPCL Super Admin').last);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('zp-open-Central')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('zp-box-Central-CG')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('form-save')));
      await t.pumpAndSettle();
      b = portal.requests.lastWhere((r) => r.action == 'add_super_admin').body;
      expect(b['states'], ['MP']);
      expect(b['org'], 'hpcl');
    });
  });

  group('Officer import', () {
    testWidgets('a level changed while a check is out: only the newest check is shown; Create sends the same choices for real', (t) async {
      var checks = 0;
      server = (r) {
        switch (r.action) {
          case 'officer_read':
            return (200, {
              'ok': true,
              'error': '',
              'sheets': [
                {'label': 'RM list (12 rows)', 'level': 'rm', 'rows': []},
              ],
              'levels': [
                {'value': 'rm', 'label': 'Managers (RM) → Zone Officers'},
                {'value': 'so', 'label': 'Sales officers (SO) → Regional Officers'},
                {'value': 'skip', 'label': 'Skip this sheet'},
              ],
            });
          case 'officer_import':
            checks++;
            final level = ((r.body['sheets'] as List).first as Map)['level'];
            final dry = r.body['dry_run'] == true;
            return (200, {
              'ok': true,
              'sent': [],
              'result': {'counts': {'created': dry ? 3 : 3}},
              'table': [
                {'name': 'Asha', 'role': 'Zone Officer', 'region': 'Bhopal', 'username': 'asha', 'status': 'new', 'status_label': 'New', 'note': '', 'email': '', 'password': 'Rohan@123'},
              ],
              'note': 'check for $level',
              'warn': false,
              'confirm': '3 accounts will be created.',
              'button': 'Create 3 accounts',
            });
        }
        return (200, {'ok': true});
      };
      source.next = PickedFile('officers.xlsx', Uint8List.fromList([1, 2, 3]));
      await pump(t, const OfficerImportScreen());
      gated.hold = (r) => r.action == 'officer_import' && ((r.body['sheets'] as List).first as Map)['level'] == 'rm';   // the first check is slow
      await t.tap(find.byKey(const Key('imp-choose')));
      await settle(t);
      expect(checks, 1);
      expect(find.text('check for rm'), findsNothing);
      await t.tap(find.byKey(const Key('imp-sheet-0')));
      await t.pumpAndSettle();
      await t.tap(find.text('Sales officers (SO) → Regional Officers').last);
      await settle(t);
      expect(checks, 2);
      expect(find.text('check for so'), findsOneWidget);
      gated.release();   // the old answer arrives last: it is not shown
      await settle(t);
      expect(find.text('check for so'), findsOneWidget);
      expect(find.text('check for rm'), findsNothing);
      await t.tap(find.byKey(const Key('imp-create')));
      await t.pumpAndSettle();
      expect(find.text('3 accounts will be created.'), findsOneWidget);
      await t.tap(find.text('Create accounts'));
      await settle(t);
      final real = portal.requests.lastWhere((r) => r.action == 'officer_import').body;
      expect(real['dry_run'], false);
      expect(((real['sheets'] as List).first as Map)['level'], 'so');
      expect(find.byKey(const Key('imp-dl')), findsOneWidget);
      expect(find.text('Rohan@123'), findsOneWidget);   // the passwords are shown once the accounts exist
    });
  });

  group('Outlet profiles', () {
    Map<String, Object?> view(FakeRequest r, {int total = 2}) => {
      'ok': true,
      'title': 'Outlet profiles (2 of 10 outlets)${'${r.body['q'] ?? ''}'.isEmpty ? '' : ' · 1 shown'}',
      'total': total,
      'page': 1,
      'pages': 1,
      'per': 50,
      'rows': [outletRow('41000048'), outletRow('41000049')],
      'pager': '',
      'empty': '',
      'regions': [{'value': '', 'label': 'All regions'}, {'value': 'BHOPAL RET RO', 'label': 'Bhopal'}],
      'zos': [{'value': '', 'label': 'All Zone Officers'}],
      'filters': {'q': r.body['q'] ?? '', 'ro': '', 'zo': ''},
      'delete_all': 'Delete all $total profiles',
      'import_note': '',
    };

    testWidgets('SAP number typed: the server\'s hint fills the name and password (not a box already typed in); Create sends outlet_add', (t) async {
      server = (r) => switch (r.action) {
        'outlet_view' => (200, view(r)),
        'outlet_hint' => (200, {'ok': true, 'ok_hint': true, 'text': '✓ M/S IBRAHIM · Bhopal · goes under HPCL Central', 'name': 'M/S IBRAHIM', 'password': 'msibrahim_123'}),
        _ => (200, {'ok': true}),
      };
      await pumpOutlets(t);
      await t.pumpAndSettle();
      expect(find.text('Outlet profiles (2 of 10 outlets)'), findsOneWidget);
      await t.enterText(find.byKey(const Key('ou-pass')), 'Mine#2026x');
      await t.enterText(find.byKey(const Key('ou-sap')), '41000');
      await settle(t);
      expect(portal.count('outlet_hint'), 0);   // fewer than 6 digits: no lookup
      await t.enterText(find.byKey(const Key('ou-sap')), '41000050');
      await settle(t);
      expect(portal.count('outlet_hint'), 1);
      expect(find.text('✓ M/S IBRAHIM · Bhopal · goes under HPCL Central'), findsOneWidget);
      expect(find.text('M/S IBRAHIM'), findsOneWidget);
      expect(t.widget<TextField>(find.descendant(of: find.byKey(const Key('ou-pass')), matching: find.byType(TextField))).controller!.text, 'Mine#2026x');
      await t.tap(find.byKey(const Key('ou-add')));
      await settle(t);
      expect(portal.requests.lastWhere((r) => r.action == 'outlet_add').body, containsPair('sap_code', '41000050'));
      expect(portal.requests.lastWhere((r) => r.action == 'outlet_add').body, containsPair('password', 'Mine#2026x'));
      expect(portal.requests.lastWhere((r) => r.action == 'outlet_view').body['q'], '41000050');   // the list shows the new profile
    });

    testWidgets('Delete selected asks first and sends the codes; the whole page ticked offers Delete all with the filters', (t) async {
      server = (r) => switch (r.action) {
        'outlet_view' => (200, view(r, total: 120)),
        'outlet_delete' => (200, {'ok': true, 'deleted': (r.body['sap_codes'] as List?)?.length ?? 120}),
        _ => (200, {'ok': true}),
      };
      await pumpOutlets(t);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ou-sel-41000049')));
      await t.pumpAndSettle();
      expect(find.byKey(const Key('ou-del-all')), findsNothing);
      await t.tap(find.byKey(const Key('ou-del-sel')));
      await t.pumpAndSettle();
      expect(find.textContaining('1 outlet profile will lose access immediately'), findsOneWidget);
      await t.tap(find.text('Delete').last);
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'outlet_delete').body['sap_codes'], ['41000049']);
      expect(find.text('1 outlet profile deleted'), findsOneWidget);
      await t.tap(find.byKey(const Key('ou-sel-all')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ou-del-all')));
      await t.pumpAndSettle();
      expect(find.textContaining('120 outlet profiles will lose access'), findsOneWidget);
      await t.tap(find.text('Delete').last);
      await t.pumpAndSettle();
      final b = portal.requests.lastWhere((r) => r.action == 'outlet_delete').body;
      expect(b['all'], true);
      expect(b.containsKey('sap_codes'), false);
    });

    testWidgets('edit: an empty name is refused before anything is sent; Save sends outlet_update', (t) async {
      server = (r) => r.action == 'outlet_view' ? (200, view(r)) : (200, {'ok': true});
      await pumpOutlets(t);
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('ou-acts-41000048')));
      await t.pumpAndSettle();
      await t.tap(find.text('Edit'));
      await t.pumpAndSettle();
      await t.enterText(find.byKey(const Key('oe-name')), '  ');
      await t.tap(find.byKey(const Key('oe-save')));
      await t.pumpAndSettle();
      expect(find.text('The outlet name cannot be empty.'), findsOneWidget);
      expect(portal.count('outlet_update'), 0);
      await t.enterText(find.byKey(const Key('oe-name')), 'New Name');
      await t.tap(find.byKey(const Key('oe-save')));
      await t.pumpAndSettle();
      expect(portal.requests.lastWhere((r) => r.action == 'outlet_update').body, allOf(containsPair('sap_code', '41000048'), containsPair('label', 'New Name'), containsPair('password', '')));
      expect(find.text('Outlet profile saved'), findsOneWidget);
    });

    testWidgets('import: the rows go in slices of 150 and the counts of every slice are added up', (t) async {
      final rows = [for (var i = 0; i < 320; i++) {'sap': '${41000000 + i}', 'name': 'Shop $i', 'idx': i}];
      final sizes = <int>[];
      server = (r) {
        switch (r.action) {
          case 'outlet_read':
            return (200, {'ok': true, 'sheet': 'Sheet1', 'rows': rows, 'summary': '320 outlets found in Sheet1.', 'example': 'Example: …', 'blocks': 'Password endings: rows 1–320: _123.', 'button': 'Create 320 profiles'});
          case 'outlet_import':
            final n = (r.body['rows'] as List).length;
            sizes.add(n);
            return (200, {'ok': true, 'created': n - 1, 'kept': 1, 'updated': 0, 'outside': 0, 'missing_n': 0, 'missing': []});
        }
        return (200, {'ok': true});
      };
      source.next = PickedFile('outlets.xlsx', Uint8List.fromList([1]));
      final popped = await pump(t, const OutletImportScreen());
      await t.tap(find.byKey(const Key('oi-choose')));
      await settle(t);
      expect(find.text('320 outlets found in Sheet1.'), findsOneWidget);
      await t.tap(find.byKey(const Key('oi-reset')));
      await t.tap(find.byKey(const Key('oi-create')));
      await settle(t);
      expect(sizes, [150, 150, 20]);
      expect(portal.requests.where((r) => r.action == 'outlet_import').every((r) => r.body['reset'] == true), true);
      expect(find.text('317 profiles created · 3 already had one (kept).'), findsOneWidget);
      await t.pageBack();
      await t.pumpAndSettle();
      expect(popped, [true]);
    });
  });
}
