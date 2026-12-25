import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';

final distRepositoryProvider = Provider<DistRepository>((ref) => DistRepository(ref.watch(apiClientProvider)));

/// orders.php `po_*` (distributor.php): the Distributor's Purchase Orders and the Rohan Energy Super Admin's side of them (Purchase Orders,
/// the Distributors list). The server decides everything (prices, who may do what, the stock); the app shows its answers.
class DistRepository {
  DistRepository(this.api);
  final ApiClient api;

  /// Products with their rate, the file rules, the Distributor's own details (`me`) or the number of Purchase Orders waiting (`pending`).
  Future<J> meta() async => J(await api.get('orders.php', {'action': 'po_meta'}));

  /// Every Purchase Order the user may see ({pos: [...], pending}).
  Future<J> list() async => J(await api.get('orders.php', {'action': 'po_list'}));

  Future<J> create(List<({int pid, String ea})> items, String remarks) async => J.of((await api.post('orders.php', {
        'action': 'po_create',
        'items': [for (final i in items) {'pid': i.pid, 'ea': i.ea}],
        'remarks': remarks,
      }))['po']);

  /// The Super Admin's decision; [rates] = {pid: rate incl. GST per EA} as typed (only sent when approving).
  Future<J> decide(int id, {required bool approve, String comment = '', Map<String, String> rates = const {}}) async =>
      J.of((await api.post('orders.php', {'action': 'po_decide', 'id': id, 'approve': approve, 'comment': comment, 'rates': approve ? rates : <String, String>{}}))['po']);

  Future<J> pay(int id, String utr) async => J.of((await api.post('orders.php', {'action': 'po_pay', 'id': id, 'utr': utr}))['po']);

  /// [kind]: invoice | payment.
  Future<J> upload(int id, String kind, String name, List<int> bytes, {void Function(int, int)? onProgress}) async =>
      J.of((await api.upload('orders.php', {'action': 'po_upload', 'id': '$id', 'kind': kind}, name, bytes, onProgress: onProgress))['po']);

  Future<Download> download(int id, String kind) => api.download('orders.php', {'action': 'po_download', 'id': id, 'kind': kind == 'payment' ? 'payment' : 'invoice'});

  Future<J> inventory() async => J(await api.get('orders.php', {'action': 'po_inventory'}));

  // ── the Super Admin's Distributors ──
  Future<List<J>> distributors() async => J(await api.get('orders.php', {'action': 'po_dist_list'})).list('distributors');
  Future<J> geo() async => J.of((await api.get('orders.php', {'action': 'po_geo'}))['geo']);
  Future<List<J>> saveDistributor(Map<String, Object?> body) async => J(await api.post('orders.php', {'action': 'po_dist_save', ...body})).list('distributors');

  /// Without [confirm] nothing is deleted: the answer lists what would go with the Distributor.
  Future<J> deleteDistributor(int id, {bool confirm = false}) async => J(await api.post('orders.php', {'action': 'po_dist_delete', 'id': id, if (confirm) 'confirm': 1}));

  // ── the Distributor's own account ──
  Future<J> profile() async => J.of((await api.get('orders.php', {'action': 'po_profile'}))['profile']);
  Future<J> saveProfile({required String phone, required String email}) async => J.of((await api.post('orders.php', {'action': 'po_profile_save', 'phone': phone, 'email': email}))['profile']);
  Future<void> changePassword(String current, String next) => api.post('orders.php', {'action': 'po_password', 'current': current, 'password': next});
}

final poMetaProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(distRepositoryProvider).meta());
final poListProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(distRepositoryProvider).list());
final poInventoryProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(distRepositoryProvider).inventory());
final distributorsProvider = FutureProvider.autoDispose<List<J>>((ref) => ref.watch(distRepositoryProvider).distributors());
final poProfileProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(distRepositoryProvider).profile());

/// "HP DEF - 1X20L × 10, HP DEF - 1X5L × 4" (the web's itemsText).
String poItemsText(J p) => p.list('items').map((i) => '${i.s('item')} × ${i.s('ea')}').join(', ');

/// The web's PO_LBL (the Distributor's wording) and PO_ADM (Rohan Energy's).
String poStatusLabel(String status, {required bool admin}) {
  const dist = {'pending': 'Pending approval', 'approved': 'Approved: upload invoice', 'pod': 'Invoice uploaded: confirm payment', 'paid': 'Paid: upload receipt', 'completed': 'Completed', 'rejected': 'Rejected'};
  const adm = {'pending': 'Pending approval', 'approved': 'Approved: waiting for invoice', 'pod': 'Invoice uploaded: waiting for payment', 'paid': 'Paid: waiting for receipt', 'completed': 'Completed', 'rejected': 'Rejected'};
  return (admin ? adm : dist)[status] ?? status;
}
