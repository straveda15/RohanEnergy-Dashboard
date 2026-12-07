// Phase 6 exit test (simulators): the Sales Order / Tax Invoice and the live badges, against the local dev portal.
//   flutter test integration_test/documents_flow_test.dart --flavor dev -d <device>
// Signs in as fx_rohan_ro and places an order (the app's way); fx_hsuper approves it the web's way (cookies) while the order page is open: the page
// and the My Orders badge must follow by themselves (the web's 10 s check). The PDFs are drawn by the phone's own PDF engine (printing / PdfPreview);
// the native share sheet and "save as" dialog are replaced by recorders (they are tried by hand, and on real phones in Phase 12).
// That the server's PDF is the web's PDF is checked by tools/contract_check (token mode) and tools/doc_compare.
// Leaves an approved order in the dev database (main/dev/mac/reset.sh clears it).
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
import 'package:portal/features/files/documents_section.dart';
import 'package:portal/main.dart' show noRetry;
import 'package:portal/router.dart';

const placer = ['fx_rohan_ro', 'Fixture#2026', 'rohan'];
const approver = ['fx_hsuper', 'Fixture#2026', 'hpcl'];
const sap = '41000048';

/// The same document made twice differs only in its creation date and file ID.
String canon(List<int> pdf) => latin1
    .decode(pdf)
    .replaceAll(RegExp(r'/CreationDate \(D:[^)]*\)'), '')
    .replaceAll(RegExp(r'/ID \[ <[0-9A-F]+> <[0-9A-F]+> \]'), '');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  final marker = 'itest-docs-${DateTime.now().millisecondsSinceEpoch}';
  final shown = <String, Uint8List>{};
  String? shared, saved;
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

  testWidgets('order approved on the web -> the open page follows by itself; Sales Order and Tax Invoice drawn, shared, saved', (t) async {
    await SecureTokenStore().clear();
    final store = SecureTokenStore();
    final real = ProviderContainer().read(docActionsProvider);   // the real viewer (the phone's PDF engine)
    container = ProviderContainer(retry: noRetry, overrides: [
      tokenStoreProvider.overrideWithValue(store),
      apiClientProvider.overrideWithValue(ApiClient(baseUrl: apiBase, store: store)),
      docActionsProvider.overrideWithValue(DocActions(
        viewer: (b, name) {
          shown[name] = b;
          return real.viewer(b, name);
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
    ]);
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
    await pumpUntil(t, find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(const Key('login-tab-rohan')));
    await t.pump();
    await t.enterText(find.byKey(const Key('login-username')), placer[0]);
    await t.enterText(find.byKey(const Key('login-password')), placer[1]);
    await t.tap(find.byKey(const Key('login-submit')));
    await pumpUntil(t, find.byKey(const Key('tab-more')), gone: find.byKey(const Key('login-submit')));
    final api = container.read(apiClientProvider);
    int badge(String id) => int.tryParse((find.byKey(Key('$id-badge')).evaluate().firstOrNull?.widget as Text?)?.data ?? '') ?? 0;
    final pendingBefore = (((await api.get('orders.php', {'action': 'meta'}))['counts'] as Map)['pending'] as Map)['count'] as int;

    // place an order the app's way (two products: the 20 L with FOC and the 5 L in cartons)
    final q = (await api.post('orders.php', {'action': 'quote', 'sap_code': sap, 'items': [{'item': 'HP DEF - 1X20L', 'qty': 100}, {'item': 'HP DEF - 1X5L', 'qty': 15}]}))['quote'] as Map;
    final placed = (await api.post('orders.php', {
      'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': marker, 'submit': true, 'client_ref': 'docs${DateTime.now().microsecondsSinceEpoch}',
      'items': [for (final l in (q['lines'] as List)) {'item': (l as Map)['item'], 'ea': l['paid']}],
    }))['order'] as Map;
    final id = placed['id'] as int;

    // the My Orders badge follows within one check, without any tap (the web's 10 s poll)
    final end = DateTime.now().add(const Duration(seconds: 25));
    while (badge('myorders') != pendingBefore + 1 && DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 200));
    }
    expect(badge('myorders'), pendingBefore + 1, reason: 'My Orders badge = pending orders, updated by the live check');

    // open the order: pending, no documents yet
    container.read(routerProvider).push('/order/$id');
    await pumpUntil(t, find.byKey(const Key('order-detail')));
    expect(find.byKey(const Key('documents')), findsNothing);

    // the HPCL Super Admin approves it the web's way (cookie session) while the page is open
    final r = await api.raw('POST', 'auth.php', query: {'action': 'login'}, body: {'action': 'login', 'username': approver[0], 'password': approver[1], 'org': approver[2]});
    final cookie = 'PHPSESSID=${r.phpSession}', csrf = '${r.json['csrf']}';
    final seen = (await api.raw('GET', 'orders.php', query: {'action': 'get', 'id': '$id'}, cookie: cookie)).json['order']['updated_at'];
    final ap = await api.raw('POST', 'orders.php', query: {'action': 'approve'}, cookie: cookie, body: {'action': 'approve', 'id': id, 'csrf': csrf, 'seen_updated_at': seen});
    expect(ap.status, 200, reason: '${ap.json}');

    // the open page follows by itself (approved), and now has the Documents card
    await pumpUntil(t, find.text('Approved'), timeout: const Duration(seconds: 25));
    final scroll = find.descendant(of: find.byKey(const Key('order-detail')), matching: find.byType(Scrollable)).first;
    Future<void> show(Finder f) async {
      if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 300, scrollable: scroll);
      await t.ensureVisible(f);
      await settle(t, 8);
    }
    await show(find.byKey(const Key('documents')));

    for (final doc in ['so', 'invoice']) {
      await show(find.byKey(Key('doc-open-$doc')));
      await t.tap(find.byKey(Key('doc-open-$doc')));
      await pumpUntil(t, find.byKey(const Key('doc-name')), gone: find.byKey(const Key('order-detail')));
      final name = (t.widget(find.byKey(const Key('doc-name'))) as Text).data!;
      expect(name, doc == 'so' ? 'M S IBRAHIM ALI IMDAD ALI KHAJURI.pdf' : startsWith('Tax Invoice RETI '));
      // the phone's PDF engine draws the page
      await pumpUntil(t, find.descendant(of: find.byKey(const Key('pdf-preview')), matching: find.byType(Image)), timeout: const Duration(seconds: 20));
      // what the app shows is the server's document for this order (the web's own PDF: contract_check)
      final pdf = shown[name]!;
      expect(latin1.decode(pdf.sublist(0, 8)), '%PDF-1.3');
      final again = await api.download('orders.php', {'action': 'doc_pdf', 'id': id, 'doc': doc});
      expect(canon(pdf), canon(again.bytes), reason: '$doc: the same document as the server makes');
      // share and save hand over exactly that file
      await t.tap(find.byTooltip('Share'));
      await settle(t);
      expect(shared, name);
      expect(sharedBytes, pdf);
      await t.tap(find.byKey(const Key('doc-save')));
      await pumpUntil(t, find.text('$name saved'));
      expect(saved, name);
      container.read(routerProvider).pop();
      await pumpUntil(t, find.byKey(const Key('order-detail')), gone: find.byKey(const Key('doc-name')));
    }
  });
}
