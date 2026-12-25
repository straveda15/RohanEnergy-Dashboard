import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/util/format.dart';
import '../../core/theme/app_theme.dart';
import '../../core/util/json.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/common.dart';
import '../auth/application/session_controller.dart';
import '../files/file_actions.dart';
import '../orders/application/order_list_controller.dart';
import '../shell/live_updates.dart';
import 'sap_data.dart';
import 'sap_upload.dart';

/// The page's state: the filters and what the server answered for them (orders.js sapFilters / OM.sap).
class SapPageState {
  const SapPageState({this.f = const SapFilters(), this.data, this.loading = true, this.error});
  final SapFilters f;
  final SapList? data;
  final bool loading;
  final Object? error;
}

final sapPageProvider = NotifierProvider.autoDispose<SapPageController, SapPageState>(SapPageController.new);

class SapPageController extends Notifier<SapPageState> {
  int _seq = 0;

  @override
  SapPageState build() {
    Future.microtask(load);
    return const SapPageState();
  }

  Future<void> load({bool quiet = false}) async {
    final seq = ++_seq;
    if (!quiet) state = SapPageState(f: state.f, data: state.data, loading: true);
    try {
      final d = await ref.read(sapRepositoryProvider).list(state.f);
      if (seq != _seq) return;
      state = SapPageState(f: state.f.copyWith(page: d.page), data: d, loading: false);
      final dropped = _dropUnavailable(d);
      if (dropped != null) setFilters(dropped);
    } catch (e) {
      if (seq != _seq) return;
      state = SapPageState(f: state.f, data: state.data, loading: false, error: e);
    }
  }

  void setFilters(SapFilters f) {
    state = SapPageState(f: f, data: state.data, loading: true);
    load();
  }

  /// orders.js drawSapFilters: a remembered filter this user no longer has is dropped and the list read again. Null = nothing dropped.
  SapFilters? _dropUnavailable(SapList d) {
    final o = sapFilterOptions(d, state.f, admin: ref.read(ordersMetaProvider).value?.me.kind == 'admin');
    return o.fixed == state.f ? null : o.fixed;
  }
}

/// What the zone / state / region / district dropdowns offer (orders.js drawSapFilters), and the filters with what is not available taken out.
class SapFilterOptions {
  const SapFilterOptions(this.zones, this.showZone, this.states, this.showState, this.regions, this.showRegion, this.districts, this.fixed);
  final List<String> zones, states, districts;
  final List<SapRegion> regions;
  final bool showZone, showState, showRegion;
  final SapFilters fixed;
}

SapFilterOptions sapFilterOptions(SapList j, SapFilters f, {required bool admin}) {
  var g = f;
  final zones = <String>{for (final r in j.regions) r.sheetZone}.toList();
  final showZone = admin && zones.length > 1;
  if (!showZone || (g.sz.isNotEmpty && !zones.contains(g.sz))) g = g.copyWith(sz: '');
  final inZone = j.regions.where((r) => g.sz.isEmpty || r.sheetZone == g.sz).toList();
  final states = <String>{for (final r in inZone) if (r.state.isNotEmpty) r.state}.toList()..sort();
  if (g.state.isNotEmpty && !states.contains(g.state)) g = g.copyWith(state: '');
  if (states.length < 2) g = g.copyWith(state: '');
  final regs = inZone.where((r) => g.state.isEmpty || r.state == g.state).toList();
  if (g.ro.isNotEmpty && !regs.any((r) => r.ro == g.ro)) g = g.copyWith(ro: '');
  if (regs.length == 1) g = g.copyWith(ro: regs.first.ro);
  final dl = g.ro.isNotEmpty ? (j.districts[g.ro] ?? const <String>[]) : ({for (final r in regs) ...?j.districts[r.ro]}.toList()..sort());
  if (g.district.isNotEmpty && !dl.contains(g.district)) g = g.copyWith(district: '');
  return SapFilterOptions(zones, showZone, states, states.length > 1, regs, regs.length != 1, dl, g);
}

/// SAP Numbers: the outlets of this user's area, with search and filters, 50 a page; editors add, change and upload them.
class SapPage extends ConsumerStatefulWidget {
  const SapPage({super.key});

  @override
  ConsumerState<SapPage> createState() => _SapPageState();
}

class _SapPageState extends ConsumerState<SapPage> {
  final _q = TextEditingController();
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    _q.dispose();
    super.dispose();
  }

  SapPageController get _c => ref.read(sapPageProvider.notifier);

  Future<void> _template() async {
    final m = ScaffoldMessenger.of(context);
    try {
      final d = await ref.read(sapRepositoryProvider).template();
      if (mounted) await showFileReady(context, ref, d);
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text('Could not create the sheet: ${ErrorView.messageOf(e)}')));
    }
  }

  String _scopeText(SapList j, bool admin) {
    if (admin) return 'All zones';
    final me = ref.read(ordersMetaProvider).value?.me;
    if (me?.level == 'regional' && j.regions.length == 1) return '${roName(j.regions.first.ro)} region';
    final sz = <String>{for (final r in j.regions) r.sheetZone};
    return sz.length == 1 ? sz.first : ((me?.zones ?? const []).isNotEmpty ? me!.zones.join(' + ') : 'Your zone');
  }

  Future<void> _pick(String title, List<(String, String)> options, String current, void Function(String) done) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (ctx) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (ctx, sc) => ListView(controller: sc, children: [
          Padding(padding: const EdgeInsets.all(16), child: Text(title, style: Theme.of(ctx).textTheme.titleMedium)),
          for (final o in options)
            ListTile(title: Text(o.$2), trailing: o.$1 == current ? const Icon(Icons.check) : null, onTap: () => Navigator.pop(ctx, o.$1)),
        ]),
      ),
    );
    if (v != null) done(v);
  }

  @override
  Widget build(BuildContext context) {
    final st = ref.watch(sapPageProvider);
    final admin = ref.watch(ordersMetaProvider).value?.me.kind == 'admin';
    ref.listen(pollTickProvider, (_, _) {
      if (ModalRoute.of(context)?.isCurrent ?? true) _c.load(quiet: true);
    });
    final j = st.data;
    if (j == null) {
      return st.error != null ? ErrorView(message: ErrorView.messageOf(st.error!), onRetry: _c.load) : const LoadingView();
    }
    final f = st.f;
    final o = sapFilterOptions(j, f, admin: admin);
    final scope = _scopeText(j, admin);
    final filtered = f.q.isNotEmpty || f.sz.isNotEmpty || f.state.isNotEmpty || (f.ro.isNotEmpty && j.regions.length > 1) || f.district.isNotEmpty || f.sa.isNotEmpty;
    final where = [f.sz, f.state, if (f.ro.isNotEmpty && j.regions.length > 1) roName(f.ro), f.sa, f.district].where((x) => x.isNotEmpty).join(' › ');
    // the Sales area filter: the sales areas of the chosen region (or of the only region this user has)
    final saRo = f.ro.isNotEmpty ? f.ro : (o.regions.length == 1 ? o.regions.first.ro : '');
    final saList = saRo.isEmpty ? const <({String name, int count})>[] : j.salesAreasOf(saRo);
    final states = {for (final r in j.regions) if (r.state.isNotEmpty) r.state};
    final statesWith = {for (final r in j.regions) if (r.count > 0 && r.state.isNotEmpty) r.state};
    Widget chip(String label, bool on, VoidCallback tap, {Key? key}) => AppChip(key: key, label, selected: on, onTap: tap);

    return RefreshIndicator(
      onRefresh: _c.load,
      child: ListView(key: const Key('sap-list'), padding: const EdgeInsets.fromLTRB(12, 10, 12, 32), children: [
        StatGrid(children: [
          _metric('SAP numbers', fmtN(j.scopeTotal), scope),
          _metric('States', fmtN(states.length), '${fmtN(statesWith.length)} with SAP numbers', AppColors.green),
          _metric('Regions', fmtN(j.regions.length), j.regions.any((r) => r.count == 0) ? '${fmtN(j.regions.where((r) => r.count > 0).length)} with SAP numbers' : '', AppColors.amber),
          _metric('Districts', fmtN(j.districtsN), '', AppColors.purple),
        ]),
        FilterPanel(margin: const EdgeInsets.symmetric(vertical: 10), children: [
        TextField(
          key: const Key('sap-search'),
          controller: _q,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'SAP code, outlet, district, GSTIN…', contentPadding: EdgeInsets.symmetric(vertical: 10)),
          onChanged: (v) {
            _t?.cancel();
            _t = Timer(const Duration(milliseconds: 300), () => _c.setFilters(f.copyWith(q: v, page: 1)));
          },
        ),
        const SizedBox(height: 8),
        ChipWrap(children: [
            if (o.showZone)
              chip(f.sz.isEmpty ? 'Zone' : f.sz, f.sz.isNotEmpty, () => _pick('Zone', [('', 'All zones'), for (final z in o.zones) (z, z)], f.sz,
                  (v) => _c.setFilters(f.copyWith(sz: v, state: '', ro: '', district: '', sa: '', page: 1)))),
            if (o.showState)
              chip(f.state.isEmpty ? 'State' : f.state, f.state.isNotEmpty, () => _pick('State', [
                    ('', 'All states'),
                    for (final s in o.states) (s, '$s (${fmtN(j.regions.where((r) => (f.sz.isEmpty || r.sheetZone == f.sz) && r.state == s).fold<int>(0, (a, r) => a + r.count))})'),
                  ], f.state, (v) => _c.setFilters(f.copyWith(state: v, ro: '', district: '', sa: '', page: 1))), key: const Key('sap-f-state')),
            if (o.showRegion)
              chip(f.ro.isEmpty ? 'Region' : roName(f.ro), f.ro.isNotEmpty, () => _pick('Region', [('', 'All regions'), for (final r in o.regions) (r.ro, '${roName(r.ro)} (${fmtN(r.count)})')], f.ro,
                  (v) => _c.setFilters(f.copyWith(ro: v, district: '', sa: '', page: 1))), key: const Key('sap-f-region')),
            if (saList.isNotEmpty)
              chip(f.sa.isEmpty ? 'Sales area' : f.sa, f.sa.isNotEmpty,
                  () => _pick('Sales area', [('', 'All sales areas'), for (final a in saList) (a.name, '${a.name} (${fmtN(a.count)})')], f.sa, (v) => _c.setFilters(f.copyWith(sa: v, page: 1))),
                  key: const Key('sap-f-sa')),
            chip(f.district.isEmpty ? 'District' : f.district, f.district.isNotEmpty, () => _pick('District', [('', 'All districts'), for (final d in o.districts) (d, d)], f.district,
                (v) => _c.setFilters(f.copyWith(district: v, page: 1))), key: const Key('sap-f-district')),
            TextButton(
              onPressed: () {
                _q.clear();
                _c.setFilters(const SapFilters());
              },
              child: const Text('Reset'),
            ),
        ]),
        ]),
        Row(children: [
          Expanded(child: Text('SAP numbers — ${where.isEmpty ? scope : where} (${fmtN(j.total)}${filtered ? ' found' : ''})', key: const Key('sap-title'), style: Theme.of(context).textTheme.titleSmall)),
          TextButton.icon(key: const Key('sap-log'), onPressed: () => context.push('/changelog/sap'), icon: const Icon(Icons.history, size: 18), label: const Text('Log')),
        ]),
        if (j.canEdit)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Wrap(spacing: 8, children: [
              OutlinedButton.icon(key: const Key('sap-template'), onPressed: _template, icon: const Icon(Icons.download, size: 18), label: const Text('Sheet format')),
              OutlinedButton.icon(key: const Key('sap-upload'), onPressed: () => startSapUpload(context, ref, admin: admin && !(ref.read(sessionProvider).value is AuthSignedIn && (ref.read(sessionProvider).value as AuthSignedIn).session.user.nodelete)), icon: const Icon(Icons.upload_file, size: 18), label: const Text('Upload Excel')),
              FilledButton.icon(key: const Key('sap-add'), onPressed: () => context.push('/sap/new'), icon: const Icon(Icons.add, size: 18), label: const Text('Add SAP number')),
            ]),
          ),
        InfoNote(j.canEdit
            ? 'A change saved here applies to new orders straight away — the SAP code lookup on the New Order form reads this list. Orders that are already placed keep the details they were created with. To update many outlets at once use Upload Excel: you see every difference before it is saved.'
            : 'These are the SAP numbers of your region. Only the Super Admin and Zone Officers can add or change them — ask your Zone Officer for a correction.'),
        if (st.loading) const LinearProgressIndicator(),
        if (j.rows.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 40),
            child: EmptyView(
                message: filtered
                    ? (j.total == 0 && f.sz.isNotEmpty && f.q.isEmpty && f.state.isEmpty && f.ro.isEmpty && f.district.isEmpty && !j.regions.any((r) => r.sheetZone == f.sz && r.count > 0)
                        ? 'No SAP numbers have been loaded for ${f.sz} yet. Use Upload Excel or + Add SAP number to add them.'
                        : 'No SAP number matches these filters.')
                    : 'No SAP numbers have been loaded for your area yet.'),
          )
        else
          for (final r in j.rows) _SapCard(r, admin: admin, edit: j.canEdit),
        if (j.pages > 1)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(children: [
              Expanded(child: Text('Showing ${fmtN((j.page - 1) * j.per + 1)}–${fmtN((j.page * j.per).clamp(0, j.total))} of ${fmtN(j.total)}', style: const TextStyle(fontSize: 13))),
              OutlinedButton(key: const Key('sap-prev'), onPressed: j.page < 2 ? null : () => _c.setFilters(f.copyWith(page: j.page - 1)), child: const Text('‹ Prev')),
              const SizedBox(width: 8),
              OutlinedButton(key: const Key('sap-next'), onPressed: j.page >= j.pages ? null : () => _c.setFilters(f.copyWith(page: j.page + 1)), child: const Text('Next ›')),
            ]),
          ),
      ]),
    );
  }
}

StatTile _metric(String label, String value, String sub, [Color accent = AppColors.primary]) =>
    StatTile(label: label, value: value, sub: sub, accent: accent, valueKey: Key('sap-metric-$label'));

class _SapCard extends StatelessWidget {
  const _SapCard(this.r, {required this.admin, required this.edit});
  final J r;
  final bool admin, edit;
  @override
  Widget build(BuildContext context) {
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    final code = r.s('sap_code');
    return Card(
      key: Key('sap-row-$code'),
      margin: const EdgeInsets.only(top: 8),
      child: InkWell(
        onTap: () => context.push('/sap/edit', extra: r),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(code, style: const TextStyle(fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(edit ? 'Edit' : 'View', style: TextStyle(color: Theme.of(context).colorScheme.primary, fontSize: 13)),
            ]),
            Text(r.s('outlet_name'), style: const TextStyle(fontWeight: FontWeight.w600)),
            Text([roName(r.s('ro')), if (admin) r.s('sheet_zone'), r.s('state').isEmpty ? '—' : r.s('state'), r.s('district').isEmpty ? '—' : r.s('district')].join(' · '), style: sub),
            if (r.s('sales_area').isNotEmpty) Text(r.s('sa_show').isNotEmpty ? r.s('sa_show') : r.s('sales_area'), style: sub),
            Text('${r.s('phone').isEmpty ? '—' : r.s('phone')} · ${r.s('gstin').isEmpty ? 'No GSTIN' : r.s('gstin')}', style: sub),
            Text(r.s('updated_at').isNotEmpty ? 'Last changed by ${r.s('updated_by')} · ${fmtDate(r.s('updated_at'))}' : 'Original list', style: sub),
          ]),
        ),
      ),
    );
  }
}
