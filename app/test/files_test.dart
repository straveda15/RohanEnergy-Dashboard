import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/files/doc_check.dart';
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
        'upload_pod' => (200, {'ok': true, 'order': order()}),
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

  // what the stamp and signature check answers, and what it was asked about
  var docCheck = const DocCheck(stamp: true, signature: true);
  final checked = <String>[];

  List<Override> overrides({HttpClientAdapter? adapter}) => [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: adapter ?? dropper)),
        fileSourceProvider.overrideWithValue(source),
        openFileProvider.overrideWithValue((name, bytes) async => opened = bytes),
        docCheckProvider.overrideWithValue((kind, f) async {
          checked.add(kind);
          return docCheck;
        }),
      ];

  Future<void> pump(WidgetTester t, Widget w, {HttpClientAdapter? adapter}) async {
    t.view.physicalSize = const Size(1080, 4000);
    t.view.devicePixelRatio = 2.0;
    addTearDown(t.view.reset);
    await t.pumpWidget(ProviderScope(retry: noRetry, overrides: overrides(adapter: adapter), child: MaterialApp(home: w)));
    await t.pumpAndSettle();
  }

  Future<void> chooseFile(WidgetTester t, {String src = 'src-file'}) async {
    await t.tap(find.byKey(const Key('step-upload-payment')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(Key(src)));
    await t.pumpAndSettle();
  }

  testWidgets('upload the receipt: the server\'s file, its name and size are sent; the POD waits for it', (t) async {
    source.next = PickedFile('receipt.pdf', pdf);
    await pump(t, const OrderDetailPage(id: 7));
    expect(find.byKey(const Key('file-upload-pod')), findsNothing);
    expect(find.text('Confirm the payment first (UTR / transaction id) — the Proof of Delivery comes after it.'), findsOneWidget);
    await chooseFile(t);
    await t.tap(find.byKey(const Key('upload-ok')));
    await t.pumpAndSettle();
    final up = portal.requests.singleWhere((r) => r.action == 'upload_receipt');
    expect(up.body['file_name'], 'receipt.pdf');
    expect(up.body['file_size'], pdf.length);
    expect(up.body['id'], '7');
    expect(find.text('receipt.pdf uploaded'), findsOneWidget);
  });

  // an order as the server sends it back after an action: with its history
  Map<String, Object?> full({bool tata = false, Map<String, Object?>? pay, Map<String, Object?>? pod, required Map<String, Object?> flags}) => {
        ...order(), 'tata_flow': tata, 'pay': pay, 'pod': pod, 'has_pod': pod != null, 'can': flags,
        'events': [{'action': 'created', 'from_status': null, 'to_status': 'draft', 'username': 'fx', 'user_label': 'FX', 'org': 'rohan', 'comment': null, 'created_at': '2026-12-02 09:00:00'}],
      };

  testWidgets('HP DEF: only "Confirm payment" first; the receipt step shows at once after it, even when the reload fails', (t) async {
    var confirmed = false;
    portal.handler = (r) {
      if (r.action == 'confirm_payment') {
        confirmed = true;
        return (200, {'ok': true, 'order': full(pay: {'status': 'confirmed'}, flags: {'upload_receipt': true})});
      }
      if (r.action == 'get') {
        return confirmed ? (500, {'ok': false, 'error': 'down'}) : (200, {'ok': true, 'order': full(flags: {'upload_receipt': true, 'pay_confirm': true, 'pay_reject': true})});
      }
      return server(r);
    };
    await pump(t, const OrderDetailPage(id: 7));
    expect(find.byKey(const Key('act-pay-confirm')), findsOneWidget);
    expect(find.byKey(const Key('step-payment')), findsNothing);
    expect(find.byKey(const Key('file-upload-payment')), findsNothing);
    expect(find.textContaining('Confirm the payment first (above)'), findsOneWidget);
    await t.tap(find.byKey(const Key('act-pay-confirm')));
    await t.pumpAndSettle();
    await t.enterText(find.byKey(const Key('ask-field')), 'UTR123456');
    await t.tap(find.byKey(const Key('ask-ok')));
    await t.pumpAndSettle();
    expect(portal.count('confirm_payment'), 1);
    expect(find.byKey(const Key('act-pay-confirm')), findsNothing);
    expect(find.byKey(const Key('step-payment')), findsOneWidget);
    expect(find.byKey(const Key('step-pod')), findsNothing);
  });

  testWidgets('Tata: the Proof of Delivery first, then "Confirm payment", and no receipt step before that', (t) async {
    var flags = <String, Object?>{'upload_pod': true};
    Map<String, Object?>? pod;
    portal.handler = (r) {
      if (r.action == 'upload_pod') {
        pod = {'name': 'delivery.pdf', 'size': pdf.length, 'mime': 'application/pdf'};
        flags = {'upload_pod': true, 'pay_confirm': true, 'pay_reject': true};
      }
      if (r.action == 'get' || r.action == 'upload_pod') return (200, {'ok': true, 'order': full(tata: true, pod: pod, flags: flags)});
      return server(r);
    };
    source.next = PickedFile('delivery.pdf', pdf);
    await pump(t, const OrderDetailPage(id: 7));
    expect(find.byKey(const Key('step-pod')), findsOneWidget);
    expect(find.byKey(const Key('act-pay-confirm')), findsNothing);
    expect(find.byKey(const Key('step-payment')), findsNothing);
    await t.tap(find.byKey(const Key('step-upload-pod')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('src-file')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('upload-ok')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('step-pod')), findsNothing);
    expect(find.byKey(const Key('act-pay-confirm')), findsOneWidget);
    expect(find.byKey(const Key('step-payment')), findsNothing);
    expect(find.byKey(const Key('file-upload-pod')), findsOneWidget, reason: 'a wrong Proof of Delivery can still be replaced');
  });

  testWidgets('no stamp on the Proof of Delivery: warned, can retake, can upload anyway', (t) async {
    docCheck = const DocCheck(signature: true);
    checked.clear();
    can = {'upload_receipt': false, 'upload_pod': true, 'upload_invoice': false};
    source.next = PickedFile('delivery.pdf', pdf);
    await pump(t, const OrderDetailPage(id: 7));
    await t.tap(find.byKey(const Key('step-upload-pod')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('src-file')));
    await t.pumpAndSettle();
    expect(checked, ['pod']);
    expect(find.text('No stamp found'), findsOneWidget);
    expect(find.text('Signature found'), findsOneWidget);
    await t.tap(find.byKey(const Key('upload-retake')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('src-camera')), findsOneWidget);
    await t.tap(find.byKey(const Key('src-file')));
    await t.pumpAndSettle();
    expect(portal.count('upload_pod'), 0);
    await t.tap(find.text('Upload anyway'));
    await t.pumpAndSettle();
    expect(portal.count('upload_pod'), 1);
  });

  testWidgets('"Take photo" at the top of the order opens the camera straight away; a receipt is not checked', (t) async {
    checked.clear();
    source.next = PickedFile('receipt.pdf', pdf);
    await pump(t, const OrderDetailPage(id: 7));
    await t.tap(find.byKey(const Key('step-camera-payment')));
    await t.pumpAndSettle();
    expect(find.byKey(const Key('src-file')), findsNothing);
    expect(checked, isEmpty);
    expect(find.byKey(const Key('doc-check')), findsNothing);
    await t.tap(find.byKey(const Key('upload-ok')));
    await t.pumpAndSettle();
    expect(portal.count('upload_receipt'), 1);
  });

  testWidgets('the check could not be made: said so, the Proof of Delivery can still be uploaded', (t) async {
    docCheck = const DocCheck.notChecked('the free limit of the checking service is used up for now');
    can = {'upload_receipt': false, 'upload_pod': true, 'upload_invoice': false};
    source.next = PickedFile('delivery.pdf', pdf);
    await pump(t, const OrderDetailPage(id: 7));
    await t.tap(find.byKey(const Key('step-camera-pod')));
    await t.pumpAndSettle();
    expect(find.text('Couldn\'t identify the stamp and signature. Please check them manually.'), findsOneWidget);
    expect(find.textContaining('free limit'), findsNothing);
    await t.tap(find.byKey(const Key('upload-ok')));
    await t.pumpAndSettle();
    expect(portal.count('upload_pod'), 1);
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
