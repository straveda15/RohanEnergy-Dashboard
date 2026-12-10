// Phase 10 exit test (simulators): the Dashboard, Raw Data and MIS of the app show the figures the web shows for the same filters and role,
// and their exports, edits and uploads work.
//   flutter test integration_test/phase10_flow_test.dart --flavor dev -d <device>
// The figures the web shows are what api.php dash_view / raw_view / outlet_dive and mis.php get answer to a web (cookie) session: the server
// works them out with the web page's own code (proven equal to the page in WebKit by tools/admin_compare/dash_compare.py and mis_compare.py).
// fx_rsuper (Rohan Energy Super Admin): dashboard figures without and with a month picked, Raw Data with a sort, "show more" and one outlet,
// every export (CSV, Excel, Dashboard PDF, Executive Summary PDF, Raw Data PDF); MIS sheets, Edit -> add a row, change two fields, delete
// it, upload a CSV (append) and delete its rows, Excel download. fx_hsuper (HPCL Super Admin; hpcl_c1 would first be asked for a new password): its own dashboard figures, MIS read-only.
// Every row made here is removed at the end.
import 'dart:convert';
import 'dart:io';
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
import 'package:portal/features/auth/application/session_controller.dart';
import 'package:portal/features/files/file_actions.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/mis/mis_data.dart' show misFmt;
import 'package:portal/features/shell/live_updates.dart' show pollIntervalProvider, rootMessengerKey;
import 'package:portal/main.dart' show noRetry;
import 'package:portal/router.dart';

const rsuper = ['fx_rsuper', 'Fixture#2026', 'rohan'];
const hpcl = ['fx_hsuper', 'Fixture#2026', 'hpcl'];   // made by contract_check --fixtures

class FakeSource implements FileSource {
  PickedFile? next;
  @override
  Future<PickedFile?> camera() async => next;
  @override
  Future<PickedFile?> gallery() async => next;
  @override
  Future<PickedFile?> document(List<String> extensions) async => next;
}

/// A web (cookie) session: what the web page is given.
class Web {
  Web._(this.cookie, this.csrf);
  final String cookie, csrf;

  static Future<(int, Map)> _send(String method, Uri url, {Map<String, Object?>? body, String cookie = '', List<Cookie>? got}) async {
    final c = HttpClient();
    final rq = method == 'GET' ? await c.getUrl(url) : await c.postUrl(url);
    rq.headers.contentType = ContentType.json;
    if (cookie.isNotEmpty) rq.headers.set(HttpHeaders.cookieHeader, cookie);
    if (body != null) rq.write(jsonEncode(body));
    final rs = await rq.close();
    got?.addAll(rs.cookies);
    final text = await rs.transform(utf8.decoder).join();
    c.close();
    try {
      return (rs.statusCode, jsonDecode(text) as Map);
    } catch (_) {
      return (rs.statusCode, {'raw': text});
    }
  }

  static Future<Web> login(List<String> a) async {
    final ck = <Cookie>[];
    final (st, j) = await _send('POST', Uri.parse('${apiBase}auth.php'), body: {'action': 'login', 'username': a[0], 'password': a[1], 'org': a[2]}, got: ck);
    if (st != 200 || j['ok'] != true) throw StateError('${a[0]} cannot sign in on the web: $j');
    return Web._('PHPSESSID=${ck.where((x) => x.name == 'PHPSESSID').last.value}', '${j['csrf']}');
  }

  Future<Map> get(String script, Map<String, String> q) async {
    final (st, j) = await _send('GET', Uri.parse('$apiBase$script').replace(queryParameters: q), cookie: cookie);
    if (st != 200) throw StateError('$script ${q['action']}: $st $j');
    return j;
  }

  Future<Map> post(String script, Map<String, Object?> body) async =>
      (await _send('POST', Uri.parse('$apiBase$script?action=${body['action']}'), body: {...body, 'csrf': csrf}, cookie: cookie)).$2;
}

String f(Map<String, Object?> x) => jsonEncode({'m': [], 'z': [], 's': [], 'r': [], 'i': [], 'os': [], 'ps': [], 'q': '', ...x});

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  Future<void> settle(WidgetTester t, [int n = 6]) async {
    for (var i = 0; i < n; i++) {
      await t.pump(const Duration(milliseconds: 100));
    }
  }

  String textOf(WidgetTester t, Finder f) {
    final w = t.widget(f);
    if (w is Text) return w.data ?? w.textSpan?.toPlainText() ?? '';
    if (w is RichText) return w.text.toPlainText();
    return '';
  }

  Future<void> pumpUntil(WidgetTester t, bool Function() ok, String what, {Duration timeout = const Duration(seconds: 40)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      if (ok()) return settle(t);
    }
    final texts = [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data].whereType<String>().take(40).toList();
    fail('Timed out waiting for $what. On screen: $texts');
  }

  Future<void> waitFor(WidgetTester t, Finder f, {Duration timeout = const Duration(seconds: 40)}) =>
      pumpUntil(t, () => f.evaluate().isNotEmpty, f.describeMatch(Plurality.one), timeout: timeout);

  testWidgets('Dashboard, Raw Data and MIS: the web\'s figures for the same filters and role; exports, edits and uploads', (t) async {
    await SecureTokenStore().clear();
    final store = SecureTokenStore();
    final source = FakeSource();
    final saved = <String, Uint8List>{};
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: apiBase, store: store)),
        pollIntervalProvider.overrideWithValue(null),
        fileSourceProvider.overrideWithValue(source),
        fileActionsProvider.overrideWithValue(FileActions(share: (b, n, m, o) async {}, save: (b, n, m) async {
          saved[n] = b;
          return true;
        })),
      ],
    );
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
    final router = container.read(routerProvider);
    final stamp = DateTime.now().millisecondsSinceEpoch % 1000000;
    final mark = 'IT Phase10 $stamp';
    final admin = await Web.login(rsuper);

    Future<void> tap(Finder f, {bool scroll = true}) async {
      rootMessengerKey.currentState?.clearSnackBars();
      await t.pump(const Duration(milliseconds: 300));
      if (scroll) {
        await t.ensureVisible(f);
        await settle(t, 2);
      }
      await t.tap(f);
      await settle(t);
    }

    Future<void> signIn(List<String> a) async {
      await waitFor(t, find.byKey(const Key('login-submit')));
      await settle(t, 8);   // the sign-in page may still be coming in (a tap then hits the page under it)
      await t.tap(find.byKey(Key('login-tab-${a[2]}')));
      await t.pump();
      await t.enterText(find.byKey(const Key('login-username')), a[0]);
      await t.enterText(find.byKey(const Key('login-password')), a[1]);
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 4);
      for (var i = 0; i < 3 && find.byKey(const Key('tab-more')).evaluate().isEmpty; i++) {
        if (find.byKey(const Key('login-submit')).hitTestable().evaluate().isNotEmpty) await t.tap(find.byKey(const Key('login-submit')));
        final end = DateTime.now().add(const Duration(seconds: 15));
        while (DateTime.now().isBefore(end) && find.byKey(const Key('tab-more')).evaluate().isEmpty) {
          await t.pump(const Duration(milliseconds: 200));
        }
      }
      await waitFor(t, find.byKey(const Key('tab-more')));
    }

    /// scrolls the page [list] until [f] is built and on screen (long pages build their parts as they scroll in)
    Future<void> reveal(String list, Finder f) async {
      final sc = find.descendant(of: find.byKey(Key(list)), matching: find.byType(Scrollable)).first;
      for (var i = 0; i < 60 && f.evaluate().isEmpty; i++) {
        await t.drag(sc, const Offset(0, -300));
        await settle(t, 2);
      }
      await t.ensureVisible(f);
      await settle(t);
    }

    /// back to the top of the page [list]: jumps there (a drag past the top bounces on iOS and can start a pull-to-refresh)
    Future<void> toTop(String list, Finder first) async {
      await waitFor(t, find.byKey(Key(list)));
      for (var i = 0; i < 5; i++) {
        final sc = find.descendant(of: find.byKey(Key(list)), matching: find.byType(Scrollable)).first;
        t.state<ScrollableState>(sc).position.jumpTo(0);
        await settle(t, 3);
        if (first.evaluate().isNotEmpty) break;
      }
      await waitFor(t, first);
    }

    /// the MIS search (at the top of the page)
    Future<void> misSearch(String text) async {
      // the keyboard of the last search goes away first, as a user's tap outside does
      FocusManager.instance.primaryFocus?.unfocus();
      await settle(t, 4);
      await toTop('mis', find.byKey(const Key('mis-search')));
      // typed only when the box really holds it (typing while a window closes can go nowhere)
      String inBox() => t.widget<TextField>(find.byKey(const Key('mis-search'))).controller?.text ?? '';
      for (var i = 0; i < 4 && (i == 0 || inBox() != text); i++) {
        await t.tap(find.byKey(const Key('mis-search')));   // as a user does: the box gets the keyboard
        await settle(t, 4);
        await t.enterText(find.byKey(const Key('mis-search')), text);
        await settle(t, 8);
      }
      expect(inBox(), text, reason: 'the MIS search box');
    }

    /// waits until the MIS shows exactly the rows of [q] (the totals line = the server's for that search): nothing is ticked before that
    Future<void> misShows(String q) async {
      final g = await admin.get('mis.php', {'action': 'get', 'per': '100', 'sort': 'desc', 'page': '1', 'q': q});
      final want = '${misFmt(g['total'])} rows · ${misFmt((g['sum'] as Map)['ea'])} EA · ${misFmt((g['sum'] as Map)['litres'])} litres';
      var seen = '-';
      final end = DateTime.now().add(const Duration(seconds: 40));
      while (true) {
        final m = find.byKey(const Key('mis-sum'), skipOffstage: false);   // built, maybe just below the screen
        final box = find.byKey(const Key('mis-search'), skipOffstage: false);
        seen = '${m.evaluate().isEmpty ? '-' : textOf(t, m)} | search box "${box.evaluate().isEmpty ? '-' : t.widget<TextField>(box).controller?.text}"';
        if (seen.startsWith('$want |') || seen.startsWith('$want · ')) break;   // while editing, a hint follows the totals
        if (DateTime.now().isAfter(end)) fail('The MIS is not filtered to "$q" ($want). Shown: $seen');
        await t.pump(const Duration(milliseconds: 200));
      }
      await settle(t, 4);
    }

    /// presses Delete in the confirm window only when it names exactly [n] rows; otherwise Cancel and stop the test.
    /// (A selection made before a search had loaded once deleted a whole page of dev rows: never again.)
    Future<void> confirmDelete(int n) async {
      await waitFor(t, find.byKey(const Key('confirm-ok')));
      final title = 'Delete $n row${n == 1 ? '' : 's'}';
      if (find.text(title).evaluate().isEmpty) {
        await t.tap(find.text('Cancel'));
        await settle(t);
        fail('The delete window does not say "$title": cancelled');
      }
      await tap(find.byKey(const Key('confirm-ok')), scroll: false);
    }

    /// --dart-define=SNAP=1: stays a few seconds on a screen, for screenshots taken from outside
    Future<void> snap() async {
      if (const bool.fromEnvironment('SNAP')) await settle(t, 35);
    }

    Future<void> open(String page) async {
      router.go('/home/$page');
      await settle(t, 10);
    }

    /// the dashboard's tiles = the web's for these filters
    Future<void> sameMetrics(Map v, String who) async {
      final ms = (v['metrics'] as List).cast<Map>();
      expect(ms, isNotEmpty);
      for (final m in ms) {
        final k = Key('metric-${m['key']}-value');
        await pumpUntil(t, () => find.byKey(k).evaluate().isNotEmpty && textOf(t, find.byKey(k)) == '${m['value']}', '$who ${m['label']} = ${m['value']}');
      }
    }

    /// a download: the file-ready sheet with [name]; Save hands over the bytes
    Future<Uint8List> fileReady(bool Function(String) name) async {
      await waitFor(t, find.byKey(const Key('file-ready-name')), timeout: const Duration(seconds: 90));
      final n = textOf(t, find.byKey(const Key('file-ready-name')));
      expect(name(n), isTrue, reason: 'file name $n');
      await t.tap(find.byKey(const Key('file-ready-save')));
      await settle(t, 8);
      expect(saved[n], isNotNull, reason: '$n saved');
      await t.tapAt(const Offset(20, 80));   // close the sheet
      await settle(t, 8);
      return saved[n]!;
    }

    Future<Uint8List> export(String item, bool Function(String) name) async {
      await tap(find.byKey(const Key('dash-export')));
      await tap(find.byKey(Key('exp-$item')), scroll: false);
      return fileReady(name);
    }

    bool isPdf(Uint8List b) => b.length > 500 && ascii.decode(b.sublist(0, 4), allowInvalid: true) == '%PDF';
    bool isZip(Uint8List b) => b.length > 500 && b[0] == 0x50 && b[1] == 0x4B;

    try {
      // ── fx_rsuper: the dashboard as the web shows it ──
      await signIn(rsuper);
      await waitFor(t, find.byKey(const Key('dashboard')));
      final v0 = await admin.get('api.php', {'action': 'dash_view', 'f': f({})});
      await sameMetrics(v0, 'all months');
      await snap();
      await reveal('dashboard', find.byKey(const Key('chart-product')));
      await snap();
      await reveal('dashboard', find.byKey(const Key('chart-heatmap')));
      await snap();
      await reveal('dashboard', find.text('${(v0['top'] as Map)['count_text']}'));
      await toTop('dashboard', find.byKey(const Key('metric-mtd')));

      // pick the newest month: the tiles, the targets and the filtered-data count follow, as on the web
      final month = '${((v0['filters'] as Map)['months'] as List).cast<Map>().first['value']}';
      await tap(find.byKey(const Key('dash-f-m')));
      await tap(find.byKey(Key('pick-$month')));
      await tap(find.byKey(const Key('pick-done')), scroll: false);
      final v1 = await admin.get('api.php', {'action': 'dash_view', 'f': f({'m': [month]})});
      await sameMetrics(v1, month);
      await snap();
      if (v1['targets'] != null) expect(find.byKey(const Key('dash-targets')), findsOneWidget);
      await reveal('dashboard', find.text('${v1['raw_count_text']}'));
      await snap();
      await toTop('dashboard', find.byKey(const Key('metric-mtd')));

      // a tile's Excel and the dashboard's exports (the PDFs are made on the phone; the Executive Summary from the server's page)
      await tap(find.descendant(of: find.byKey(const Key('metric-mtd')), matching: find.byType(IconButton)));
      expect(isZip(await fileReady((n) => n.endsWith('.xlsx'))), isTrue);
      expect(isZip(await export('full', (n) => n.endsWith('.xlsx') && n.contains('Dashboard-Report'))), isTrue);
      final csvB = await export('dcsv', (n) => n == 'HPCL_Dashboard_Summary.csv');
      expect(csvB.sublist(0, 3), [0xEF, 0xBB, 0xBF]);   // the BOM, as the web's file
      expect(utf8.decode(csvB.sublist(3)).split('\n').first, 'Outlet,State,District,Regional Office,Sales Area,Zone,EA,Volume (L)');
      expect(isPdf(await export('exec', (n) => n == 'HPCL_DEF_Executive_Summary.pdf')), isTrue);
      expect(isPdf(await export('dpdf', (n) => n == 'HPCL_Dashboard.pdf')), isTrue);

      // ── Raw Data: the same rows, sorted by a tap, more rows, one outlet ──
      await open('rawdata');
      await waitFor(t, find.byKey(const Key('raw-count')));
      final r0 = await admin.get('api.php', {'action': 'raw_view', 'f': f({'m': [month]}), 'sort': 'date', 'dir': '-1', 'limit': '300'});
      expect(textOf(t, find.byKey(const Key('raw-count'))), r0['count_text']);
      await snap();
      await tap(find.byKey(const Key('raw-sort-vol')));
      final r1 = await admin.get('api.php', {'action': 'raw_view', 'f': f({'m': [month]}), 'sort': 'vol', 'dir': '1', 'limit': '300'});
      final cols = [for (final c in (r1['cols'] as List).cast<Map>()) '${c['key']}'];
      final first = ((r1['rows'] as List).first as Map)['cells'] as List;
      await pumpUntil(t, () => find.descendant(of: find.byKey(const Key('raw-row-0')), matching: find.text('${first[cols.indexOf('vol')]}')).evaluate().isNotEmpty, 'smallest volume first');
      expect(find.descendant(of: find.byKey(const Key('raw-row-0')), matching: find.text('${first[cols.indexOf('outlet')]}')), findsOneWidget);
      if (r1['more_text'] != null) {
        final r2 = await admin.get('api.php', {'action': 'raw_view', 'f': f({'m': [month]}), 'sort': 'vol', 'dir': '1', 'limit': '800'});
        final more = find.byKey(const Key('raw-more-500'));
        for (var i = 0; i < 40 && more.evaluate().isEmpty; i++) {
          await t.drag(find.byKey(const Key('raw-list')), const Offset(0, -3000));
          await settle(t, 2);
        }
        await tap(more);
        await pumpUntil(t, () => r2['more_text'] == null ? find.byKey(const Key('raw-more')).evaluate().isEmpty : find.text('${r2['more_text']}').evaluate().isNotEmpty, 'show 500 more');
        await t.drag(find.byKey(const Key('raw-list')), const Offset(0, 200000));
        await settle(t);
      }
      final outlet = '${first[cols.indexOf('outlet')]}';
      final dive = await admin.get('api.php', {'action': 'outlet_dive', 'f': f({'m': [month]}), 'name': outlet});
      await tap(find.descendant(of: find.byKey(const Key('raw-row-0')), matching: find.text(outlet)));
      await waitFor(t, find.byKey(const Key('outlet-dive')));
      await snap();
      expect(find.text('${dive['meta']}'), findsOneWidget);
      for (final c in (dive['cards'] as List).cast<Map>()) {
        expect(find.descendant(of: find.byKey(const Key('outlet-dive')), matching: find.text('${c['value']}')), findsWidgets, reason: '${c['label']}');
      }
      await t.tapAt(const Offset(20, 60));
      await settle(t, 8);
      final rcsv = utf8.decode((await export('rcsv', (n) => n == 'HPCL_Raw_Data.csv')).sublist(3));
      expect(rcsv.split('\n').length, (r0['count'] as num).toInt() + 1);
      expect(isZip(await export('rxlsx', (n) => n.endsWith('.xlsx'))), isTrue);
      expect(isPdf(await export('rpdf', (n) => n == 'HPCL_Raw_Data.pdf')), isTrue);
      await tap(find.byKey(const Key('dash-f-reset')));

      // ── MIS: the figures, the reports, editing, upload, download ──
      await open('mis');
      await waitFor(t, find.byKey(const Key('mis-title')));
      final g0 = await admin.get('mis.php', {'action': 'get', 'per': '100', 'sort': 'desc', 'page': '1', 'lists': '1'});
      String sum(Map g) => '${misFmt(g['total'])} rows · ${misFmt((g['sum'] as Map)['ea'])} EA · ${misFmt((g['sum'] as Map)['litres'])} litres';
      await pumpUntil(t, () => textOf(t, find.byKey(const Key('mis-sum'))) == sum(g0), 'MIS totals = the web\'s');
      expect(textOf(t, find.byKey(const Key('mis-title'))), g0['title']);
      await snap();
      await reveal('mis', find.byKey(const Key('mis-page')));
      expect(textOf(t, find.byKey(const Key('mis-page'))), 'Page ${g0['page']} of ${g0['pages']}');
      await toTop('mis', find.byKey(const Key('mis-title')));
      await tap(find.byKey(const Key('mis-sheet-2')));
      await waitFor(t, find.byKey(const Key('mis-pivot-a')));
      await snap();
      final p3 = (((await admin.get('mis.php', {'action': 'get', 'per': '100', 'pivots': '1'}))['pivots'] as Map)['3'] as Map)['rows'] as List;
      final grand = (p3.cast<Map>()).lastWhere((o) => o['k'] == 'grand');
      expect(find.descendant(of: find.byKey(const Key('mis-pivot-a')), matching: find.text(misFmt(grand['t']))), findsOneWidget);
      await tap(find.byKey(const Key('mis-sheet-4')));
      await waitFor(t, find.byKey(const Key('mis-pivot-d')));
      await tap(find.byKey(const Key('mis-sheet-1')));
      await waitFor(t, find.byKey(const Key('mis-edit')));

      // Edit -> + Add row -> fill two fields (saved at once) -> delete it
      await tap(find.byKey(const Key('mis-edit')));
      await tap(find.byKey(const Key('mis-add')));
      await waitFor(t, find.byKey(const Key('mis-row-sheet')));
      await snap();
      await tap(find.byKey(const Key('mis-field-o')));
      await t.enterText(find.byKey(const Key('mis-field-input')), '$mark added');
      await tap(find.byKey(const Key('mis-field-save')), scroll: false);
      await waitFor(t, find.text('$mark added'));
      await tap(find.byKey(const Key('mis-field-e')));
      await t.enterText(find.byKey(const Key('mis-field-input')), '12');
      await tap(find.byKey(const Key('mis-field-save')), scroll: false);
      await waitFor(t, find.descendant(of: find.byKey(const Key('mis-row-sheet')), matching: find.text('12')));
      final added = ((await admin.get('mis.php', {'action': 'get', 'per': '100', 'q': '$mark added'}))['rows'] as List).cast<Map>();
      expect(added.length, 1);
      expect(added.first['e'], 12);
      await t.tapAt(const Offset(20, 80));
      await settle(t, 8);
      await misSearch('$mark added');
      await misShows('$mark added');
      final id = added.first['id'];
      await reveal('mis', find.byKey(Key('mis-chk-$id')));   // the rows are below the search box
      await tap(find.byKey(Key('mis-chk-$id')));
      await tap(find.byKey(const Key('mis-delsel')));
      await confirmDelete(1);
      await waitFor(t, find.text('1 row deleted'));
      expect((await admin.get('mis.php', {'action': 'get', 'per': '100', 'q': '$mark added'}))['total'], 0);

      // Upload Excel (a CSV here): read on the server, the window, append, then delete those rows
      String line(String o, int ea) => '2026-12-05,HPCL Retail Outlet,$o,,BHOPAL,BHOPAL,Madhya Pradesh,BHOPAL RETAIL SA,BHOPAL RET RO,Central Zone,HP DEF - 1X20L,$ea,${ea * 20}';
      final csvUp = 'Date,Sale Type ( HPCL Retail Outlet /Bazaar,Retail Outlet Name / Bazaar Direct Customer,SAP Code,Location /Address,District,State,Sales Area,Regional Office,Zone,Item Name,Volume in EA,Volume in Litres\n'
          '${line('$mark upload A', 5)}\n${line('$mark upload B', 7)}\n';
      source.next = PickedFile('it_phase10.csv', Uint8List.fromList(utf8.encode(csvUp)));
      await misSearch('');
      await tap(find.byKey(const Key('mis-upload')));
      await waitFor(t, find.byKey(const Key('mis-upload-sheet')));
      await snap();
      expect(find.text('Import 2 rows'), findsOneWidget);
      expect(find.text('$mark upload A'), findsOneWidget);
      await tap(find.byKey(const Key('mis-up-append')));
      await tap(find.byKey(const Key('mis-up-go')), scroll: false);
      await waitFor(t, find.text('2 rows imported'));
      await pumpUntil(t, () => find.byKey(const Key('mis-upload-sheet'), skipOffstage: false).evaluate().isEmpty, 'the upload window closed');
      await settle(t, 10);   // the page clears its search and reloads after an import (as the web does)
      expect((await admin.get('mis.php', {'action': 'get', 'per': '100', 'q': '$mark upload'}))['total'], 2);
      await misSearch('$mark upload');
      await misShows('$mark upload');
      await reveal('mis', find.byKey(const Key('mis-chk-all')));
      await pumpUntil(t, () => find.text('$mark upload B').evaluate().isNotEmpty && find.text('$mark upload A').evaluate().isNotEmpty, 'the two uploaded rows');
      await tap(find.byKey(const Key('mis-chk-all')));
      await tap(find.byKey(const Key('mis-delsel')));
      await confirmDelete(2);
      await waitFor(t, find.text('2 rows deleted'));
      expect((await admin.get('mis.php', {'action': 'get', 'per': '100', 'q': mark}))['total'], 0);
      await tap(find.byKey(const Key('mis-edit')));

      // the Excel workbook (the original layout, current figures)
      await misSearch('');
      await settle(t, 10);
      await tap(find.byKey(const Key('mis-download')));
      expect(isZip(await fileReady((n) => n.endsWith('.xlsx'))), isTrue);
      await container.read(sessionProvider.notifier).signOut();

      // ── fx_hsuper (HPCL Super Admin): its own dashboard figures; the MIS is read-only ──
      final hw = await Web.login(hpcl);
      await signIn(hpcl);
      await open('dashboard');
      await waitFor(t, find.byKey(const Key('dashboard')));
      await tap(find.byKey(const Key('dash-f-reset')));
      await sameMetrics(await hw.get('api.php', {'action': 'dash_view', 'f': f({})}), 'fx_hsuper');
      await open('mis');
      await waitFor(t, find.byKey(const Key('mis-role')));
      expect(find.descendant(of: find.byKey(const Key('mis-role')), matching: find.text('View & download only')), findsOneWidget);
      expect(find.byKey(const Key('mis-edit')), findsNothing);
      expect(find.byKey(const Key('mis-upload')), findsNothing);
      final hg = await hw.get('mis.php', {'action': 'get', 'per': '100', 'sort': 'desc', 'page': '1', 'lists': '1'});
      await pumpUntil(t, () => find.byKey(const Key('mis-sum'), skipOffstage: false).evaluate().isNotEmpty && textOf(t, find.byKey(const Key('mis-sum'), skipOffstage: false)) == sum(hg), 'fx_hsuper MIS totals');
      await container.read(sessionProvider.notifier).signOut();
    } finally {
      // nothing made here stays: every MIS row with the mark
      await admin.post('mis.php', {'action': 'delete_rows', 'all': true, 'filter': {'month': '', 'zone': '', 'state': '', 'q': mark}});
    }
  });
}
