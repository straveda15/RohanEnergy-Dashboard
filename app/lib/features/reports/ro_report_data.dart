import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';

/// The RO Report's filters (orders.js rrFilters). The month only fills in the dates; the dates go to the server.
class RoFilters {
  const RoFilters({this.from = '', this.to = '', this.month = '', this.org = '', this.zone = '', this.q = ''});
  final String from, to, month, org, zone, q;
  RoFilters copyWith({String? from, String? to, String? month, String? org, String? zone, String? q}) =>
      RoFilters(from: from ?? this.from, to: to ?? this.to, month: month ?? this.month, org: org ?? this.org, zone: zone ?? this.zone, q: q ?? this.q);
  Map<String, Object?> get query => {'from': from, 'to': to, 'org': org, 'zone': zone, 'q': q};
  @override
  bool operator ==(Object other) => other is RoFilters && other.from == from && other.to == to && other.month == month && other.org == org && other.zone == zone && other.q == q;
  @override
  int get hashCode => Object.hash(from, to, month, org, zone, q);
}

/// orders.js rrMonthRange: "2026-12" -> 1 Dec ... 31 Dec (calendar only).
(String, String) monthRange(String v) {
  final m = RegExp(r'^(\d{4})-(\d{2})$').firstMatch(v);
  if (m == null) return ('', '');
  final y = int.parse(m[1]!), mo = int.parse(m[2]!);
  final last = DateTime(y, mo + 1, 0).day;
  return ('$v-01', '$v-${'$last'.padLeft(2, '0')}');
}

final roReportRepositoryProvider = Provider<RoReportRepository>((ref) => RoReportRepository(ref.watch(apiClientProvider)));

class RoReportRepository {
  RoReportRepository(this.api);
  final ApiClient api;

  /// The report with the web's view worked out by the server (view=1): the filtered teams, the cards and every team's totals.
  Future<J> view(RoFilters f) async => J(await api.get('orders.php', {'action': 'ro_report', 'view': '1', ...f.query}));

  /// The Excel file the web downloads: everybody on screen, or one Regional Officer ([only] = username).
  Future<Download> excel(RoFilters f, {String? only}) =>
      api.download('orders.php', {'action': 'ro_report_xlsx', 'from': f.from, 'to': f.to, if (only == null) 'org': f.org, if (only == null) 'zone': f.zone, if (only == null) 'q': f.q, 'only': ?only});
}

final roFiltersProvider = NotifierProvider<RoFiltersNotifier, RoFilters>(RoFiltersNotifier.new);

class RoFiltersNotifier extends Notifier<RoFilters> {
  @override
  RoFilters build() => const RoFilters();
  void set(RoFilters f) => state = f;
}

final roReportProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(roReportRepositoryProvider).view(ref.watch(roFiltersProvider)));
