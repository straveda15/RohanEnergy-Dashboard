import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/files/file_source.dart';
import 'package:portal/features/files/files_section.dart';
import 'package:portal/features/files/upload_prep.dart';
import 'package:portal/features/orders/presentation/order_detail_page.dart';
import 'package:portal/features/orders/presentation/returns_page.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

class FakeSource implements FileSource {
  PickedFile? next;
  bool denied = false;
  @override
  Future<PickedFile?> camera() async => denied ? throw const AccessDenied('This app is not allowed to use the camera. Allow it in Settings, or choose a photo or a file instead.') : next;
  @override
  Future<PickedFile?> gallery() async => next;
  @override
  Future<PickedFile?> document(List<String> extensions) async => next;
}

/// Lets requests through, but can drop an upload: before it reaches the server, or after (the answer is lost).
class Dropper implements HttpClientAdapter {
  Dropper(this.inner);
  final FakePortal inner;
  String drop = ''; // '' | before | after
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    final upload = o.data is FormData;
    if (upload && drop == 'before') {
      drop = '';
      throw DioException.connectionError(requestOptions: o, reason: 'test: dropped');
    }
    final r = await inner.fetch(o, s, c);
    if (upload && drop == 'after') {
      drop = '';
      throw DioException.connectionError(requestOptions: o, reason: 'test: answer lost');
    }
    return r;
  }

  @override
  void close({bool force = false}) {}
}

void main() {
  late FakePortal portal;
  late Dropper dropper;
  late MemoryTokenStore store;
  late FakeSource source;
  late Map<String, Object?> can;
  late Map<String, Object?>? receipt;
  bool hasReceipt = false;
  List<int>? opened;
  final pdf = Uint8List.fromList('%PDF-1.4\n%%EOF\n'.codeUnits);

  Map<String, Object?> order() => {
        'id': 7, 'ref': 'RE-ORD-000007', 'status': 'approved', 'delivery_stage': 'transit', 'doc_type': 'so', 'outlet': 'TEST', 'created_by': 'fx',
        'updated_at': '2026-12-02 10:00:00', 'items': [], 'events': [], 'has_receipt': hasReceipt, 'receipt': receipt, 'pay': null, 'can': can,
      };

  (int, Map<String, Object?>) server(FakeRequest r) => switch (r.action) {
        'get' => (200, {'ok': true, 'order': order()}),
        'meta' => (200, {
            'ok': true, 'me': {'username': 'fx', 'kind': 'rohan'}, 'perms': {'payment_step': true},
            'pod': {'max_bytes': 10485760, 'types': ['pdf', 'xls', 'xlsx', 'doc', 'docx', 'csv']},
            'receipt': {'max_bytes': 10485760, 'types': ['pdf', 'xls', 'xlsx', 'doc', 'docx', 'csv', 'jpg', 'jpeg', 'png']},
          }),
        'upload_receipt' => () {
            receipt = {'name': r.body['file_name'], 'size': r.body['file_size'], 'mime': 'application/pdf'};
            hasReceipt = true;
            return (200, {'ok': true, 'order': order()});
          }(),
        'return_list' => (200, {
            'ok': true, 'can_decide': true,
            'returns': [{'id': 3, 'order_id': 7, 'status': 'pending', 'reason': 'Damaged', 'credit_note': 'CN-1', 'requested_by_name': 'FX', 'ref': 'RE-ORD-000007', 'can_decide': true}],
          }),
        _ => (200, {'ok': true}),
      };

  setUp(() {
    store = MemoryTokenStore(const Tokens(access: 'a', refresh: 'r', csrf: 'c'));
    portal = FakePortal(server);
    dropper = Dropper(portal);
    source = FakeSource();
    can = {'upload_receipt': true, 'upload_pod': false, 'upload_invoice': false};
    receipt = null;
    hasReceipt = false;
    opened = null;
  });

  List<Override> overrides({HttpClientAdapter? adapter}) => [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: adapter ?? dropper)),
        fileSourceProvider.overrideWithValue(source),
        openFileProvider.overrideWithValue((name, bytes) async => opened = bytes),
      ];

  Future<void> pump(WidgetTester t, Widget w, {HttpClientAdapter? adapter}) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(adapter: adapter), child: MaterialApp(home: w)));
    await t.pumpAndSettle();
  }

  Future<void> chooseFile(WidgetTester t, {String src = 'src-file'}) async {
    await t.tap(find.byKey(const Key('file-upload-payment')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(src)));
    await t.pumpAndSettle();
  }

  testWidgets('upload the receipt: the server\'s file, its name and size are sent; the POD waits for it', (t) async {
    source.next = PickedFile('receipt.pdf', pdf);
    await pump(t, const OrderDetailPage(id: 7));
    expect(find.byKey(const Key('file-upload-pod')), findsNothing);
    expect(find.text('Upload the payment receipt first — the Proof of Delivery comes after it.'), findsOneWidget);
    await chooseFile(t);
    await t.tap(find.byKey(const Key('upload-ok')));
    await t.pumpAndSettle();
    final up = portal.requests.singleWhere((r) => r.action == 'upload_receipt');
    expect(up.body['file_name'], 'receipt.pdf');
    expect(up.body['file_size'], pdf.length);
    expect(up.body['id'], '7');
    expect(find.text('receipt.pdf uploaded'), findsOneWidget);
  });

  testWidgets('camera not allowed: the app says so, nothing is sent', (t) async {
    source.denied = true;
    await pump(t, const OrderDetailPage(id: 7));
    await chooseFile(t, src: 'src-camera');
    expect(find.byKey(const Key('file-refused')), findsOneWidget);
    expect(find.textContaining('not allowed to use the camera'), findsOneWidget);
    expect(portal.count('upload_receipt'), 0);
  });

  testWidgets('a wrong file is refused before anything is sent', (t) async {
    source.next = PickedFile('receipt.pdf', Uint8List.fromList('not a pdf'.codeUnits));
    await pump(t, const OrderDetailPage(id: 7));
    await chooseFile(t);
    expect(find.text('This file does not look like a real .pdf file.'), findsOneWidget);
    expect(portal.count('upload_receipt'), 0);
  });

  testWidgets('connection lost before the server got it: "Upload failed", Try again works', (t) async {
    source.next = PickedFile('receipt.pdf', pdf);
    dropper.drop = 'before';
    await pump(t, const OrderDetailPage(id: 7));
    await chooseFile(t);
    await t.tap(find.byKey(const Key('upload-ok')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-failed')), findsOneWidget);
    expect(find.textContaining('Nothing was saved'), findsOneWidget);
    await t.tap(find.byKey(const Key('upload-retry')));
    await t.pumpAndSettle();
    expect(portal.count('upload_receipt'), 1);
    expect(find.text('receipt.pdf uploaded'), findsOneWidget);
  });

  testWidgets('answer lost after the server saved it: recognised as done, no second upload', (t) async {
    source.next = PickedFile('receipt.pdf', pdf);
    dropper.drop = 'after';
    await pump(t, const OrderDetailPage(id: 7));
    await chooseFile(t);
    await t.tap(find.byKey(const Key('upload-ok')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('upload-failed')), findsNothing);
    expect(portal.count('upload_receipt'), 1);
    expect(find.text('receipt.pdf uploaded'), findsOneWidget);
  });

  testWidgets('Open hands the server\'s bytes to the phone\'s viewer', (t) async {
    receipt = {'name': 'r.pdf', 'size': 12, 'mime': 'application/pdf'};
    hasReceipt = true;
    final bytes = Uint8List.fromList('%PDF-1.4 abc'.codeUnits);
    portal.handler = (r) => r.action == 'file_download' ? (200, {}) : server(r);
    final api = _BytesPortal(portal, bytes);
    await pump(t, const OrderDetailPage(id: 7), adapter: api);
    await t.tap(find.byKey(const Key('file-open-payment')));
    await t.pumpAndSettle();
    expect(opened, bytes);
  });

  testWidgets('Returns: rejecting needs a reason; the decision is sent', (t) async {
    await pump(t, const Scaffold(body: ReturnsPage()));
    await t.tap(find.byKey(const Key('ret-reject-RE-ORD-000007')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('ret-ok')));
    await t.pumpAndSettle();
    expect(find.text('Please enter a reason for rejecting this return.'), findsOneWidget);
    await t.enterText(find.byKey(const Key('ret-comment')), 'No damage seen');
    await t.tap(find.byKey(const Key('ret-ok')));
    await t.pumpAndSettle();
    final d = portal.requests.singleWhere((r) => r.action == 'return_decide');
    expect(d.body['approve'], false);
    expect(d.body['comment'], 'No damage seen');
  });
}

/// file_download answers with the file itself.
class _BytesPortal implements HttpClientAdapter {
  _BytesPortal(this.inner, this.bytes);
  final FakePortal inner;
  final List<int> bytes;
  @override
  Future<ResponseBody> fetch(RequestOptions o, Stream<Uint8List>? s, Future<void>? c) async {
    if (o.queryParameters['action'] == 'file_download') {
      return ResponseBody.fromBytes(bytes, 200, headers: {
        Headers.contentTypeHeader: ['application/pdf'],
        'content-disposition': ['attachment; filename="r.pdf"'],
      });
    }
    return inner.fetch(o, s, c);
  }

  @override
  void close({bool force = false}) {}
}
