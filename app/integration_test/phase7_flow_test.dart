// Phase 7 exit test (simulators): SAP Numbers, its Excel upload and change log, the RO Report and its Excel, the profile, against the local dev portal.
//   flutter test integration_test/phase7_flow_test.dart --flavor dev -d <device>
// Signs in as fx_hsuper (HPCL Super Admin: edits SAP numbers, has the RO Report). The file picker and the share sheet are replaced (real phones: Phase 12).
// Every change is put back at the end (an outlet's phone number, the user's mobile number).
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/config/flavor.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/files/file_actions.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/main.dart' show noRetry;
import 'package:portal/router.dart';

const who = ['fx_hsuper', 'Fixture#2026', 'hpcl'];

class FakeSource implements FileSource {
  PickedFile? next;
  @override
  Future<PickedFile?> camera() async => next;
  @override
  Future<PickedFile?> gallery() async => next;
  @override
  Future<PickedFile?> document(List<String> extensions) async => next;
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final source = FakeSource();
  String? sharedName;
  Uint8List? sharedBytes;

  Future<void> settle(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> pumpUntil(WidgetTester t, Finder f, {Finder? gone, Duration timeout = const Duration(seconds: 30)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty && (gone == null || gone.evaluate().isEmpty)) return settle(t);
    }
    final texts = [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data].whereType<String>().take(40).toList();
    fail('Timed out waiting for ${f.describeMatch(Plurality.one)}. On screen: $texts');
  }

  String fmt(num n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d\d)+\d$)'), (m) => '${m[1]},');

  testWidgets('SAP Numbers (edit, upload with the review, log), RO Report and its Excel, profile', (t) async {
    await SecureTokenStore().clear();
    final store = SecureTokenStore();
    final container = ProviderContainer(retry: noRetry, overrides: [
      tokenStoreProvider.overrideWithValue(store),
      apiClientProvider.overrideWithValue(ApiClient(baseUrl: apiBase, store: store)),
      fileSourceProvider.overrideWithValue(source),
      fileActionsProvider.overrideWithValue(FileActions(
        share: (b, name, mime, _) async {
          sharedName = name;
          sharedBytes = b;
        },
        save: (b, name, mime) async => true,
      )),
    ]);
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
    await pumpUntil(t, find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(Key('login-tab-${who[2]}')));
    await t.pump();
    await t.enterText(find.byKey(const Key('login-username')), who[0]);
    await t.enterText(find.byKey(const Key('login-password')), who[1]);
    await t.tap(find.byKey(const Key('login-submit')));
    await pumpUntil(t, find.byKey(const Key('tab-more')), gone: find.byKey(const Key('login-submit')));
    final api = container.read(apiClientProvider);
    final router = container.read(routerProvider);

    // ── SAP Numbers: find an outlet, change its phone in the form ──
    final rows = ((await api.get('orders.php', {'action': 'sap_list'}))['rows'] as List).cast<Map>();
    final x = rows.firstWhere((r) => RegExp(r'^\d{10}$').hasMatch('${r['phone']}'));
    final code = '${x['sap_code']}', oldPhone = '${x['phone']}';
    router.go('/home/sap');
    await pumpUntil(t, find.byKey(const Key('sap-search')));
    await t.enterText(find.byKey(const Key('sap-search')), code);
    await pumpUntil(t, find.textContaining('(1 found)'), timeout: const Duration(seconds: 15));   // the search's answer, not the list before it
    Future<void> inList(Finder f) async {   // the page is a lazily built list: scroll to the row, wholly in view (not under the bottom bar)
      final sc = find.descendant(of: find.byKey(const Key('sap-list')), matching: find.byType(Scrollable)).first;
      if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 250, scrollable: sc);
      await t.ensureVisible(f);
      await settle(t);
    }
    await inList(find.byKey(Key('sap-row-$code')));
    await t.tap(find.byKey(Key('sap-row-$code')));
    await pumpUntil(t, find.byKey(const Key('sap-form')));
    Future<void> inForm(Finder f) async {   // the form is a lazily built list: scroll to the field first
      final sc = find.descendant(of: find.byKey(const Key('sap-form')), matching: find.byType(Scrollable)).first;
      if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 250, scrollable: sc);
      await t.ensureVisible(f);
      await settle(t);
    }
    final phone1 = '98${DateTime.now().millisecondsSinceEpoch % 100000000}'.padRight(10, '7');
    await inForm(find.byKey(const Key('sp-phone')));
    await t.enterText(find.byKey(const Key('sp-phone')), phone1);
    final save = find.byKey(const Key('sp-save'));
    await inForm(save);
    await t.tap(save);
    await pumpUntil(t, find.text('SAP number $code updated'));
    var cur = ((await api.get('orders.php', {'action': 'sap_list', 'q': code}))['rows'] as List).first as Map;
    expect(cur['phone'], phone1, reason: 'the server has the phone saved in the app');
    // its history (the form, opened again)
    await pumpUntil(t, find.byKey(const Key('sap-list')));
    await inList(find.byKey(Key('sap-row-$code')));
    await t.tap(find.byKey(Key('sap-row-$code')));
    await pumpUntil(t, find.byKey(const Key('sap-form')));
    await inForm(find.byKey(const Key('sap-history')));
    expect(find.textContaining('Phone: $oldPhone → $phone1', findRichText: true), findsOneWidget);
    router.pop();
    await pumpUntil(t, find.byKey(const Key('sap-list')), gone: find.byKey(const Key('sap-form')));

    // ── the Excel upload (a CSV): the Super Admin is asked about removing the outlets not in the sheet; declined -> the review, removal left out ──
    final phone2 = '97${DateTime.now().millisecondsSinceEpoch % 100000000}'.padRight(10, '3');
    cur = ((await api.get('orders.php', {'action': 'sap_list', 'q': code}))['rows'] as List).first as Map;
    String q(Object? v) => '"${'${v ?? ''}'.replaceAll('"', '""')}"';
    final csv = 'SAP_CODE,NAME,REGIONAL_OFFICE_NAME,SALES_AREA_NAME,STATE_NAME,DISTRICT_NM,ADD_LN_1,TELE_NUM,PINCODE,GST_NUMBER,PAN_NUM\n'
        '${[cur['sap_code'], cur['outlet_name'], cur['ro'], cur['sales_area'], cur['state'], cur['district'], cur['address'], phone2, cur['pincode'], cur['gstin'], cur['pan']].map(q).join(',')}\n';
    source.next = PickedFile('outlets.csv', Uint8List.fromList(utf8.encode(csv)));
    await t.tap(find.byKey(const Key('sap-upload')));
    await pumpUntil(t, find.byKey(const Key('sapu-choose')));
    await t.tap(find.byKey(const Key('sapu-choose')));
    await pumpUntil(t, find.byKey(const Key('sapu-remove-ask')), timeout: const Duration(seconds: 40));
    expect(find.textContaining('will be REMOVED'), findsOneWidget);
    await t.tap(find.text('Cancel'));
    await pumpUntil(t, find.text('Excel upload review'));
    expect(find.text('Phone: $phone1 → $phone2'), findsOneWidget);
    await t.tap(find.byKey(const Key('sapu-remove')));
    await pumpUntil(t, find.text('Apply 1 change'));
    await t.tap(find.byKey(const Key('sapu-apply')));
    await pumpUntil(t, find.byKey(const Key('sapu-confirm')));
    await t.tap(find.byKey(const Key('sapu-confirm')));
    await pumpUntil(t, find.byKey(const Key('sapu-done')), timeout: const Duration(seconds: 40));
    expect(find.textContaining('0 added · 1 updated'), findsOneWidget);
    await t.tap(find.text('Close'));
    await settle(t, 10);
    cur = ((await api.get('orders.php', {'action': 'sap_list', 'q': code}))['rows'] as List).first as Map;
    expect(cur['phone'], phone2, reason: 'the upload changed exactly that');
    expect(((await api.get('orders.php', {'action': 'sap_list'}))['total'] as int) > 100, isTrue, reason: 'nothing was removed');

    // ── the change log shows both changes, newest first ──
    await pumpUntil(t, find.byKey(const Key('sap-log')), gone: find.text('Excel upload review'));
    await t.tap(find.byKey(const Key('sap-log')));
    await pumpUntil(t, find.byKey(const Key('chg-search')));
    await t.enterText(find.byKey(const Key('chg-search')), code);
    await pumpUntil(t, find.textContaining(phone2, findRichText: true), timeout: const Duration(seconds: 15));
    expect(find.textContaining(phone1, findRichText: true), findsWidgets);
    router.pop();
    await settle(t, 10);

    // put the phone back, the web's way (the form sends every field)
    final r = await api.raw('POST', 'auth.php', query: {'action': 'login'}, body: {'action': 'login', 'username': who[0], 'password': who[1], 'org': who[2]});
    final cookie = 'PHPSESSID=${r.phpSession}', csrf = '${r.json['csrf']}';
    const keys = ['sap_code', 'outlet_name', 'ro', 'district', 'sales_area', 'address', 'phone', 'pincode', 'gstin', 'pan', 'inv_name', 'inv_address', 'inv_state', 'inv_pincode', 'inv_pan', 'inv_gstin'];
    final back = await api.raw('POST', 'orders.php', query: {'action': 'sap_save'}, cookie: cookie,
        body: {'action': 'sap_save', 'csrf': csrf, 'orig': code, for (final k in keys) k: k == 'phone' ? oldPhone : '${cur[k] ?? ''}'});
    expect(back.status, 200, reason: '${back.json}');

    // ── RO Report of the HPCL Super Admin: the server's figures (no Regional Officers in the dev data: the Excel button is off, like the web) ──
    final view = (await api.get('orders.php', {'action': 'ro_report', 'view': '1'}))['view'] as Map;
    router.go('/home/roreport');
    await pumpUntil(t, find.byKey(const Key('ro-card-Orders handled')), timeout: const Duration(seconds: 20));
    expect((t.widget(find.byKey(const Key('ro-card-Orders handled'))) as Text).data, fmt((view['cards'] as Map)['total'] as num));
    expect((t.widget(find.byKey(const Key('ro-card-Regional Officers'))) as Text).data, fmt((view['cards'] as Map)['n'] as num));
    expect(t.widget<FilledButton>(find.ancestor(of: find.text('Excel'), matching: find.byType(FilledButton))).onPressed == null, (view['cards'] as Map)['n'] == 0);

    // ── profile: the mobile number, changed and put back ──
    final prof = ((await api.get('orders.php', {'action': 'profile'}))['profile'] as Map);
    router.push('/account/profile');
    await pumpUntil(t, find.byKey(const Key('profile-name')));
    await t.tap(find.byKey(const Key('profile-edit')));
    await settle(t);
    await t.enterText(find.byKey(const Key('profile-mobile')), '9876501234');
    await t.tap(find.byKey(const Key('profile-save')));
    await pumpUntil(t, find.text('Contact details saved'));
    expect(((await api.get('orders.php', {'action': 'profile'}))['profile'] as Map)['mobile'], '9876501234');
    final put = await api.post('auth.php', {'action': 'update_contact', 'mobile': prof['mobile'] ?? '', 'email': prof['email'] ?? ''});
    expect(put['ok'], true);
  });

  testWidgets('RO Report of a Zone Officer: figures, Excel (all and one officer), an officer\'s orders; my superiors', (t) async {
    const zo = ['rohan_c1', 'Rohan#12345', 'rohan'], temp = 'Changed#2026';
    await SecureTokenStore().clear();
    final store = SecureTokenStore();
    final container = ProviderContainer(retry: noRetry, overrides: [
      tokenStoreProvider.overrideWithValue(store),
      apiClientProvider.overrideWithValue(ApiClient(baseUrl: apiBase, store: store)),
      fileActionsProvider.overrideWithValue(FileActions(
        share: (b, name, mime, _) async {
          sharedName = name;
          sharedBytes = b;
        },
        save: (b, name, mime) async => true,
      )),
    ]);
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
    await pumpUntil(t, find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(const Key('login-tab-rohan')));
    await t.pump();
    await t.enterText(find.byKey(const Key('login-username')), zo[0]);
    await t.enterText(find.byKey(const Key('login-password')), zo[1]);
    await t.tap(find.byKey(const Key('login-submit')));
    // the seed account has its published password: the app asks for a new one (put back at the end)
    await pumpUntil(t, find.byKey(const Key('forced-change-notice')));
    await t.enterText(find.byKey(const Key('pw-current')), zo[1]);
    await t.enterText(find.byKey(const Key('pw-new')), temp);
    await t.enterText(find.byKey(const Key('pw-repeat')), temp);
    await t.tap(find.byKey(const Key('pw-submit')));
    await pumpUntil(t, find.byKey(const Key('tab-more')), gone: find.byKey(const Key('forced-change-notice')));
    final api = container.read(apiClientProvider);
    final router = container.read(routerProvider);
    try {
      final view = (await api.get('orders.php', {'action': 'ro_report', 'view': '1'}))['view'] as Map;
      final cards = view['cards'] as Map;
      expect(cards['n'], greaterThan(0), reason: 'rohan_c1 has fx_rohan_ro under him');
      router.go('/home/roreport');
      await pumpUntil(t, find.byKey(const Key('ro-card-Orders handled')), timeout: const Duration(seconds: 20));
      for (final k in [('Regional Officers', 'n'), ('Orders handled', 'total'), ('Pending', 'pending'), ('In transit', 'transit'), ('Completed', 'completed'), ('Rejected', 'rejected')]) {
        expect((t.widget(find.byKey(Key('ro-card-${k.$1}'))) as Text).data, fmt(cards[k.$2] as num), reason: '${k.$1} = the server\'s figure');
      }
      // the Excel of everybody on screen
      sharedName = null;
      await t.tap(find.byKey(const Key('ro-excel')));
      await pumpUntil(t, find.byKey(const Key('file-ready-share')), timeout: const Duration(seconds: 30));
      await t.tap(find.byKey(const Key('file-ready-share')));
      await settle(t, 10);
      expect(sharedName, 'Regional Officer report.xlsx');
      expect(sharedBytes!.sublist(0, 2), [0x50, 0x4B], reason: 'an Excel (zip) file');
      final server = await api.download('orders.php', {'action': 'ro_report_xlsx'});
      expect(sharedBytes!.length, closeTo(server.bytes.length, 64), reason: 'the server\'s file');
      await t.tapAt(const Offset(10, 10));
      await settle(t, 10);
      // one officer: his orders, then his own Excel
      final officer = find.byKey(const Key('ro-officer-fx_rohan_ro'));
      await pumpUntil(t, officer);
      await t.ensureVisible(officer);
      await settle(t);
      await t.tap(officer);
      await pumpUntil(t, find.byKey(const Key('ro-officer')));
      expect(find.textContaining('RE-ORD-'), findsWidgets);
      sharedName = null;
      await t.tap(find.byKey(const Key('ro-officer-xlsx')));
      await pumpUntil(t, find.byKey(const Key('file-ready-share')), timeout: const Duration(seconds: 30));
      await t.tap(find.byKey(const Key('file-ready-share')));
      await settle(t, 10);
      expect(sharedName, 'Regional Officer report - FX Rohan Regional.xlsx');
      await t.tapAt(const Offset(10, 10));
      await settle(t, 10);
      router.pop();
      await settle(t, 10);
      // my superiors: the Super Admin above the Zone Officer
      router.push('/account/superiors');
      await pumpUntil(t, find.byKey(const Key('superiors')), timeout: const Duration(seconds: 20));
      expect(find.text('You'), findsWidgets);
    } finally {
      await api.post('auth.php', {'action': 'change_password', 'current_password': temp, 'new_password': zo[1]});   // the seed password back
    }
  });
}
