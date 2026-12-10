// Phase 11 exit test (simulators): entries made and approved in the app are the same on the web.
//   flutter test integration_test/phase11_flow_test.dart --flavor dev -d <device> --dart-define=SA_PASS=...
// fx_entry (Data Entry operator, made by contract_check --fixtures): two entries through the form and the queue -> the web's "my_pending" holds
// them with the same fields; one is edited in My submissions; a file is read into the preview (and cancelled). fx_rsuper (Rohan Energy Super
// Admin) approves one and rejects the other through the web's own API (the web's Pending approvals card has been hidden since 16 Nov 2026, so
// the app has none either); the operator sees the rejection, fixes the entry (sent again for approval), then deletes it. In the Admin tab
// fx_rsuper finds the approved entry in All entries (the web's table for the same search), adds an entry, edits it, writes a note and deletes it.
// Every row made here is removed at the end (MIS rows by the run's mark; pending entries by the operator). The approved submission stays in
// the operator's history: the web has no way to remove it
// (docs/regression-checklist.md has the one-line dev-database clean-up).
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
import 'package:portal/features/entry/entry_data.dart' show localToday;
import 'package:portal/features/entry/entry_notice.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/shell/live_updates.dart' show pollIntervalProvider, rootMessengerKey;
import 'package:portal/main.dart' show noRetry;
import 'package:portal/router.dart';

const rsuper = ['fx_rsuper', 'Fixture#2026', 'rohan'];
const entryOp = ['fx_entry', 'Fixture#2026', 'rohan'];   // made by contract_check --fixtures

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

  testWidgets('Data Entry and the Admin tab: entries made and approved in the app are the same on the web', (t) async {
    await SecureTokenStore().clear();
    final store = SecureTokenStore();
    final source = FakeSource();
    final container = ProviderContainer(
      retry: noRetry,
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: apiBase, store: store)),
        pollIntervalProvider.overrideWithValue(null),
        fileSourceProvider.overrideWithValue(source),
      ],
    );
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
    final router = container.read(routerProvider);
    final stamp = DateTime.now().millisecondsSinceEpoch % 1000000;
    final mark = 'IT P11 $stamp';
    final admin = await Web.login(rsuper);
    final op = await Web.login(entryOp);
    final today = localToday();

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
      await settle(t, 8);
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

    Future<void> open(String page) async {
      router.go('/home/$page');
      await settle(t, 10);
    }

    /// scrolls the page [list] until [f] is built, then onto the screen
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
    Future<void> toTop(String list) async {
      final sc = find.descendant(of: find.byKey(Key(list)), matching: find.byType(Scrollable)).first;
      t.state<ScrollableState>(sc).position.jumpTo(0);
      await settle(t, 4);
    }

    Future<void> type(String key, String text) async {
      await t.ensureVisible(find.byKey(Key(key)));
      await settle(t, 2);
      await t.enterText(find.byKey(Key(key)), text);
      await settle(t, 3);
      FocusManager.instance.primaryFocus?.unfocus();   // as tabbing out on the web (a look-up may follow)
      await settle(t, 6);
    }

    Future<void> choose(String key, String option) async {
      await tap(find.byKey(Key(key)));
      await waitFor(t, find.text(option));
      await t.tap(find.text(option).last);
      await settle(t, 6);
    }

    Future<void> toast(String text) => waitFor(t, find.text(text));

    /// the operator's submissions on the web with this run's mark
    Future<List<Map>> mine() async => [
          for (final d in ((await op.get('api.php', {'action': 'my_pending'}))['data'] as List).cast<Map>())
            if ('${d['outlet']}'.startsWith(mark)) d,
        ];
    Future<Map> mineOf(String outlet) async => (await mine()).firstWhere((d) => d['outlet'] == outlet);

    /// the web's Admin tab table for a search
    Future<Map> adminView(String q) => admin.get('api.php', {'action': 'admin_view', 'f': f({'q': q}), 'limit': '300'});
    Future<Map?> adminRow(String outlet) async {
      final v = await adminView(mark);
      return (v['rows'] as List).cast<Map>().where((r) => r['outlet'] == outlet).firstOrNull;
    }

    /// the line of the Admin tab's table that shows [outlet]
    int lineOf(String outlet) {
      for (var i = 0; i < 300; i++) {
        final row = find.byKey(Key('admin-row-$i'));
        if (row.evaluate().isEmpty) break;
        if (find.descendant(of: row, matching: find.text(outlet)).evaluate().isNotEmpty) return i;
      }
      return -1;
    }

    final form = await op.get('api.php', {'action': 'entry_form', 'page': 'entry'});
    final fm = form['form'] as Map;
    final state = '${(fm['states'] as List).first}';
    final ro = '${((fm['state_ro'] as Map)[state] as List).first}';
    final zones = (fm['zones'] as List).cast<String>();
    final zone = zones.contains((fm['state_zone'] as Map)[state]) ? '${(fm['state_zone'] as Map)[state]}' : zones.first;
    final item = '${(fm['items'] as List).first}';

    try {
      // ── fx_entry: two entries through the form and the queue ──
      await signIn(entryOp);
      await waitFor(t, find.byKey(const Key('entry')));   // Data Entry is the operator's first page, as on the web
      expect(textOf(t, find.byKey(const Key('e-date-text'))), today);
      for (final (name, ea) in [('$mark A', 3), ('$mark B', 2)]) {
        await type('e-outlet', name);
        await choose('e-state', state);
        await choose('e-ro', ro);
        await choose('e-zone', zone);
        await choose('e-item', item);
        await type('e-ea', '$ea');
        expect(t.widget<TextField>(find.byKey(const Key('e-vol'))).controller?.text, '${ea * 20}');
        await tap(find.byKey(const Key('entry-add-queue')));
      }
      await waitFor(t, find.byKey(const Key('entry-queue-1')));
      await tap(find.byKey(const Key('entry-queue-submit')));
      await toast('2 entries submitted for approval');
      var ms = await mine();
      expect(ms.length, 2, reason: 'the web holds both submissions');
      for (final (name, ea) in [('$mark A', 3), ('$mark B', 2)]) {
        final d = ms.firstWhere((d) => d['outlet'] == name);
        expect([d['date'].toString().substring(0, 10), d['state'], d['ro'], d['zone'], d['item'], d['ea'], d['vol'], d['status']],
            [today, state, ro, zone, item, ea, ea * 20, 'pending'], reason: name);
      }
      final idA = (await mineOf('$mark A'))['id'] as int, idB = (await mineOf('$mark B'))['id'] as int;

      // My submissions: edit B
      await reveal('entry', find.byKey(Key('mine-edit-$idB')));
      await tap(find.byKey(Key('mine-edit-$idB')));
      await waitFor(t, find.byKey(const Key('edit-vol')));
      await t.enterText(find.byKey(const Key('edit-vol')), '55');
      await tap(find.byKey(const Key('edit-save')));
      await toast('Entry updated');
      expect((await mineOf('$mark B'))['vol'], 55);

      // a file read into the preview: the server reads it as the web does; nothing is sent (Cancel)
      source.next = PickedFile('it.csv', Uint8List.fromList(utf8.encode('Date,Retail Outlet Name,State,Zone,Regional Office,Item Name,Volume in EA,Volume in Litres\n'
          '$today,$mark U,$state,$zone,$ro,$item,1,20\n')));
      await tap(find.byKey(const Key('entry-upload')));
      await waitFor(t, find.text('File preview (1 rows)'));
      expect(find.text('$mark U'), findsOneWidget);
      await tap(find.byKey(const Key('entry-upload-cancel')));
      expect(find.textContaining('File preview'), findsNothing);
      expect((await mine()).length, 2);

      // ── fx_rsuper approves A and rejects B (the web's own API) ──
      expect((await admin.post('api.php', {'action': 'approve', 'id': idA, 'comment': 'IT fine'}))['ok'], true);
      expect((await admin.post('api.php', {'action': 'reject', 'id': idB, 'reason': 'IT wrong volume'}))['ok'], true);

      // the operator sees it when the page loads again (the web: loadMyPending)
      await open('dashboard');
      await open('entry');
      await waitFor(t, find.byKey(const Key('entry-notice')));
      expect(EntryNotice.shown, contains('IT wrong volume'));
      await tap(find.byKey(const Key('entry-notice-close')), scroll: false);
      await reveal('entry', find.byKey(Key('mine-$idA')));
      expect(find.descendant(of: find.byKey(Key('mine-$idA')), matching: find.text('APPROVED')), findsOneWidget);
      expect(find.byKey(Key('mine-edit-$idA')), findsNothing);
      await reveal('entry', find.byKey(Key('mine-edit-$idB')));
      expect(find.descendant(of: find.byKey(Key('mine-$idB')), matching: find.text('Reason: IT wrong volume')), findsOneWidget);
      await tap(find.byKey(Key('mine-edit-$idB')));
      await waitFor(t, find.text('Edit & resubmit'));
      await t.enterText(find.byKey(const Key('edit-vol')), '40');
      await tap(find.byKey(const Key('edit-save')));
      await toast('Entry corrected & resubmitted for approval');
      final b = await mineOf('$mark B');
      expect([b['status'], b['vol']], ['pending', 40]);
      await reveal('entry', find.byKey(Key('mine-delete-$idB')));
      await tap(find.byKey(Key('mine-delete-$idB')));
      await waitFor(t, find.text('This submission will be permanently removed.'));
      await tap(find.byKey(const Key('confirm-ok')), scroll: false);
      await toast('Submission deleted');
      expect((await mine()).map((d) => d['outlet']), ['$mark A']);
      await container.read(sessionProvider.notifier).signOut();

      // ── fx_rsuper: the Admin tab ──
      await signIn(rsuper);
      await open('admin');
      await waitFor(t, find.byKey(const Key('admin')));
      await reveal('admin', find.byKey(const Key('dash-search')));
      await t.enterText(find.byKey(const Key('dash-search')), mark);
      await settle(t, 10);
      final v = await adminView(mark);
      expect(v['count'], 1, reason: 'the approved entry is a row of the MIS');
      await pumpUntil(t, () => find.byKey(const Key('admin-count')).evaluate().isNotEmpty && textOf(t, find.byKey(const Key('admin-count'))) == '${v['count_text']}',
          'the web\'s count ${v['count_text']}');
      await waitFor(t, find.text('$mark A'));
      final cellsA = ((v['rows'] as List).first as Map)['cells'] as List;
      for (final c in cellsA.where((c) => '$c'.isNotEmpty)) {
        expect(find.descendant(of: find.byKey(Key('admin-row-${lineOf('$mark A')}')), matching: find.text('$c')), findsWidgets, reason: 'cell $c as on the web');
      }

      // add an entry (any date may be chosen; today stays)
      await toTop('admin');
      await waitFor(t, find.byKey(const Key('a-outlet')));
      await type('a-outlet', '$mark C');
      await choose('a-state', state);
      await choose('a-ro', ro);
      await choose('a-zone', zone);
      await choose('a-item', item);
      await type('a-ea', '4');
      await tap(find.byKey(const Key('admin-add-queue')));
      await tap(find.byKey(const Key('admin-queue-submit')));
      await toast('1 entry added to the MIS');
      final c = await adminRow('$mark C');
      expect(c, isNotNull, reason: 'the web shows the new entry');
      final rc = c!['row'] as Map;
      expect([rc['date'], rc['state'], rc['ro'], rc['zone'], rc['item'], rc['ea'], rc['vol']], [today, state, ro, zone, item, 4, 80]);

      // edit it
      await pumpUntil(t, () => lineOf('$mark C') >= 0, 'the new entry in the table');
      await tap(find.byKey(Key('admin-edit-${lineOf('$mark C')}')));
      await waitFor(t, find.byKey(const Key('edit-vol')));
      await t.enterText(find.byKey(const Key('edit-vol')), '90');
      await tap(find.byKey(const Key('edit-save')));
      await toast('Entry updated');
      expect(((await adminRow('$mark C'))!['row'] as Map)['vol'], 90);

      // a note
      await pumpUntil(t, () => lineOf('$mark C') >= 0, 'the entry after the edit');
      await tap(find.byKey(Key('admin-note-${lineOf('$mark C')}')));
      await t.enterText(find.byKey(const Key('dialog-input')), '$mark note');
      await tap(find.byKey(const Key('dialog-ok')), scroll: false);
      await toast('Note saved');
      expect((await adminRow('$mark C'))!['notes'], '$mark note');

      // delete it: the window is for this one entry
      await pumpUntil(t, () => lineOf('$mark C') >= 0, 'the entry after the note');
      await tap(find.byKey(Key('admin-delete-${lineOf('$mark C')}')));
      await waitFor(t, find.text('This entry will be permanently removed from the database.'));
      await tap(find.byKey(const Key('confirm-ok')), scroll: false);
      await toast('Entry deleted');
      expect(await adminRow('$mark C'), isNull);
      expect(await adminRow('$mark A'), isNotNull);

      await t.enterText(find.byKey(const Key('dash-search')), '');
      await settle(t, 6);
      await container.read(sessionProvider.notifier).signOut();
    } finally {
      // nothing made here stays: the MIS rows with the mark, the operator's open submissions with the mark
      await admin.post('mis.php', {'action': 'delete_rows', 'all': true, 'filter': {'month': '', 'zone': '', 'state': '', 'q': mark}});
      for (final d in await mine()) {
        if (d['status'] != 'approved') await op.post('api.php', {'action': 'delete_pending', 'id': d['id']});
      }
    }
  });
}
