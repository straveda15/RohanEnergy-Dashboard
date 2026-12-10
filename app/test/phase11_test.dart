import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/core/util/json.dart';
import 'package:portal/features/admintab/admin_tab_page.dart';
import 'package:portal/features/entry/entry_data.dart';
import 'package:portal/features/entry/entry_form.dart';
import 'package:portal/features/entry/entry_notice.dart';
import 'package:portal/features/entry/entry_page.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/upload_prep.dart' show PickedFile;
import 'package:portal/features/shell/live_updates.dart' show pollIntervalProvider;
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

// Made-up names and figures only (no client data). The shapes are api.php entry_form / entry_dup / entry_read_upload / admin_view / my_pending /
// ro_lookup / get_targets / audit_log and auth.php list_users.

class FakeSource implements FileSource {
  PickedFile? next;
  @override
  Future<PickedFile?> camera() async => next;
  @override
  Future<PickedFile?> gallery() async => next;
  @override
  Future<PickedFile?> document(List<String> extensions) async => next;
}

class MemTemplates extends EntryTemplates {
  MemTemplates() : super();
  List<Map<String, Object?>> saved = [];
  @override
  Future<List<Map<String, Object?>>> load() async => [for (final t in saved) Map.of(t)];
  @override
  Future<void> save(List<Map<String, Object?>> t) async => saved = [for (final x in t) Map.of(x)];
}

const _form = {
  'states': ['State One', 'State Two'], 'zones': ['Zone A', 'Zone B'], 'ros': ['RO NORTH', 'RO SOUTH', 'RO WEST'], 'items': ['ITEM X', 'ITEM Y'],
  'state_zone': {'State One': 'Zone A', 'State Two': 'Zone Q'}, 'state_ro': {'State One': ['RO NORTH'], 'State Two': ['RO SOUTH']}, 'all_ros': ['RO NORTH', 'RO SOUTH', 'RO WEST'],
};
const _lists = {'outlets': ['OUTLET ONE', 'OUTLET TWO'], 'districts': ['D1'], 'sales_areas': ['SA 1'], 'ro_codes': ['41000001']};

Map<String, Object?> entryForm(String page) => {
      'ok': true, 'page': page, 'lists': _lists, 'today_free': page == 'admin', 'form': _form,
      if (page == 'entry') 'queue_edit': {'states': ['State One', 'State Two'], 'zones': ['Zone A', 'Zone B'], 'ros': ['RO NORTH', 'RO SOUTH'], 'items': ['ITEM X', 'ITEM Y']},
      if (page == 'admin') ...{
        'edit': {'states': ['State One', 'State Two'], 'zones': ['Zone A', 'Zone B'], 'ros': ['RO NORTH', 'RO SOUTH'], 'items': ['ITEM X', 'ITEM Y'],
          'order_status': ['---', 'Dispatched', 'Pending', 'Delivered', 'Cancelled'], 'payment_status': ['---', 'Pending', 'Approved', 'Rejected', 'Paid']},
        'bulk': {'fields': [{'value': 'orderStatus', 'label': 'Order Status'}, {'value': 'paymentStatus', 'label': 'Payment Status'}],
          'values': ['---', 'Dispatched', 'Pending', 'Delivered', 'Cancelled', 'Approved', 'Rejected', 'Paid']},
        'cols': [{'key': 'date', 'label': 'Date'}, {'key': 'outlet', 'label': 'Outlet'}, {'key': 'vol', 'label': 'Vol (L)'}],
        'roles': [{'value': 'superadmin', 'label': 'Admin'}, {'value': 'zone', 'label': 'Zone'}, {'value': 'state', 'label': 'State'}, {'value': 'entry', 'label': 'Data Entry'}],
        'new_roles': [{'value': 'entry', 'label': 'Data Entry'}, {'value': 'state', 'label': 'State'}, {'value': 'zone', 'label': 'Zone'}],
        'scope': {'zone': ['Zone A', 'Zone B'], 'state': ['State One', 'State Two'], 'ro': ['RO NORTH', 'RO SOUTH']},
      },
    };

Map<String, Object?> row(int id, {String outlet = 'OUTLET ONE', num vol = 200, String? notes}) => {
      'id': id, 'outlet': outlet, 'notes': notes, 'state_class': 'bMP', 'cells': ['2026-12-0$id', outlet, '$vol'],
      'row': {'date': '2026-12-0$id', 'outlet': outlet, 'roCode': '4100000$id', 'district': 'D1', 'state': 'State One', 'salesArea': 'SA 1', 'ro': 'RO NORTH', 'zone': 'Zone A',
        'item': 'ITEM X', 'ea': vol / 20, 'vol': vol, 'orderStatus': '', 'paymentStatus': ''},
    };

Map<String, Object?> adminView(FakeRequest r) {
  final all = [row(1, notes: 'checked'), row(2, outlet: 'OUTLET TWO', vol: 400), row(3, outlet: 'OUTLET THREE')];
  final lim = int.parse('${r.query['limit'] ?? 300}');
  final shown = all.take(lim > 2 ? 3 : 2).toList();
  return {
    'ok': true, 'cols': [{'key': 'date', 'label': 'Date'}, {'key': 'outlet', 'label': 'Outlet'}, {'key': 'vol', 'label': 'Vol (L)'}],
    'rows': shown, 'ids': [1, 2, 3], 'count': 3, 'count_text': '3 records', 'shown': shown.length,
    'more_text': shown.length < 3 ? 'Showing 2 of 3 rows' : null, 'month_label': '— All months', 'sig': 's1',
    'filters': {'months': [{'value': '2026-12', 'label': 'December 2026'}], 'zones': [], 'states': [], 'ros': [], 'items': [], 'order_status': [], 'payment_status': [],
      'selected': {'m': [], 'z': [], 's': [], 'r': [], 'i': [], 'os': [], 'ps': [], 'q': ''}},
  };
}

void main() {
  late FakePortal portal;
  late MemoryTokenStore store;
  late FakeSource source;
  late MemTemplates tpls;
  late List<Map<String, Object?>> mine;
  late Set<String> failOutlets;
  late int limitFor2;

  (int, Map<String, Object?>) server(FakeRequest r) {
    switch (r.action) {
      case 'entry_form':
        return (200, entryForm('${r.query['page']}'));
      case 'entry_dup':
        return (200, {'ok': true, 'dup': [for (final x in r.body['rows'] as List) (x as Map)['outlet'] == 'OUTLET ONE']});
      case 'entry_read_upload':
        return (200, {
          'ok': true,
          'rows': [
            {'date': '2026-12-05', 'month': '2026-12', 'day': 5, 'outlet': 'OUTLET ONE', 'roCode': '', 'district': 'D1', 'state': 'State One', 'salesArea': '', 'ro': 'RO NORTH', 'zone': 'Zone A',
              'item': 'ITEM X', 'ea': 5, 'vol': 100, 'orderStatus': '---', 'invoiceNo': '---', 'invoiceAmount': '---', 'submittedHpcl': '---', 'emailDate': '---', 'vssDate': '---',
              'paymentStatus': '---', 'tataPayDate': '---'},
            {'date': '2026-12-06', 'month': '2026-12', 'day': 6, 'outlet': 'NEW PLACE', 'roCode': '', 'district': '', 'state': '', 'salesArea': '', 'ro': '', 'zone': '',
              'item': 'ITEM Y', 'ea': 0, 'vol': 60, 'orderStatus': 'Paid', 'invoiceNo': '---', 'invoiceAmount': '---', 'submittedHpcl': '---', 'emailDate': '---', 'vssDate': '---',
              'paymentStatus': '---', 'tataPayDate': '---'},
          ],
          'dup': [true, false], 'message': '2 rows loaded from file (1 possible duplicates)',
        });
      case 'ro_lookup':
        return r.query['code'] == '999'
            ? (200, {'found': false})
            : (200, {'found': true, 'outlet': 'LOOKED UP', 'district': 'D9', 'salesArea': 'SA 9', 'state': 'State One', 'zone': 'Zone A', 'ro': 'RO NEW'});
      case 'my_pending':
        return (200, {'data': mine});
      case 'add_pending':
        return failOutlets.contains(r.body['outlet']) ? (500, {'error': 'nope'}) : (200, {'ok': true, 'id': 77});
      case 'edit_pending':   // the server sends a fixed entry back for approval
        for (final m in mine.where((m) => m['id'] == r.body['id'])) {
          m['status'] = 'pending';
        }
        return (200, {'ok': true});
      case 'delete_pending':
        mine.removeWhere((m) => m['id'] == r.body['id']);
        return (200, {'ok': true});
      case 'update' || 'delete' || 'save_note' || 'save_target':
        return (200, {'ok': true});
      case 'add':
        return failOutlets.contains(r.body['outlet'])
            ? (403, {'error': 'A new entry has to belong to your zone / regions: fill in a Region (RO) you handle.'})
            : (200, {'id': 501});
      case 'admin_view':
        if ('${r.query['limit']}' == '300' && limitFor2 > 0) {
          return (200, adminView(FakeRequest(r.method, r.script, {...r.query, 'limit': '2'}, r.body, r.headers)));
        }
        return (200, adminView(r));
      case 'dash_sig':
        return (200, {'ok': true, 'sig': 's1'});
      case 'get_targets':
        return (200, {'ok': true, 'targets': [{'month': '2026-12', 'scope_type': 'zone', 'scope_value': 'Zone A', 'target_vol': 123456}]});
      case 'audit_log':
        return (200, {'ok': true, 'log': [{'created_at': '2026-12-09 10:00:00', 'username': 'someone', 'action': 'edit', 'details': 'Edited MIS row id=1'}]});
      case 'list_users':
        return (200, {
          'ok': true,
          'users': {
            'boss': {'label': 'Boss Person', 'role': 'superadmin', 'filter': null, 'hidden_cols': [], 'org': null, 'can_see_pw': false, 'password': ''},
            'typist': {'label': 'Typist One', 'role': 'entry', 'filter': null, 'hidden_cols': ['vol'], 'org': null, 'can_see_pw': true, 'password': 'Secret#123', 'pass_by': 'boss'},
            'stateman': {'label': 'State Man', 'role': 'state', 'filter': {'state': 'State Two'}, 'hidden_cols': [], 'org': null, 'can_see_pw': true, 'password': ''},
          },
        });
      case 'add_user' || 'update_user_access' || 'update_user_password' || 'delete_user':
        return (200, {'ok': true});
    }
    return (200, {'ok': true});
  }

  tearDown(EntryNotice.hide);

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    source = FakeSource();
    tpls = MemTemplates();
    failOutlets = {};
    limitFor2 = 0;
    mine = [
      {'id': 11, 'date': '2026-12-01', 'outlet': 'OUTLET ONE', 'district': 'D1', 'state': 'State One', 'ro': 'RO NORTH', 'zone': 'Zone A', 'item': 'ITEM X', 'ea': 2, 'vol': 40,
        'status': 'pending', 'submitted_at': '2026-12-01 10:00:00'},
      {'id': 12, 'date': '2026-12-02', 'outlet': 'OUTLET TWO', 'district': 'D1', 'state': 'State One', 'ro': 'RO NORTH', 'zone': 'Zone A', 'item': 'ITEM X', 'ea': 1, 'vol': 20,
        'status': 'rejected', 'rejection_reason': 'Wrong volume', 'submitted_at': '2026-12-02 10:00:00'},
      {'id': 13, 'date': '2026-12-03', 'outlet': 'OUTLET THREE', 'district': 'D1', 'state': 'State One', 'ro': 'RO NORTH', 'zone': 'Zone A', 'item': 'ITEM X', 'ea': 1, 'vol': 20,
        'status': 'approved', 'review_comment': 'Fine', 'submitted_at': '2026-12-03 10:00:00'},
    ];
  });

  List<Override> overrides() => [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: portal)),
        fileSourceProvider.overrideWithValue(source),
        entryTemplatesProvider.overrideWithValue(tpls),
        pollIntervalProvider.overrideWithValue(null),
      ];

  Future<void> pump(WidgetTester t, Widget home) async {
    t.view.physicalSize = const Size(1200, 9000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(), child: MaterialApp(home: Scaffold(body: home))));
    await t.pumpAndSettle();
  }

  FakeRequest last(String action) => portal.requests.lastWhere((r) => r.action == action);
  List<FakeRequest> all(String action) => portal.requests.where((r) => r.action == action).toList();
  String? snack(WidgetTester t) {
    final s = find.byType(SnackBar);
    if (s.evaluate().isEmpty) return null;
    return (t.widget<Text>(find.descendant(of: s.last, matching: find.byType(Text)).first)).data;
  }

  Future<void> choose(WidgetTester t, String key, String option) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.text(option).last);
    await t.pumpAndSettle();
  }

  Future<void> type(WidgetTester t, String key, String text) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.enterText(find.byKey(Key(key)), text);
    await t.pumpAndSettle();
  }

  Future<void> tapKey(WidgetTester t, String key) async {
    await t.ensureVisible(find.byKey(Key(key)));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(key)));
    await t.pumpAndSettle();
  }

  group('helpers', () {
    test('JavaScript number parsing and Indian grouping', () {
      expect(jsParseInt(' 12abc'), 12);
      expect(jsParseInt('abc'), isNull);
      expect(jsParseInt('-3.9'), -3);
      expect(jsParseFloat('12.5kg'), 12.5);
      expect(jsParseFloat('1e3'), 1000);
      expect(orZero(jsParseInt('')), 0);
      expect(fmtIN(1234567), '12,34,567');
      expect(fmtIN(999), '999');
      expect(fmtMonthLong('2026-07'), 'July 2026');
      expect(jsNum(12.5 * 20), '250');
    });

    test('the Data Entry form: a state gives its zone (only one the box offers) and its regional offices; the Admin form offers all when no state', () {
      final e = EntryFormController(admin: false, form: J(entryForm('entry')), today: () => '2026-12-09');
      e.setState_('State One');
      expect([e.zone, ...e.ros], ['Zone A', 'RO NORTH']);
      e.setState_('State Two');
      expect([e.zone, ...e.ros], ['', 'RO SOUTH']);   // Zone Q is not one of the zone box's choices
      e.setState_('');
      expect(e.ros, isEmpty);
      e.ea.text = '7';
      e.autoVol();
      expect(e.vol.text, '140');
      expect(e.read().$2, 'Fill all required fields');
      final a = EntryFormController(admin: true, form: J(entryForm('admin')), today: () => '2026-12-09');
      a.setState_('State Two');
      expect([a.zone, ...a.ros], ['', 'RO SOUTH']);
      a.setState_('');
      expect(a.ros, ['RO NORTH', 'RO SOUTH', 'RO WEST']);
      a.ea.text = '2.5';
      a.autoVol();
      expect(a.vol.text, '50');
      expect(a.read().$2, 'Fill all required fields (date, outlet, state, RO, zone and volume)');
      a.outlet.text = ' X ';
      a.setState_('State One');
      a.set(ro: 'RO NORTH');
      final (r, err) = a.read();
      expect(err, isNull);
      expect(r, containsPair('month', '2026-12'));
      expect(r, containsPair('day', 9));
      expect(r, containsPair('outlet', 'X'));
      expect(r, containsPair('vol', 50));
    });

    test('My submissions check: the first look only remembers; then a newly rejected / approved entry is told', () {
      final w = MyPendingWatch();
      J s(int id, String st, [String reason = '']) => J({'id': id, 'status': st, 'rejection_reason': reason});
      expect(w.check([s(1, 'pending'), s(2, 'rejected')]), isNull);
      expect(w.check([s(1, 'rejected', 'Bad date'), s(2, 'rejected')]), 'Submission rejected\nReason: Bad date');
      expect(w.check([s(1, 'rejected'), s(2, 'rejected'), s(3, 'approved'), s(4, 'approved')]), '2 submissions approved\nYour entry has been added to the database.');
      expect(w.check([s(1, 'rejected'), s(2, 'rejected'), s(3, 'approved'), s(4, 'approved')]), isNull);
    });
  });

  group('Data Entry', () {
    testWidgets('form: date locked to today, a state fills zone and regions, RO code look-up, the queue (duplicate warning), submit for approval', (t) async {
      await pump(t, const DataEntryPage());
      expect(t.takeException(), isNull);
      expect(find.text('Wrong volume', findRichText: true), findsNothing);
      expect(EntryNotice.shown, 'Submission rejected\nReason: Wrong volume');   // loadMyPending: the rejected entry is told (the popup, not a toast)
      expect(find.byKey(const Key('entry-notice')), findsOneWidget);
      expect(snack(t), isNull);
      expect((t.widget<Text>(find.byKey(const Key('e-date-text')))).data, localToday());
      expect(find.text('3 submissions'), findsOneWidget);

      await tapKey(t, 'entry-add-queue');
      expect(snack(t), 'Fill all required fields');

      // the RO code: the outlet's details from the reference
      await type(t, 'e-rocode', '410');
      expect(find.text('Type or select, then tab out to auto-fill'), findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      expect(last('ro_lookup').query['code'], '410');
      expect(find.text('Auto-filled from RO reference'), findsOneWidget);
      expect(find.text('LOOKED UP'), findsOneWidget);
      expect(find.text('RO NEW'), findsOneWidget);

      await type(t, 'e-ea', '5');
      expect(find.text('100'), findsOneWidget);
      await type(t, 'e-outlet', 'OUTLET ONE');
      FocusManager.instance.primaryFocus?.unfocus();
      await t.pumpAndSettle();
      await tapKey(t, 'entry-add-queue');
      expect(snack(t), 'Added to queue (1 entries) ⚠ duplicate warning');
      expect(find.byKey(const Key('entry-queue-0')), findsOneWidget);
      expect(find.text('LOOKED UP'), findsNothing);   // the form is cleared (state / zone / RO stay)

      // a second entry: another state
      await choose(t, 'e-state', 'State Two');
      await choose(t, 'e-ro', 'RO SOUTH');
      await choose(t, 'e-zone', 'Zone B');
      await type(t, 'e-outlet', 'BAD ONE');
      await type(t, 'e-vol', '33');
      await tapKey(t, 'entry-add-queue');
      expect(snack(t), 'Added to queue (2 entries)');

      // edit the first queued entry
      await tapKey(t, 'entry-queue-edit-0');
      await t.enterText(find.byKey(const Key('edit-vol')), '120');
      await t.tap(find.byKey(const Key('edit-save')));
      await t.pumpAndSettle();
      expect(snack(t), 'Entry updated');

      failOutlets = {'BAD ONE'};
      await tapKey(t, 'entry-queue-submit');
      expect(snack(t), '1 entries submitted for approval (1 failed)');
      final sent = all('add_pending');
      expect(sent.length, 2);
      expect(sent.first.body, allOf([containsPair('outlet', 'OUTLET ONE'), containsPair('vol', 120), containsPair('state', 'State One'), containsPair('ro', 'RO NEW'),
          containsPair('zone', 'Zone A'), containsPair('roCode', '410'), containsPair('date', localToday()), containsPair('item', 'ITEM X'), containsPair('ea', 5)]));
      expect(sent.last.body, allOf(containsPair('state', 'State Two'), containsPair('ro', 'RO SOUTH'), containsPair('zone', 'Zone B'), containsPair('vol', 33)));
      expect(find.byKey(const Key('entry-queue-0')), findsNothing);   // the queue is emptied, as on the web
      expect(portal.count('my_pending'), 2);
    });

    testWidgets('upload: read on the server, the duplicate mark, edit a row, submit all after asking', (t) async {
      await pump(t, const DataEntryPage());
      source.next = PickedFile('sales.xlsx', Uint8List.fromList(const [1, 2, 3, 4]));
      await tapKey(t, 'entry-upload');
      expect(last('entry_read_upload').body, allOf(containsPair('name', 'sales.xlsx'), containsPair('data', base64Encode([1, 2, 3, 4]))));
      expect(snack(t), '2 rows loaded from file (1 possible duplicates)');
      expect(find.text('File preview (2 rows)'), findsOneWidget);
      expect(find.byKey(const Key('entry-dup')), findsOneWidget);

      await tapKey(t, 'entry-upload-edit-1');
      expect((t.widget<TextField>(find.byKey(const Key('edit-invoiceNo')))).controller!.text, '---');
      await t.enterText(find.byKey(const Key('edit-outlet')), '  RENAMED  ');
      await t.enterText(find.byKey(const Key('edit-date')), '2026-12-07');
      await t.tap(find.byKey(const Key('edit-save')));
      await t.pumpAndSettle();
      expect(find.text('RENAMED'), findsOneWidget);

      await tapKey(t, 'entry-upload-submit');
      expect(find.text('Submit 2 entries'), findsOneWidget);
      await t.tap(find.byKey(const Key('confirm-ok')));
      await t.pumpAndSettle();
      expect(snack(t), '2 entries submitted for approval');
      expect(all('add_pending').last.body, allOf(containsPair('outlet', 'RENAMED'), containsPair('date', '2026-12-07'), containsPair('month', '2026-12'), containsPair('day', 7),
          containsPair('orderStatus', 'Paid')));
      expect(find.textContaining('File preview'), findsNothing);
    });

    testWidgets('templates: saved on the phone, loaded into the form, deleted', (t) async {
      await pump(t, const DataEntryPage());
      await tapKey(t, 'entry-tpl-save');
      expect(snack(t), 'Fill in at least the outlet name to save a template');
      await type(t, 'e-outlet', 'OUTLET TWO');
      await type(t, 'e-district', 'D1');
      FocusManager.instance.primaryFocus?.unfocus();
      await choose(t, 'e-state', 'State One');
      await choose(t, 'e-ro', 'RO NORTH');
      await tapKey(t, 'entry-tpl-save');
      expect(snack(t), 'Template "OUTLET TWO — D1" saved');
      expect(tpls.saved.single, containsPair('ro', 'RO NORTH'));
      await type(t, 'e-outlet', '');
      await choose(t, 'e-state', 'State Two');
      await choose(t, 'entry-tpl-${tpls.saved.length}-null', 'OUTLET TWO — D1');
      expect(snack(t), 'Template loaded — just fill date & volume');
      expect(find.text('OUTLET TWO'), findsWidgets);
      await tapKey(t, 'entry-tpl-delete');
      expect(snack(t), 'Template "OUTLET TWO — D1" deleted');
      expect(tpls.saved, isEmpty);
    });

    testWidgets('My submissions: edit a pending entry, fix a rejected one, delete', (t) async {
      await pump(t, const DataEntryPage());
      expect(find.descendant(of: find.byKey(const Key('mine-12')), matching: find.text('Reason: Wrong volume')), findsOneWidget);
      expect(find.text('Comment: Fine'), findsOneWidget);
      expect(find.byKey(const Key('mine-edit-13')), findsNothing);   // approved: no buttons

      await tapKey(t, 'mine-edit-11');
      await t.enterText(find.byKey(const Key('edit-vol')), '60');
      await t.tap(find.byKey(const Key('edit-save')));
      await t.pumpAndSettle();
      expect(snack(t), 'Entry updated');
      expect(last('edit_pending').body, allOf(containsPair('id', 11), containsPair('vol', 60), containsPair('roCode', ''), containsPair('salesArea', ''), containsPair('outlet', 'OUTLET ONE')));

      await tapKey(t, 'mine-edit-12');
      expect(find.text('Edit & resubmit'), findsOneWidget);
      await t.tap(find.byKey(const Key('edit-save')));
      await t.pumpAndSettle();
      expect(snack(t), 'Entry corrected & resubmitted for approval');
      expect(EntryNotice.shown, 'Submission rejected\nReason: Wrong volume');   // still the one from the first save's reload: none rejected now
      await t.tap(find.byKey(const Key('entry-notice-close')));
      await t.pumpAndSettle();
      expect(EntryNotice.shown, isNull);

      await tapKey(t, 'mine-delete-11');
      expect(find.text('This submission will be permanently removed.'), findsOneWidget);
      await t.tap(find.byKey(const Key('confirm-ok')));
      await t.pumpAndSettle();
      expect(snack(t), 'Submission deleted');
      expect(last('delete_pending').body['id'], 11);
    });
  });

  group('Admin tab', () {
    testWidgets('Add single entry: any date; the queue; an entry the server refuses stays in the queue', (t) async {
      await pump(t, const AdminTabPage());
      expect(t.takeException(), isNull);
      expect(find.text('Today by default - you can choose another date'), findsOneWidget);
      await tapKey(t, 'admin-add-queue');
      expect(snack(t), 'Fill all required fields (date, outlet, state, RO, zone and volume)');
      for (final o in ['GOOD ONE', 'FAR AWAY']) {
        await type(t, 'a-outlet', o);
        FocusManager.instance.primaryFocus?.unfocus();
        await choose(t, 'a-state', 'State One');
        await choose(t, 'a-ro', 'RO NORTH');
        await type(t, 'a-ea', '1.5');
        await tapKey(t, 'admin-add-queue');
      }
      expect(snack(t), 'Added to queue (2 entries)');
      failOutlets = {'FAR AWAY'};
      await tapKey(t, 'admin-queue-submit');
      expect(snack(t), '1 entry added to the MIS (1 failed: A new entry has to belong to your zone / regions: fill in a Region (RO) you handle.)');
      expect(all('add').first.body, allOf(containsPair('outlet', 'GOOD ONE'), containsPair('ea', 1.5), containsPair('vol', 30), containsPair('zone', 'Zone A'),
          containsPair('date', localToday()), contains('month'), contains('day')));
      expect(find.byKey(const Key('admin-queue-0')), findsOneWidget);
      expect(find.byKey(const Key('admin-queue-1')), findsNothing);
    });

    testWidgets('All entries: the rows; edit (the web\'s checks), note, delete; ticked rows get a status (rows not on screen are fetched first)', (t) async {
      limitFor2 = 1;
      await pump(t, const AdminTabPage());
      expect(find.text('All entries — All months'), findsOneWidget);
      expect(find.text('3 records'), findsOneWidget);
      expect(find.text('Showing 2 of 3 rows'), findsOneWidget);

      await tapKey(t, 'admin-edit-1');
      expect(find.byKey(const Key('edit-state')), findsNothing);   // only the visible columns
      await t.enterText(find.byKey(const Key('edit-vol')), '0');
      await t.tap(find.byKey(const Key('edit-save')));
      await t.pumpAndSettle();
      expect(snack(t), 'Date, outlet and volume are required');
      expect(all('update'), isEmpty);

      await tapKey(t, 'admin-edit-1');
      await t.enterText(find.byKey(const Key('edit-outlet')), '');   // an empty outlet keeps the old one
      await t.enterText(find.byKey(const Key('edit-vol')), '450');
      await t.tap(find.byKey(const Key('edit-save')));
      await t.pumpAndSettle();
      expect(snack(t), 'Entry updated');
      expect(last('update').body, allOf(containsPair('id', 2), containsPair('outlet', 'OUTLET TWO'), containsPair('vol', 450), containsPair('state', 'State One'),
          containsPair('roCode', '41000002'), containsPair('month', '2026-12'), containsPair('day', 2)));

      await tapKey(t, 'admin-note-0');
      expect(find.text('Note — OUTLET ONE'), findsOneWidget);
      await t.enterText(find.byKey(const Key('dialog-input')), '');
      await t.tap(find.byKey(const Key('dialog-ok')));
      await t.pumpAndSettle();
      expect(find.text('This field is required'), findsOneWidget);
      await t.enterText(find.byKey(const Key('dialog-input')), 'call back');
      await t.tap(find.byKey(const Key('dialog-ok')));
      await t.pumpAndSettle();
      expect(snack(t), 'Note saved');
      expect(last('save_note').body, allOf(containsPair('id', 1), containsPair('note', 'call back')));

      await tapKey(t, 'admin-delete-0');
      expect(find.text('This entry will be permanently removed from the database.'), findsOneWidget);
      await t.tap(find.byKey(const Key('confirm-ok')));
      await t.pumpAndSettle();
      expect(snack(t), 'Entry deleted');
      expect(last('delete').body['id'], 1);

      // tick all (3 rows, 2 on screen) -> Paid
      await tapKey(t, 'admin-tick-all');
      expect(find.text('3 selected'), findsOneWidget);
      await choose(t, 'bulk-field', 'Payment Status');
      await choose(t, 'bulk-value', 'Paid');
      await tapKey(t, 'bulk-apply');
      expect(portal.requests.where((r) => r.action == 'admin_view' && r.query['limit'] == '1000000000'), isNotEmpty);
      final ups = all('update').skip(1).toList();
      expect(ups.map((r) => r.body['id']), [1, 2, 3]);
      expect(ups.every((r) => r.body['paymentStatus'] == 'Paid' && r.body['date'] != null), isTrue);
      expect(snack(t), '3 rows updated');
      expect(find.byKey(const Key('bulk-bar')), findsNothing);
    });

    testWidgets('user account manager: add (the web\'s checks), save access + password, column permissions, delete; targets; activity log', (t) async {
      await pump(t, const AdminTabPage());
      expect(find.byKey(const Key('user-card-typist')), findsOneWidget);
      expect(find.text('Column Permissions (1 hidden)'), findsOneWidget);
      expect(find.text('set by boss'), findsOneWidget);
      await tapKey(t, 'user-pw-show-typist');
      expect(find.text('Secret#123'), findsOneWidget);
      expect(find.text('not recorded — set a new one'), findsOneWidget);

      await tapKey(t, 'new-user-add');
      expect(snack(t), 'Fill in display name, username, and password');
      await type(t, 'new-user-label', 'New Person');
      await type(t, 'new-user-name', 'new_person');
      await type(t, 'new-user-pass', 'Longpass#1');
      await choose(t, 'new-user-role', 'State');
      await tapKey(t, 'new-user-add');
      expect(snack(t), 'Please select an access restriction for this role');
      await choose(t, 'new-user-filter', 'State Two');
      await tapKey(t, 'new-user-add');
      expect(snack(t), 'User "new_person" created successfully');
      expect(last('add_user').body, allOf(containsPair('role', 'state'), containsPair('filter', {'state': 'State Two'}), containsPair('org', ''), containsPair('hidden_cols', [])));

      // State Man: his state is chosen; change to Zone without access -> refused; with the zone + a password
      await choose(t, 'user-role-stateman', 'Zone');
      await tapKey(t, 'user-save-stateman');
      expect(snack(t), 'Please select an access restriction for this role');
      await choose(t, 'user-filter-stateman', 'Zone B');
      await type(t, 'user-pass-stateman', 'Another#12');
      await tapKey(t, 'user-save-stateman');
      expect(snack(t), 'User "stateman" updated successfully');
      expect(last('update_user_access').body, allOf(containsPair('username', 'stateman'), containsPair('role', 'zone'), containsPair('filter', {'zone': 'Zone B'}), containsPair('org', '')));
      expect(last('update_user_password').body, allOf(containsPair('username', 'stateman'), containsPair('password', 'Another#12')));

      await tapKey(t, 'user-cols-typist');
      expect(find.text('Typist One (@typist)'), findsOneWidget);
      await t.tap(find.byKey(const Key('col-outlet')));
      await t.pumpAndSettle();
      await t.tap(find.byKey(const Key('cols-save')));
      await t.pumpAndSettle();
      expect(snack(t), 'Column permissions saved for @typist (2 hidden)');
      expect(last('update_user_access').body, allOf(containsPair('hidden_cols', ['outlet', 'vol']), containsPair('role', 'entry'), containsPair('label', 'Typist One')));

      await tapKey(t, 'user-delete-typist');
      expect(find.text('Permanently delete user "typist"? They will no longer be able to log in.'), findsOneWidget);
      await t.tap(find.byKey(const Key('confirm-ok')));
      await t.pumpAndSettle();
      expect(snack(t), 'User "typist" deleted');

      // targets
      expect(find.text('1,23,456 L'), findsOneWidget);
      await tapKey(t, 'tgt-save');
      expect(snack(t), 'Fill all fields');
      // activity log
      expect(find.text('EDIT'), findsOneWidget);
      expect(find.text('Edited MIS row id=1'), findsOneWidget);
    });
  });
}
