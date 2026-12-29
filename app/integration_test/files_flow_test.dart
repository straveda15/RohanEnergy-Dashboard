// Phase 5 exit test (simulators): files and returns against the local dev portal.
//   flutter test integration_test/files_flow_test.dart --flavor dev -d <device>
// The phone's camera / photo / file pickers are replaced by a fake that hands over generated files (the real pickers are checked on real
// phones in Phase 7). Signs in as fx_rohan_ro; fx_hsuper approves and the super admin decides the return, the web's way (cookies).
// Leaves a delivered, returned order in the dev database (main/dev/mac/reset.sh clears it).
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dio/io.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/config/flavor.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/files_section.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/orders/data/order_models.dart';
import 'package:portal/features/orders/presentation/order_detail_page.dart';
import 'package:portal/main.dart' show noRetry;
import 'package:portal/router.dart';

const placer = ['fx_rohan_ro', 'Fixture#2026', 'rohan'];
const approver = ['fx_hsuper', 'Fixture#2026', 'hpcl'];
/// superadmin's dev password: the kit's, unless --dart-define=SA_PASS=… says otherwise (docs/TEST-ACCOUNTS.md).
const superadmin = ['superadmin', String.fromEnvironment('SA_PASS', defaultValue: 'Admin#12345'), 'rohan'];
const sap = '41000048';

class FakeSource implements FileSource {
  PickedFile? next;
  @override
  Future<PickedFile?> camera() async => next;
  @override
  Future<PickedFile?> gallery() async => next;
  @override
  Future<PickedFile?> document(List<String> extensions) async => next;
}

/// The real network, with an upload that can be cut: 'before' (never reaches the server) or 'after' (the server saves it, the answer is lost).
class CutUploads implements HttpClientAdapter {
  final _real = IOHttpClientAdapter();
  String cut = '';
  int uploads = 0;
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final up = o.data is FormData || '${o.queryParameters['action']}'.startsWith('upload_');
    if (up && cut == 'before') {
      cut = '';
      throw DioException.connectionError(requestOptions: o, reason: 'test: no connection');
    }
    final r = await _real.fetch(o, s, c);
    if (up) uploads++;
    if (up && cut == 'after') {
      cut = '';
      await r.stream.drain<void>();
      throw DioException.connectionError(requestOptions: o, reason: 'test: answer lost');
    }
    return r;
  }

  @override
  void close({bool force = false}) => _real.close(force: force);
}

Uint8List photo(int w, int h) {
  final im = img.Image(width: w, height: h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      im.setPixelRgb(x, y, (x * 7 + y * 13) % 256, (x * x + y) % 256, (x ^ y) % 256);
    }
  }
  return Uint8List.fromList(img.encodeJpg(im, quality: 95));
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  late ProviderContainer container;
  final source = FakeSource();
  final net = CutUploads();
  List<int>? opened;
  final marker = 'itest-files-${DateTime.now().millisecondsSinceEpoch}';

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
    final shown = [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data].whereType<String>().take(40).toList();
    fail('Timed out waiting for ${f.describeMatch(Plurality.one)}. On screen: $shown');
  }

  testWidgets('receipt (big photo, answer lost), web replacement, payment, POD photo -> PDF (connection lost), return', (t) async {
    await SecureTokenStore().clear();
    final store = SecureTokenStore();
    container = ProviderContainer(retry: noRetry, overrides: [
      tokenStoreProvider.overrideWithValue(store),
      apiClientProvider.overrideWithValue(ApiClient(baseUrl: apiBase, store: store, adapter: net)),
      fileSourceProvider.overrideWithValue(source),
      openFileProvider.overrideWithValue((name, bytes) async => opened = bytes),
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

    // the web's way, with cookies: sign-in, JSON posts, multipart uploads, downloads
    final web = Dio(BaseOptions(baseUrl: apiBase, validateStatus: (_) => true));
    Future<(String, String)> webLogin(List<String> who) async {
      final r = await api.raw('POST', 'auth.php', query: {'action': 'login'}, body: {'action': 'login', 'username': who[0], 'password': who[1], 'org': who[2]});
      return ('PHPSESSID=${r.phpSession}', '${r.json['csrf']}');
    }

    // an approved order (placed in the app's way, approved by the HPCL Super Admin the web's way)
    final q = (await api.post('orders.php', {'action': 'quote', 'sap_code': sap, 'items': [{'item': 'HP DEF - 1X20L', 'qty': 100}]}))['quote'] as Map;
    final placed = (await api.post('orders.php', {
      'action': 'save', 'id': 0, 'sap_code': sap, 'remarks': marker, 'submit': true, 'client_ref': 'files${DateTime.now().microsecondsSinceEpoch}',
      'items': [for (final l in (q['lines'] as List)) {'item': (l as Map)['item'], 'ea': l['paid']}],
    }))['order'] as Map;
    final id = placed['id'] as int;
    final (ac, at) = await webLogin(approver);
    final seen = (await api.raw('GET', 'orders.php', query: {'action': 'get', 'id': '$id'}, cookie: ac)).json['order']['updated_at'];
    final ap = await api.raw('POST', 'orders.php', query: {'action': 'approve'}, cookie: ac, body: {'action': 'approve', 'id': id, 'csrf': at, 'seen_updated_at': seen});
    expect(ap.status, 200, reason: '${ap.json}');

    // open it in the app
    container.read(routerProvider).push('/order/$id');
    await pumpUntil(t, find.byKey(const Key('order-detail')));
    final scroll = find.descendant(of: find.byKey(const Key('order-detail')), matching: find.byType(Scrollable)).first;
    Future<void> show(Finder f) async {
      if (f.evaluate().isEmpty) await t.scrollUntilVisible(f, 300, scrollable: scroll);
      await t.ensureVisible(f);
      await settle(t, 8);
    }

    // ordering: the payment is confirmed first, no receipt and no Proof of Delivery yet
    await show(find.byKey(const Key('file-wait-pod')));
    expect(find.text('Confirm the payment first (UTR / transaction id) — the Proof of Delivery comes after it.'), findsOneWidget);
    expect(find.byKey(const Key('file-upload-pod')), findsNothing);
    expect(find.byKey(const Key('step-payment')), findsNothing);

    // 1. the payment is confirmed first; only then the receipt step shows
    await t.scrollUntilVisible(find.byKey(const Key('act-pay-confirm')), -300, scrollable: scroll);
    await t.ensureVisible(find.byKey(const Key('act-pay-confirm')));   // wholly in view: a button half under the app bar takes no tap
    await settle(t, 8);
    await t.tap(find.byKey(const Key('act-pay-confirm')));
    await pumpUntil(t, find.byKey(const Key('ask-field')));
    await t.enterText(find.byKey(const Key('ask-field')), 'UTRFILES12345');
    await t.tap(find.byKey(const Key('ask-ok')));
    await pumpUntil(t, find.text('Payment confirmed'));

    // 2. the receipt: a 4000 x 3000 photo; the server saves it but the answer is lost -> the app sees the file there: done, no second upload
    final big = photo(4000, 3000);
    source.next = PickedFile('IMG_4032.jpeg', big, fromCamera: true);
    final expected = await prepareUpload('payment', PickedFile('IMG_4032.jpeg', big), const FileRule(types: ['jpg', 'jpeg', 'png', 'pdf']));
    net.cut = 'after';
    final before = net.uploads;
    await t.scrollUntilVisible(find.byKey(const Key('step-camera-payment')), -300, scrollable: scroll);
    await t.ensureVisible(find.byKey(const Key('step-camera-payment')));
    await settle(t, 8);
    await t.tap(find.byKey(const Key('step-camera-payment')));
    await pumpUntil(t, find.byKey(const Key('upload-ok')));
    expect(find.textContaining('IMG_4032.jpg'), findsOneWidget);
    await t.tap(find.byKey(const Key('upload-ok')));
    await pumpUntil(t, find.text('IMG_4032.jpg uploaded'));
    expect(net.uploads - before, 1, reason: 'one upload: the lost answer was recognised, not sent again');
    expect(find.byKey(const Key('upload-failed')), findsNothing);

    // the web gets exactly the file the app sent (shrunk to 2000 px)
    final (pc, pt) = await webLogin(placer);
    var dl = await web.get<List<int>>('orders.php', queryParameters: {'action': 'file_download', 'id': id, 'kind': 'payment'},
        options: Options(headers: {'Cookie': pc}, responseType: ResponseType.bytes));
    expect(dl.statusCode, 200);
    expect(dl.data, expected.bytes, reason: 'web download = the app\'s upload, byte for byte');
    expect(img.decodeJpg(Uint8List.fromList(dl.data!))!.width, 2000);

    // 3. the web replaces the receipt with a PDF; the app opens exactly that file
    final webPdf = Uint8List.fromList('%PDF-1.4\n% web receipt $marker\n%%EOF\n'.codeUnits);
    final wu = await web.post<dynamic>('orders.php', queryParameters: {'action': 'upload_receipt'},
        data: FormData.fromMap({'action': 'upload_receipt', 'id': '$id', 'csrf': pt, 'file': MultipartFile.fromBytes(webPdf, filename: 'web-receipt.pdf')}),
        options: Options(headers: {'Cookie': pc}));
    expect(wu.statusCode, 200, reason: '${wu.data}');
    container.invalidate(orderDetailProvider(id));   // (pull to refresh)
    await settle(t, 15);
    await pumpUntil(t, find.text('web-receipt.pdf'));
    await show(find.byKey(const Key('file-open-payment')));
    await t.tap(find.byKey(const Key('file-open-payment')));
    final end = DateTime.now().add(const Duration(seconds: 15));
    while (opened == null && DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
    }
    expect(opened, webPdf, reason: 'the app opens the web\'s file, byte for byte');

    // 4. the POD: a photo, sent as a PDF; the first try never reaches the server -> "Upload failed", Try again -> delivered
    source.next = PickedFile('pod.jpg', photo(1200, 1600));
    net.cut = 'before';
    await t.scrollUntilVisible(find.byKey(const Key('step-upload-pod')), -300, scrollable: scroll);
    await t.ensureVisible(find.byKey(const Key('step-upload-pod')));
    await settle(t, 8);
    await t.tap(find.byKey(const Key('step-upload-pod')));
    await pumpUntil(t, find.byKey(const Key('src-gallery')));
    await t.tap(find.byKey(const Key('src-gallery')));
    await pumpUntil(t, find.byKey(const Key('upload-ok')));
    expect(find.textContaining('sent as a PDF'), findsOneWidget);
    await t.tap(find.byKey(const Key('upload-ok')));
    await pumpUntil(t, find.byKey(const Key('upload-failed')));
    expect(find.textContaining('Nothing was saved'), findsOneWidget);
    await t.tap(find.byKey(const Key('upload-retry')));
    await pumpUntil(t, find.text('Proof of Delivery uploaded: delivery confirmed'));
    await settle(t, 10);
    await t.scrollUntilVisible(find.text('Delivered'), -300, scrollable: scroll);
    expect(find.text('Delivered'), findsOneWidget);
    dl = await web.get<List<int>>('orders.php', queryParameters: {'action': 'file_download', 'id': id, 'kind': 'pod'},
        options: Options(headers: {'Cookie': pc}, responseType: ResponseType.bytes));
    expect(String.fromCharCodes(dl.data!.take(4)), '%PDF', reason: 'the POD photo arrived as a PDF');
    expect(find.byKey(const Key('file-upload-payment')), findsNothing, reason: 'delivered: the receipt can no longer be changed');

    // 5. the return: requested in the app, approved by the super admin (web)
    await t.scrollUntilVisible(find.byKey(const Key('act-return')), -300, scrollable: scroll);
    await t.ensureVisible(find.byKey(const Key('act-return')));   // wholly in view: a button half under the app bar takes no tap
    await settle(t, 8);
    await t.tap(find.byKey(const Key('act-return')));
    await pumpUntil(t, find.byKey(const Key('ret-send')));
    await t.tap(find.byKey(const Key('ret-send')));
    await settle(t);
    expect(find.text('Enter the reason for the return.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('ret-reason')), 'Two cans damaged');
    await t.enterText(find.byKey(const Key('ret-cn')), 'CN-$marker');
    await t.tap(find.byKey(const Key('ret-send')));
    await pumpUntil(t, find.text('Return requested for ${placed['ref']}'));
    final (sc, st) = await webLogin(superadmin);
    final rl = await api.raw('GET', 'orders.php', query: {'action': 'return_list', 'status': 'pending'}, cookie: sc);
    final row = ((rl.json['returns'] as List).cast<Map>()).firstWhere((r) => r['order_id'] == id);
    final rd = await api.raw('POST', 'orders.php', query: {'action': 'return_decide'}, cookie: sc, body: {'action': 'return_decide', 'rid': row['id'], 'approve': true, 'comment': 'OK', 'csrf': st});
    expect(rd.status, 200, reason: '${rd.json}');
    container.invalidate(orderDetailProvider(id));
    await settle(t, 15);
    await t.scrollUntilVisible(find.text('Returned'), -300, scrollable: scroll);
    expect(find.text('Returned'), findsWidgets);
    final finalOrder = Order.fromJson((await api.get('orders.php', {'action': 'get', 'id': '$id'}))['order'] as Map<String, dynamic>);
    expect(finalOrder.deliveryStage, 'delivered');
    expect(finalOrder.ret?.status, 'approved');
    expect(finalOrder.can.uploadReceipt || finalOrder.can.uploadPod || finalOrder.can.returnRequest, isFalse);
    await t.pumpWidget(const SizedBox());
    container.dispose();
  });
}
