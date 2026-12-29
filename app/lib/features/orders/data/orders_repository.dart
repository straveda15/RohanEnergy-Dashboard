import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import 'order_models.dart';

final ordersRepositoryProvider = Provider<OrdersRepository>((ref) => OrdersRepository(ref.watch(apiClientProvider)));

/// orders.php for the New Order screen. Every rule (FOC, cartons, minimums, prices, who may order what) stays on the server.
class OrdersRepository {
  OrdersRepository(this.api);
  final ApiClient api;

  Future<OrdersMeta> meta() async => _parse(await api.get('orders.php', {'action': 'meta'}), OrdersMeta.fromJson);

  /// The server's working of the form. [items]: {item, qty} (qty in the product's unit) or {item, ea} for a saved line.
  Future<Quote> quote({int id = 0, String? date, required String sapCode, required List<Map<String, Object?>> items}) async {
    final j = await api.post('orders.php', {'action': 'quote', 'id': id, 'date': ?date, 'sap_code': sapCode, 'items': items});
    return _parse(j['quote'] as Map<String, dynamic>? ?? const {}, Quote.fromJson);
  }

  /// Saves the form (a new order when [id] is 0). [clientRef]: the same for every retry of one new order, so it is never saved twice.
  Future<SaveResult> save({
    required int id,
    String? date,
    required String sapCode,
    required String remarks,
    required List<Map<String, Object?>> items, // {item, ea} with ea = the server's "paid" of the quote
    required bool submit,
    String? clientRef,
  }) async {
    final j = await api.post('orders.php', {
      'action': 'save', 'id': id, 'date': ?date, 'sap_code': sapCode, 'remarks': remarks, 'items': items, 'submit': submit,
      if (id == 0) 'client_ref': ?clientRef,
    });
    return _saved(j, submitted: j['submitted'] == true);
  }

  /// An order holds HP DEF or TATA goods, never both: a form with both is placed as two orders (the server splits it; `order2` = the TATA one).
  SaveResult _saved(Map<String, dynamic> j, {required bool submitted}) => SaveResult(
        _parse(j['order'] as Map<String, dynamic>? ?? const {}, Order.fromJson),
        submitted,
        j['replayed'] == true,
        order2: j['split'] == true && j['order2'] is Map<String, dynamic> ? _parse(j['order2'] as Map<String, dynamic>, Order.fromJson) : null,
      );

  Future<SaveResult> submit(int id) async => _saved(await api.post('orders.php', {'action': 'submit', 'id': id}), submitted: true);

  Future<void> delete(int id) async => api.post('orders.php', {'action': 'delete', 'id': id});

  /// One order; [figures]: with its lines as the order page shows them (rates and amounts worked out by the server).
  Future<Order> get(int id, {bool figures = false}) async =>
      _parse((await api.get('orders.php', {'action': 'get', 'id': id, if (figures) 'figures': 1}))['order'] as Map<String, dynamic>? ?? const {}, Order.fromJson);

  /// One page of a list. [query]: status, awaiting, q, month, date_from, date_to, zone (as the web's lists).
  Future<OrdersPage> list(Map<String, String> query, {int offset = 0, int limit = 30}) async {
    final j = await api.get('orders.php', {'action': 'list', ...query, 'limit': '$limit', 'offset': '$offset'});
    return OrdersPage([for (final o in (j['orders'] as List? ?? const [])) _parse(o as Map<String, dynamic>, Order.fromJson)], j['has_more'] == true);
  }

  /// Approve / reject. [seenUpdatedAt]: the version the user looked at; the server refuses if the order changed since.
  Future<Order> decide(int id, {required bool approve, required String? seenUpdatedAt, String comment = ''}) async => _order(
      await api.post('orders.php', {'action': approve ? 'approve' : 'reject', 'id': id, 'seen_updated_at': seenUpdatedAt ?? '', 'comment': comment}));

  /// [amount]: the amount received now (typed, up to 2 decimals). The server refuses an amount above what is due and marks less than the total as a short payment.
  Future<Order> confirmPayment(int id, String utr, {String amount = ''}) async =>
      _order(await api.post('orders.php', {'action': 'confirm_payment', 'id': id, 'utr': utr, if (amount.isNotEmpty) 'amount': amount}));

  /// Carry on with a short payment: a reason is required; the next steps open and the order stays marked as short paid.
  Future<Order> proceedPayment(int id, String reason) async => _order(await api.post('orders.php', {'action': 'proceed_payment', 'id': id, 'reason': reason}));

  Future<Order> rejectPayment(int id, String reason) async => _order(await api.post('orders.php', {'action': 'reject_payment', 'id': id, 'reason': reason}));

  /// Uploads the payment receipt ("payment"), the Proof of Delivery ("pod") or the Tax Invoice ("invoice") of an approved order.
  Future<Order> uploadFile(int id, String kind, String filename, List<int> bytes, {void Function(int, int)? onProgress}) async {
    final action = switch (kind) { 'pod' => 'upload_pod', 'invoice' => 'upload_invoice', _ => 'upload_receipt' };
    return _order(await api.upload('orders.php', {'action': action, 'id': '$id'}, filename, bytes, onProgress: onProgress));
  }

  /// A file of an order: kind payment | pod | invoice.
  Future<Download> download(int id, String kind) => api.download('orders.php', {'action': 'file_download', 'id': id, 'kind': kind});

  /// The Sales Order (doc 'so') or Tax Invoice ('invoice') of an approved order as a PDF, made by the server exactly as the web draws it.
  Future<Download> document(int id, String doc) => api.download('orders.php', {'action': 'doc_pdf', 'id': id, 'doc': doc});

  Future<OrderReturn> requestReturn(int id, {required String reason, required String creditNote}) async {
    final j = await api.post('orders.php', {'action': 'return_request', 'id': id, 'reason': reason, 'credit_note': creditNote});
    return _parse(j['ret'] as Map<String, dynamic>? ?? const {}, OrderReturn.fromJson);
  }

  /// The Returns page: return requests of the orders this user sees (pending first), with whether they may decide each.
  Future<List<OrderReturn>> returns({String status = '', String q = ''}) async {
    final j = await api.get('orders.php', {'action': 'return_list', if (status.isNotEmpty) 'status': status, if (q.isNotEmpty) 'q': q});
    return [for (final r in (j['returns'] as List? ?? const [])) _parse(r as Map<String, dynamic>, OrderReturn.fromJson)];
  }

  Future<OrderReturn> decideReturn(int rid, {required bool approve, String comment = ''}) async {
    final j = await api.post('orders.php', {'action': 'return_decide', 'rid': rid, 'approve': approve, 'comment': comment});
    return _parse(j['ret'] as Map<String, dynamic>? ?? const {}, OrderReturn.fromJson);
  }

  Order _order(Map<String, dynamic> j) => _parse(j['order'] as Map<String, dynamic>? ?? const {}, Order.fromJson);

  /// Drafts this user can see (the screen keeps only their own: only those can be edited).
  Future<List<Order>> drafts() async {
    final j = await api.get('orders.php', {'action': 'list', 'status': 'draft'});
    return [for (final o in (j['orders'] as List? ?? const [])) _parse(o as Map<String, dynamic>, Order.fromJson)];
  }

  /// The SAP numbers this user may order for, searched (sap_list: the same list as the web's SAP Numbers page).
  Future<List<SapRow>> searchSap(String q) async {
    final j = await api.get('orders.php', {'action': 'sap_list', 'q': q});
    return [
      for (final r in (j['rows'] as List? ?? const []))
        SapRow('${(r as Map)['sap_code']}', '${r['outlet_name'] ?? ''}', '${r['ro'] ?? ''}', '${r['district'] ?? ''}'),
    ];
  }

  /// One page of the same list, with the counts, for the "SAP numbers under you" list below New Order (the web's sap_list&pick=1).
  Future<({List<SapRow> rows, int page, int pages, int per, int total})> sapPage(String q, int page) async {
    final j = await api.get('orders.php', {'action': 'sap_list', 'pick': '1', 'page': '$page', 'q': q});
    int n(String k, int d) => int.tryParse('${j[k] ?? ''}') ?? d;
    return (
      rows: [
        for (final r in (j['rows'] as List? ?? const []))
          SapRow('${(r as Map)['sap_code']}', '${r['outlet_name'] ?? ''}', '${r['ro'] ?? ''}', '${r['district'] ?? ''}', '${r['sales_area'] ?? ''}'),
      ],
      page: n('page', 1),
      pages: n('pages', 1),
      per: n('per', 0),
      total: n('total', 0),
    );
  }

  static T _parse<T>(Map<String, dynamic> j, T Function(Map<String, dynamic>) f) {
    try {
      return f(j);
    } catch (e) {
      throw ApiException('The server sent an unexpected answer. Please update the app or try again later.\n($e)');
    }
  }
}

class SaveResult {
  const SaveResult(this.order, this.submitted, this.replayed, {this.order2});
  final Order order;
  final Order? order2; // the TATA order of a form that held both brands
  final bool submitted;
  final bool replayed;
}

class SapRow {
  const SapRow(this.sapCode, this.outlet, this.ro, this.district, [this.salesArea = '']);
  final String sapCode, outlet, ro, district, salesArea;
}
