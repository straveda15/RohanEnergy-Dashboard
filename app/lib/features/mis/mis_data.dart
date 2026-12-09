import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';
import '../auth/application/session_controller.dart';

/// mis.js: the four sheets of the MIS workbook ("MIS MTD" + the month).
const misSheets = [(1, 'SECONDARY RO_BZR Wise', 'Data'), (2, 'Region Wise', 'Region Wise'), (3, 'SA Wise', 'SA Wise'), (4, 'MOM Secondary Sales State wise', 'State wise')];

/// The data sheet's columns, as in Excel: key, heading, kind, suggestion list.
const misCols = [
  ('d', 'Date', 'date', null), ('t', 'Sale Type ( HPCL Retail Outlet /Bazaar', 'text', 't'), ('o', 'Retail Outlet Name / Bazaar Direct Customer', 'text', null),
  ('s', 'SAP Code', 'text', null), ('l', 'Location /Address', 'text', null), ('di', 'District', 'text', null), ('st', 'State', 'text', 'st'), ('sa', 'Sales Area', 'text', 'sa'),
  ('ro', 'Regional Office', 'text', 'ro'), ('z', 'Zone', 'text', 'z'), ('i', 'Item Name', 'text', 'i'), ('e', 'Volume in EA', 'num', null), ('v', 'Volume in Litres', 'num', null),
];

const misMon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const misPer = 100;

final _fmt = NumberFormat('#,##,##0.##', 'en_IN');

/// mis.js fmt: toLocaleString('en-IN', {maximumFractionDigits: 2}); empty for no value
String misFmt(Object? v) {
  if (v == null || v == '') return '';
  final n = v is num ? v : num.tryParse('$v');
  return n == null ? 'NaN' : _fmt.format(n);
}

/// 2026-12-04 -> 04/12/2026
String misDate(String d) => d.length >= 10 ? '${d.substring(8, 10)}/${d.substring(5, 7)}/${d.substring(0, 4)}' : d;

/// 2026-12 -> Dec-26
String misMonth(String m) => m.length >= 7 ? '${misMon[int.parse(m.substring(5, 7)) - 1]}-${m.substring(2, 4)}' : m;

/// 2026-11-06 12:41:05 -> 6 Nov, 12:41
String misWhen(String s) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2}) (\d{2}):(\d{2})').firstMatch(s);
  return m == null ? '' : '${int.parse(m[3]!)} ${misMon[int.parse(m[2]!) - 1]}, ${m[4]}:${m[5]}';
}

/// The NBSP of the workbook's texts are shown as spaces (mis.js nbsp)
String misText(Object? v) => (v == null ? '' : '$v').replaceAll(' ', ' ');

/// The MIS page's sheet and filters (the web keeps them for the browser tab; here for the session).
class MisQuery {
  const MisQuery({this.sheet = 1, this.month = '', this.zone = '', this.state = '', this.q = '', this.sort = 'desc', this.page = 1});
  final int sheet, page;
  final String month, zone, state, q, sort;
  MisQuery copyWith({int? sheet, String? month, String? zone, String? state, String? q, String? sort, int? page}) =>
      MisQuery(sheet: sheet ?? this.sheet, month: month ?? this.month, zone: zone ?? this.zone, state: state ?? this.state, q: q ?? this.q, sort: sort ?? this.sort, page: page ?? this.page);

  /// mis.js query(): the data sheet's page; the pivot reports for sheets 2-4
  Map<String, Object?> get params => {
        'action': 'get', 'per': '$misPer', 'sort': sort, 'page': '$page', 'lists': '1',
        if (month.isNotEmpty) 'month': month, if (zone.isNotEmpty) 'zone': zone, if (state.isNotEmpty) 'state': state, if (q.isNotEmpty) 'q': q,
        if (sheet != 1) 'pivots': '1',
      };
  Map<String, Object?> get filter => {'month': month, 'zone': zone, 'state': state, 'q': q};
}

final _who = Provider<String>((ref) {
  final s = ref.watch(sessionProvider).value;
  return s is AuthSignedIn ? s.session.user.username : '';
});

final misQueryProvider = NotifierProvider<MisQueryNotifier, MisQuery>(MisQueryNotifier.new);

class MisQueryNotifier extends Notifier<MisQuery> {
  @override
  MisQuery build() {
    ref.watch(_who);
    return const MisQuery();
  }

  void set(MisQuery q) => state = q;
}

final misRepositoryProvider = Provider<MisRepository>((ref) => MisRepository(ref.watch(apiClientProvider)));

/// mis.php: every figure, check and permission is the server's.
class MisRepository {
  MisRepository(this.api);
  final ApiClient api;

  Future<J> get(MisQuery q) async => J(await api.get('mis.php', q.params));
  Future<int> ver() async => J(await api.get('mis.php', {'action': 'ver'})).i('rev');
  Future<J> outlet(String sap) async => J(await api.get('mis.php', {'action': 'outlet', 'sap': sap}));

  /// One row's fields ([id] null = a new row); [ver] = the row's version the edit started from (409 if somebody changed it since).
  Future<J> saveRow({int? id, required Map<String, Object?> f, int? ver}) async =>
      J(await api.post('mis.php', {'action': 'save_row', 'id': ?id, 'f': f, 'ver': ?ver}));
  Future<J> deleteRow(int id) async => J(await api.post('mis.php', {'action': 'delete_row', 'id': id}));

  /// The ticked rows, or every row that matches the filter ([all]).
  Future<J> deleteRows({List<int>? ids, Map<String, Object?>? all}) async =>
      J(await api.post('mis.php', {'action': 'delete_rows', if (all != null) ...{'all': true, 'filter': all} else 'ids': ids}));

  /// The workbook, in the original layout, with the rows of the current filters.
  Future<Download> download(MisQuery q) =>
      api.download('mis.php', {'action': 'download', if (q.month.isNotEmpty) 'month': q.month, if (q.zone.isNotEmpty) 'zone': q.zone, if (q.state.isNotEmpty) 'state': q.state, if (q.q.isNotEmpty) 'q': q.q});

  /// An Excel / CSV file read on the server as the web's browser reads it (nothing saved): the rows and the upload window's texts.
  Future<J> readUpload(String name, List<int> bytes, {void Function(int, int)? onProgress}) async =>
      J(await api.upload('mis.php', {'action': 'read_upload'}, name, bytes, onProgress: onProgress));

  /// Saves the rows read: mode replace (Super Admin) or append.
  Future<J> import(List<Object?> rows, String mode, String name) async => J(await api.post('mis.php', {'action': 'import', 'rows': rows, 'mode': mode, 'name': name}));
}
