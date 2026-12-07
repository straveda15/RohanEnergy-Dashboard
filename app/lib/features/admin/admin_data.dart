import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';

final adminRepositoryProvider = Provider<AdminRepository>((ref) => AdminRepository(ref.watch(apiClientProvider)));

/// orders.php for the order administration (Phase 8): the Super Admin's corrections, the Tax Invoice corrections, prices, the Inventory / FOC /
/// Permissions pages and the bulk order upload. Every figure and check comes from the server (display texts, as the web shows them).
class AdminRepository {
  AdminRepository(this.api);
  final ApiClient api;

  /// The Edit order & rates form worked out by the server: [open] = as it opens, else the form's texts ([lines]: item, qty, foc (null = follows the
  /// FOC list), rate, gst, final, sync, gst0).
  Future<J> correctQuote(int id, {bool open = false, String sapCode = '', List<Map<String, Object?>> lines = const []}) async =>
      J.of((await api.post('orders.php', {'action': 'quote', 'id': id, if (open) 'open': true, if (!open) 'sap_code': sapCode, if (!open) 'items': lines}))['quote']);

  /// Saves a correction: exactly what the server's last answer said Save sends.
  Future<J> saveCorrection(int id, {required String sapCode, required String date, required String remarks, required List<Object?> items}) async =>
      J.of((await api.post('orders.php', {'action': 'save', 'id': id, 'date': date, 'sap_code': sapCode, 'remarks': remarks, 'items': items, 'submit': false}))['order']);

  /// An order with the lines as the order page and the review show them (figures).
  Future<J> orderFigures(int id) async => J.of((await api.get('orders.php', {'action': 'get', 'id': id, 'figures': 1}))['order']).obj('figures');

  Future<J> invoiceForm(int id) async => J.of((await api.get('orders.php', {'action': 'invoice_form', 'id': id}))['form']);

  /// Saves the Tax Invoice form: every field as shown ([fields]: key -> text; [items]: item -> {rate, gst}); the server keeps what differs from the generated values.
  Future<void> saveInvoice(int id, Map<String, String> fields, Map<String, Map<String, String>> items) => api.post('orders.php', {
    'action': 'edit_invoice',
    'id': id,
    'form': {'fields': fields, 'items': items},
  });

  /// "Put back as generated": no corrections.
  Future<void> resetInvoice(int id) => api.post('orders.php', {'action': 'edit_invoice', 'id': id, 'edits': <String, Object?>{}});

  Future<J> pricesForm() async => J(await api.get('orders.php', {'action': 'prices_form'}));

  /// Set prices: the DLP (incl. GST) and GST % of every product as typed.
  Future<void> savePrices(List<({String item, String dlp, String gst})> rows) => api.post('orders.php', {
    'action': 'set_prices',
    'prices': [
      for (final r in rows) {'item': r.item, 'dlp': r.dlp, 'gst': r.gst},
    ],
  });

  Future<J> meta() async => J(await api.get('orders.php', {'action': 'meta'}));

  /// The hints under the minimum boxes for what is typed, and whether Save accepts it.
  Future<J> minHint({String ea = '', String ctn = ''}) async => J(await api.get('orders.php', {'action': 'min_hint', 'ea': ea, 'ctn': ctn}));

  Future<J> setMinOrder({Object? ea, Object? ctn}) async => J(await api.post('orders.php', {'action': 'set_min_order', 'min_ea': ?ea, 'min_ctn': ?ctn}));

  Future<J> setStock({required bool enabled, required List<({String item, String ea})> stock}) async => J(
    await api.post('orders.php', {
      'action': 'set_stock',
      'enabled': enabled,
      'stock': [
        for (final s in stock) {'item': s.item, 'ea': s.ea},
      ],
    }),
  );

  Future<J> addProduct(String name, String brand) async => J(await api.post('orders.php', {'action': 'add_product', 'name': name, 'brand': brand}));

  Future<J> deleteProduct(int pid) async => J(await api.post('orders.php', {'action': 'delete_product', 'pid': pid}));

  Future<List<J>> focPage() async => J(await api.get('orders.php', {'action': 'foc_page'})).list('cards');

  /// A card's figures for its texts ({pid, mrp_type, mrp, gst, dlp, rows: [{p, f}]}).
  Future<J> focView(Map<String, Object?> draft) async => J.of((await api.post('orders.php', {'action': 'foc_view', ...draft}))['foc']);

  /// Saves exactly what the server's foc_view said Save sends.
  Future<void> saveFoc(Map<String, Object?> save) => api.post('orders.php', {'action': 'save_foc_list', ...save});

  /// An FOC list upload: the rows the server read from the file (the web's reading), not saved.
  Future<J> focRead(String name, List<int> bytes) async => J(await api.upload('orders.php', {'action': 'foc_read'}, name, bytes));

  Future<Download> focTemplate(int pid, String dlp, List<Map<String, String>> rows) =>
      api.download('orders.php', {'action': 'foc_template'}, body: {'action': 'foc_template', 'pid': pid, 'dlp': dlp, 'rows': rows});

  /// Permission switches: every one is sent, true / false.
  Future<J> setPerms(Map<String, bool> perms) async => J(await api.post('orders.php', {'action': 'set_perms', 'perms': perms}));

  Future<Download> bulkTemplate() => api.download('orders.php', {'action': 'bulk_template'});

  /// The bulk order file: the server reads it as the web does and answers with the preview and the rows it read.
  Future<J> bulkPreview(String name, List<int> bytes, {void Function(int, int)? onProgress}) async =>
      J(await api.upload('orders.php', {'action': 'bulk', 'mode': 'preview'}, name, bytes, onProgress: onProgress));

  /// Creates the orders of a preview ([mode] draft | submit). [clientRef]: the same for every retry, so they are never created twice.
  Future<J> bulkCreate(List<Object?> rows, String mode, String clientRef) async => J(await api.post('orders.php', {'action': 'bulk', 'mode': mode, 'rows': rows, 'client_ref': clientRef}));
}
