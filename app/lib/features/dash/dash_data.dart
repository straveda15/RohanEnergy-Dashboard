import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:printing/printing.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';
import '../auth/application/session_controller.dart';

/// The Dashboard / Raw Data filters (the web's shared filter bar): months, zones, states, Regional Offices, products, order and payment
/// statuses (super admins), and the search text. They go to the server as `f` (JSON); the server drops any value that is not an option
/// (as the web's restoreFilters / msRebuild do) and sends back what it used (`filters.selected`).
class DashFilters {
  const DashFilters({this.m = const [], this.z = const [], this.s = const [], this.r = const [], this.i = const [], this.os = const [], this.ps = const [], this.q = ''});
  factory DashFilters.of(J j) => DashFilters(
      m: j.strings('m'), z: j.strings('z'), s: j.strings('s'), r: j.strings('r'), i: j.strings('i'), os: j.strings('os'), ps: j.strings('ps'), q: j.s('q'));
  final List<String> m, z, s, r, i, os, ps;
  final String q;

  static const keys = ['m', 'z', 's', 'r', 'i', 'os', 'ps'];
  List<String> operator [](String k) => switch (k) { 'm' => m, 'z' => z, 's' => s, 'r' => r, 'i' => i, 'os' => os, _ => ps };

  DashFilters withList(String k, List<String> v) => DashFilters(
      m: k == 'm' ? v : m, z: k == 'z' ? v : z, s: k == 's' ? v : s, r: k == 'r' ? v : r, i: k == 'i' ? v : i, os: k == 'os' ? v : os, ps: k == 'ps' ? v : ps, q: q);
  DashFilters withQ(String v) => DashFilters(m: m, z: z, s: s, r: r, i: i, os: os, ps: ps, q: v);

  bool get isEmpty => keys.every((k) => this[k].isEmpty) && q.trim().isEmpty;
  String get json => jsonEncode({for (final k in keys) k: this[k], 'q': q});

  @override
  bool operator ==(Object other) => other is DashFilters && other.json == json;
  @override
  int get hashCode => json.hashCode;
}

final dashRepositoryProvider = Provider<DashRepository>((ref) => DashRepository(ref.watch(apiClientProvider)));

/// api.php: the dashboard, the raw table, one outlet and every export, all worked out by the server (app-dash.php) exactly as the web
/// page works them out from the same rows.
class DashRepository {
  DashRepository(this.api);
  final ApiClient api;

  Future<J> view(DashFilters f) async => J(await api.get('api.php', {'action': 'dash_view', 'f': f.json}));
  Future<String> sig(DashFilters f) async => J(await api.get('api.php', {'action': 'dash_sig', 'f': f.json})).s('sig');
  Future<J> raw(DashFilters f, {String sort = 'date', int dir = -1, int limit = 300}) async =>
      J(await api.get('api.php', {'action': 'raw_view', 'f': f.json, 'sort': sort, 'dir': '$dir', 'limit': '$limit'}));
  Future<J> outlet(DashFilters f, String name) async => J(await api.get('api.php', {'action': 'outlet_dive', 'f': f.json, 'name': name}));
  Future<J> execHtml(DashFilters f) async => J(await api.get('api.php', {'action': 'exec_html', 'f': f.json}));

  /// Activity (the web's bell): super admins of Rohan Energy only; anybody else gets "No recent activity", as on the web.
  Future<List<J>> activity() async {
    try {
      return J(await api.get('api.php', {'action': 'audit_log', 'limit': '20'})).list('log');
    } catch (_) {
      return const [];
    }
  }

  /// The Excel report behind a download button (dash-reports.js): [key] mtd, item, outlets, proj, pending, transit, delivered, targets, mom,
  /// daily, state, product, productDaily, ro, trend, heatmap, top, data, full. "pending" is the list of orders waiting for approval (orders.php).
  Future<Download> report(DashFilters f, String key, [String? arg]) => key == 'pending'
      ? api.download('orders.php', {'action': 'dash_pending_xlsx'})
      : api.download('api.php', {'action': 'dash_report', 'key': key, 'arg': ?arg, 'f': f.json});

  /// The CSV files of the Export menu: the dashboard (by outlet) or the raw data ([raw]).
  Future<Download> csv(DashFilters f, {bool raw = false}) => api.download('api.php', {'action': 'dash_csv', if (raw) 'kind': 'raw', 'f': f.json});
}

/// HTML -> PDF on the phone (the Executive Summary). Replaced in widget tests (they have no web view).
final htmlToPdfProvider = Provider<Future<Uint8List> Function(String html)>((ref) => (html) => Printing.convertHtml(html: html)); // ignore: deprecated_member_use (still works on iOS and Android: proven on the simulators)

/// The user's name: the filters start empty again when another user signs in (the web keeps them per user, per browser tab).
final _who = Provider<String>((ref) {
  final s = ref.watch(sessionProvider).value;
  return s is AuthSignedIn ? s.session.user.username : '';
});

final dashFiltersProvider = NotifierProvider<DashFiltersNotifier, DashFilters>(DashFiltersNotifier.new);

class DashFiltersNotifier extends Notifier<DashFilters> {
  @override
  DashFilters build() {
    ref.watch(_who);
    return const DashFilters();
  }

  void set(DashFilters f) => state = f;
}

final dashViewProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(dashRepositoryProvider).view(ref.watch(dashFiltersProvider)));

/// The raw table's sort and how many rows are shown (the web's sortCol / sortDir / _rawLimit: back to 300 on a filter change).
class RawState {
  const RawState({this.sort = 'date', this.dir = -1, this.limit = 300});
  final String sort;
  final int dir, limit;
  @override
  bool operator ==(Object other) => other is RawState && other.sort == sort && other.dir == dir && other.limit == limit;
  @override
  int get hashCode => Object.hash(sort, dir, limit);
}

final rawStateProvider = NotifierProvider<RawStateNotifier, RawState>(RawStateNotifier.new);

class RawStateNotifier extends Notifier<RawState> {
  @override
  RawState build() {
    final keep = stateOrNull;
    ref.watch(dashFiltersProvider);
    return RawState(sort: keep?.sort ?? 'date', dir: keep?.dir ?? -1);
  }

  /// A header tap: the same column flips the order, another column sorts ascending (the web's sortData).
  void sortBy(String k) => state = RawState(sort: k, dir: state.sort == k ? -state.dir : 1, limit: state.limit);
  /// "Show 500 more" / "Show all" (n = 1e9, as the web).
  void more(int n) => state = RawState(sort: state.sort, dir: state.dir, limit: state.limit + n > 1000000000 ? 1000000000 : state.limit + n);
}

final rawViewProvider = FutureProvider.autoDispose<J>((ref) {
  final st = ref.watch(rawStateProvider);
  return ref.watch(dashRepositoryProvider).raw(ref.watch(dashFiltersProvider), sort: st.sort, dir: st.dir, limit: st.limit);
});
