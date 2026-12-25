import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';

/// The fields of a SAP number the web's form sends (orders.js SAP_KEYS), in its order.
const sapKeys = ['sap_code', 'outlet_name', 'ro', 'district', 'sales_area', 'address', 'phone', 'pincode', 'gstin', 'pan', 'inv_name', 'inv_address', 'inv_state', 'inv_pincode', 'inv_pan', 'inv_gstin'];

/// orders.js SAP_LBL: the names of the fields in the history and the upload review.
const sapLabels = {
  'sap_code': 'SAP code', 'outlet_name': 'Outlet name', 'sheet_zone': 'Zone', 'zone': 'Portal zone', 'state': 'State', 'ro': 'Region', 'district': 'District',
  'sales_area': 'Sales area', 'address': 'Address', 'phone': 'Phone', 'pincode': 'Pincode', 'gstin': 'GSTIN', 'pan': 'PAN', 'inv_name': 'Invoice-to name',
  'inv_address': 'Invoice-to address', 'inv_state': 'Invoice-to state', 'inv_pincode': 'Invoice-to pincode', 'inv_pan': 'Invoice-to PAN', 'inv_gstin': 'Invoice-to GSTIN',
};

/// orders.js roName: "BHOPAL RET RO" -> "Bhopal" (display only).
String roName(String r) => r
    .replaceFirst(RegExp(r'\s+RET(AIL)?(\s+(RO|REG\w*))?$', caseSensitive: false), '')
    .toLowerCase()
    .replaceAllMapped(RegExp(r'(^|\s)\S'), (m) => m[0]!.toUpperCase());

class SapFilters {
  const SapFilters({this.q = '', this.sz = '', this.state = '', this.ro = '', this.district = '', this.sa = '', this.page = 1});
  final String q, sz, state, ro, district, sa;
  final int page;
  SapFilters copyWith({String? q, String? sz, String? state, String? ro, String? district, String? sa, int? page}) => SapFilters(
      q: q ?? this.q, sz: sz ?? this.sz, state: state ?? this.state, ro: ro ?? this.ro, district: district ?? this.district, sa: sa ?? this.sa, page: page ?? this.page);
  @override
  bool operator ==(Object other) =>
      other is SapFilters && other.q == q && other.sz == sz && other.state == state && other.ro == ro && other.district == district && other.sa == sa && other.page == page;
  @override
  int get hashCode => Object.hash(q, sz, state, ro, district, sa, page);
  Map<String, Object?> get query => {
        'page': '$page', if (q.isNotEmpty) 'q': q, if (sz.isNotEmpty) 'sheet_zone': sz, if (state.isNotEmpty) 'state': state, if (ro.isNotEmpty) 'ro': ro,
        if (district.isNotEmpty) 'district': district,
        if (sa.isNotEmpty) 'sales_area': sa,
      };
}

/// A region of the SAP list (scope.regions / edit_regions).
class SapRegion {
  SapRegion(J j) : ro = j.s('ro'), sheetZone = j.s('sheet_zone'), zone = j.s('zone'), state = j.s('state'), count = j.i('count');
  final String ro, sheetZone, zone, state;
  final int count;
}

class SapList {
  SapList(this.j)
      : rows = j.list('rows'),
        regions = [for (final r in j.obj('scope').list('regions')) SapRegion(r)],
        editRegions = [for (final r in j.list('edit_regions')) SapRegion(r)],
        districts = j.obj('scope').obj('districts').m.map((k, v) => MapEntry(k, [for (final x in (v as List? ?? const [])) '$x']));
  final J j;
  final List<J> rows;
  final List<SapRegion> regions, editRegions;
  final Map<String, List<String>> districts;

  /// The sales areas of a region (the FY27 names) with their outlet counts: scope.sales_areas.
  List<({String name, int count})> salesAreasOf(String ro) => [for (final x in j.obj('scope').obj('sales_areas').list(ro)) (name: x.s('name'), count: x.i('count'))];
  List<String> get regionKeysWithSa => j.obj('scope').obj('sales_areas').m.keys.toList();
  int get total => j.i('total');
  int get page => j.i('page');
  int get pages => j.i('pages');
  int get per => j.i('per');
  bool get canEdit => j.b('can_edit');
  int get scopeTotal => j.obj('scope').i('total');
  int get districtsN => j.obj('scope').i('districts_n');
  SapRegion? region(String ro) => [...editRegions, ...regions].where((r) => r.ro == ro).firstOrNull;
}

final sapRepositoryProvider = Provider<SapRepository>((ref) => SapRepository(ref.watch(apiClientProvider)));

/// orders.php for the SAP Numbers page. Who may see and change what is decided by the server.
class SapRepository {
  SapRepository(this.api);
  final ApiClient api;

  Future<SapList> list(SapFilters f) async => SapList(J(await api.get('orders.php', {'action': 'sap_list', ...f.query})));

  /// Adds (orig empty) or changes a SAP number. Field errors come back in ApiException.fields.
  Future<J> save(String orig, Map<String, String> values) async => J(await api.post('orders.php', {'action': 'sap_save', 'orig': orig, ...values}));

  /// The "Sheet format" workbook (the columns the upload expects).
  Future<Download> template() => api.download('orders.php', {'action': 'sap_template'});

  /// Delete a SAP number (Rohan Super Admin, not an Admin account): without [confirm] nothing is deleted, the answer says what the number is used by.
  Future<J> delete(String code, {bool confirm = false}) async => J(await api.post('orders.php', {'action': 'sap_delete', 'code': code, if (confirm) 'confirm': 1}));

  Future<List<J>> history(String code) async => J(await api.get('orders.php', {'action': 'sap_history', 'code': code})).list('history');

  /// The Excel / CSV file itself: the server reads it exactly as the web does and answers with the preview (nothing is saved) and the rows it read.
  Future<J> importFile(String name, List<int> bytes, {void Function(int, int)? onProgress}) async =>
      J(await api.upload('orders.php', {'action': 'sap_import', 'mode': 'preview'}, name, bytes, onProgress: onProgress));

  /// Saves what the preview showed, as the web does: the rows of the new / changed outlets, or the whole sheet when outlets are removed.
  Future<J> importApply({required List<Object?> rows, required bool add, required bool update, int remove = 0}) async => J(await api.post('orders.php', {
        'action': 'sap_import', 'mode': 'apply', 'add': add, 'update': update, 'rows': rows, if (remove > 0) 'remove': true, if (remove > 0) 'remove_n': remove,
      }));

  /// The change log of a page (area sap | mis | foc), 50 entries a page, newest first.
  Future<J> changeLog(String area, {int page = 1, String q = ''}) async =>
      J(await api.get('orders.php', {'action': 'change_log', 'area': area, 'page': '$page', if (q.isNotEmpty) 'q': q}));
}
