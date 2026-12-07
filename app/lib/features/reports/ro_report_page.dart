import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../files/file_actions.dart';
import '../orders/application/order_list_controller.dart';
import '../sap/sap_data.dart';
import '../shell/live_updates.dart';
import 'ro_report_data.dart';

final _money2 = NumberFormat('#,##,##0.00', 'en_IN');
String money2(num n) => _money2.format(n);
const _mon = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const orgLabel = {'rohan': 'Rohan Energy', 'hpcl': 'HPCL'};

/// "2026-12-03 10:00" -> "3 Dec 2026" (the web's fmtDS for the report)
String dShort(String s) => s.isEmpty ? '—' : fmtDate(s);

/// Downloads an Excel report and offers Open / Share / Save.
Future<void> downloadRoExcel(BuildContext context, WidgetRef ref, RoFilters f, {String? only}) async {
  final m = ScaffoldMessenger.of(context);
  m.showSnackBar(const SnackBar(content: Text('Preparing the Excel file…'), duration: Duration(seconds: 2)));
  try {
    final d = await ref.read(roReportRepositoryProvider).excel(f, only: only);
    if (context.mounted) await showFileReady(context, ref, d);
  } on ApiException catch (e) {
    m.showSnackBar(SnackBar(content: Text(e.message)));
  }
}

/// RO Report (Zone Officers, Super Admins): every Regional Officer's orders, with the web's filters; the figures and totals are the server's.
class RoReportPage extends ConsumerStatefulWidget {
  const RoReportPage({super.key});

  @override
  ConsumerState<RoReportPage> createState() => _RoReportPageState();
}

class _RoReportPageState extends ConsumerState<RoReportPage> {
  late final _q = TextEditingController(text: ref.read(roFiltersProvider).q);
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _set(RoFilters f) => ref.read(roFiltersProvider.notifier).set(f);

  Future<void> _pick(String title, List<(String, String)> opts, String cur, void Function(String) done) async {
    final v = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => ListView(shrinkWrap: true, children: [
        Padding(padding: const EdgeInsets.all(16), child: Text(title, style: Theme.of(ctx).textTheme.titleMedium)),
        for (final o in opts) ListTile(title: Text(o.$2), trailing: o.$1 == cur ? const Icon(Icons.check) : null, onTap: () => Navigator.pop(ctx, o.$1)),
      ]),
    );
    if (v != null) done(v);
  }

  @override
  Widget build(BuildContext context) {
    final f = ref.watch(roFiltersProvider);
    final a = ref.watch(roReportProvider);
    final me = ref.watch(ordersMetaProvider).value?.me;
    final admin = me?.kind == 'admin';
    ref.listen(pollTickProvider, (_, _) {
      if (ModalRoute.of(context)?.isCurrent ?? true) ref.invalidate(roReportProvider);
    });
    final j = a.value;
    if (j == null) return a.hasError ? ErrorView(message: 'Could not load the report: ${ErrorView.messageOf(a.error!)}', onRetry: () => ref.invalidate(roReportProvider)) : const LoadingView();
    final v = j.obj('view');
    final all = v.obj('cards');
    final from = j.s('from'), to = j.s('to');
    final period = from.isNotEmpty || to.isNotEmpty ? 'Orders dated ${from.isNotEmpty ? fmtDate(from) : 'the start'} – ${to.isNotEmpty ? fmtDate(to) : 'today'}' : 'All orders so far';
    final now = DateTime.now();
    final months = [for (var i = 0; i < 12; i++) DateTime(now.year, now.month - i)];
    Widget chip(String label, bool on, VoidCallback tap, {Key? key}) => Padding(padding: const EdgeInsets.only(right: 6), child: FilterChip(key: key, label: Text(label), selected: on, onSelected: (_) => tap()));
    final groups = v.list('groups');
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(roReportProvider),
      child: ListView(key: const Key('ro-report'), padding: const EdgeInsets.fromLTRB(12, 10, 12, 32), children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          _Card('Regional Officers', fmtN(all.n('n')), period),
          _Card('Orders handled', fmtN(all.n('total')), '${fmtN(all.n('litres'))} L · ₹${money2(all.n('amount'))}'),
          _Card('Pending', fmtN(all.n('pending')), 'Waiting for approval', color: const Color(0xFFB45309)),
          _Card('In transit', fmtN(all.n('transit')), 'Approved, not yet delivered', color: const Color(0xFF1A56DB)),
          _Card('Completed', fmtN(all.n('completed')), 'Delivery confirmed', color: const Color(0xFF047857)),
          _Card('Rejected', fmtN(all.n('rejected')), '', color: const Color(0xFFC81E1E)),
        ]),
        const SizedBox(height: 10),
        SizedBox(
          height: 46,
          child: ListView(scrollDirection: Axis.horizontal, children: [
            chip(f.month.isEmpty ? 'Month' : '${_mon[int.parse(f.month.substring(5)) - 1]} ${f.month.substring(0, 4)}', f.month.isNotEmpty,
                () => _pick('Month', [('', 'All months'), for (final m in months) ('${m.year}-${'${m.month}'.padLeft(2, '0')}', '${_mon[m.month - 1]} ${m.year}')], f.month, (x) {
                      final r = monthRange(x);
                      _set(f.copyWith(month: x, from: r.$1, to: r.$2));
                    }), key: const Key('ro-f-month')),
            chip(f.from.isEmpty && f.to.isEmpty || f.month.isNotEmpty ? 'Dates' : '${f.from.isEmpty ? '…' : fmtDate(f.from)} – ${f.to.isEmpty ? '…' : fmtDate(f.to)}', f.month.isEmpty && (f.from.isNotEmpty || f.to.isNotEmpty), () async {
              final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: DateTime(now.year + 1));
              String d(DateTime x) => '${x.year}-${'${x.month}'.padLeft(2, '0')}-${'${x.day}'.padLeft(2, '0')}';
              if (r != null) _set(f.copyWith(from: d(r.start), to: d(r.end), month: ''));
            }),
            if (admin && me?.hsuper != true)
              chip(f.org.isEmpty ? 'Organization' : orgLabel[f.org]!, f.org.isNotEmpty, () => _pick('Organization', [('', 'All'), ('rohan', 'Rohan Energy'), ('hpcl', 'HPCL')], f.org, (x) => _set(f.copyWith(org: x)))),
            if (admin) chip(f.zone.isEmpty ? 'Zone' : f.zone, f.zone.isNotEmpty, () => _pick('Zone', [('', 'All'), for (final z in v.strings('zones')) (z, z)], f.zone, (x) => _set(f.copyWith(zone: x)))),
            TextButton(
              onPressed: () {
                _q.clear();
                _set(const RoFilters());
              },
              child: const Text('Reset'),
            ),
          ]),
        ),
        Row(children: [
          Expanded(
            child: TextField(
              key: const Key('ro-search'),
              controller: _q,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Officer, region, sales area…', border: OutlineInputBorder(), isDense: true),
              onChanged: (x) {
                _t?.cancel();
                _t = Timer(const Duration(milliseconds: 350), () => _set(f.copyWith(q: x)));
              },
            ),
          ),
          const SizedBox(width: 8),
          FilledButton.icon(key: const Key('ro-excel'), onPressed: all.n('n') > 0 ? () => downloadRoExcel(context, ref, f) : null, icon: const Icon(Icons.download, size: 18), label: const Text('Excel')),
        ]),
        if (a.isLoading) const Padding(padding: EdgeInsets.only(top: 6), child: LinearProgressIndicator()),
        const SizedBox(height: 6),
        if (groups.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 40), child: EmptyView(message: 'Nothing to show for this selection.')),
        for (final g in groups) _Group(g, admin: admin, q: f.q.trim().isNotEmpty, filters: f),
        if (v.list('no_team').isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text('No Regional Officers yet: ${v.list('no_team').map((g) => '${g.s('label')} (${g.s('org_name')})').join(', ')}.', key: const Key('ro-no-team'), style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
          ),
      ]),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.label, this.value, this.sub, {this.color});
  final String label, value, sub;
  final Color? color;
  @override
  Widget build(BuildContext context) => Container(
        width: 168,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: Theme.of(context).colorScheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(10)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(label, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
          Text(value, key: Key('ro-card-$label'), style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: color)),
          Text(sub, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B7280))),
        ]),
      );
}

String _pct(Object? p) => p == null ? '—' : '$p%';

class _Group extends ConsumerWidget {
  const _Group(this.g, {required this.admin, required this.q, required this.filters});
  final J g;
  final bool admin, q;
  final RoFilters filters;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final officers = g.list('officers');
    final t = g.obj('team_totals');
    final own = g.obj('own').i('total');
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    final zone = g.s('sheet_zone').isNotEmpty ? g.s('sheet_zone') : g.s('zone');
    return Card(
      key: Key('ro-group-${g.s('username')}'),
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text(g.s('label'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
            Chip(label: Text(orgLabel[g.s('org')] ?? g.s('org'), style: const TextStyle(fontSize: 11)), visualDensity: VisualDensity.compact),
          ]),
          Text('Zone Officer · $zone${g.s('sheet_zone').isNotEmpty && g.s('zone').isNotEmpty && admin ? ' (${g.s('zone')})' : ''}'
              '${own > 0 ? ' · placed ${fmtN(own)} order${own == 1 ? '' : 's'} themselves (not counted below)' : ''}', style: sub),
          const SizedBox(height: 6),
          if (officers.isEmpty)
            Text(q ? 'No match.' : 'No Regional Officers yet. ${admin ? '' : 'Add them from the “Regional Officers” tab.'}', style: sub)
          else ...[
            for (final o in officers) _OfficerTile(g, o, filters: filters),
            if (officers.length > 1)
              Container(
                key: Key('ro-team-total-${g.s('username')}'),
                margin: const EdgeInsets.only(top: 6),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(color: const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(8)),
                child: Text('Total — ${officers.length} Regional Officers: ${fmtN(t.n('total'))} orders · ${fmtN(t.n('pending'))} pending · ${fmtN(t.n('transit'))} in transit · '
                    '${fmtN(t.n('completed'))} completed · ${fmtN(t.n('rejected'))} rejected · ${_pct(t['done_pct'])} done · ${fmtN(t.n('litres'))} L · ₹${money2(t.n('amount'))}',
                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              ),
          ],
        ]),
      ),
    );
  }
}

class _OfficerTile extends ConsumerWidget {
  const _OfficerTile(this.g, this.o, {required this.filters});
  final J g, o;
  final RoFilters filters;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = o.obj('totals');
    final sa = o.strings('sales_areas');
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    Widget n(String label, num v, Color c) => Padding(
          padding: const EdgeInsets.only(right: 10),
          child: Text.rich(TextSpan(children: [TextSpan(text: fmtN(v), style: TextStyle(fontWeight: FontWeight.w700, color: v > 0 ? c : const Color(0xFF9CA3AF))), TextSpan(text: ' $label', style: sub)])),
        );
    return InkWell(
      key: Key('ro-officer-${o.s('username')}'),
      onTap: () => context.push('/roreport/officer', extra: (g, o)),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(child: Text('${o.s('label')}  ', style: const TextStyle(fontWeight: FontWeight.w600))),
            IconButton(
              key: Key('ro-xlsx-${o.s('username')}'),
              tooltip: 'Download ${o.s('label')}\'s report with every order',
              icon: const Icon(Icons.download_outlined, size: 20),
              onPressed: () => downloadRoExcel(context, ref, filters, only: o.s('username')),
            ),
          ]),
          Text('${o.s('username')} · ${roName(o.s('region')).isEmpty ? '—' : roName(o.s('region'))} · ${sa.isEmpty ? '—' : '${sa.take(3).join(', ')}${sa.length > 3 ? ' + ${sa.length - 3} more' : ''}'}', style: sub),
          const SizedBox(height: 4),
          Wrap(runSpacing: 2, children: [
            n('orders', t.n('total'), const Color(0xFF111827)),
            n('pending', t.n('pending'), const Color(0xFFB45309)),
            n('in transit', t.n('transit'), const Color(0xFF1A56DB)),
            n('completed', t.n('completed'), const Color(0xFF047857)),
            n('rejected', t.n('rejected'), const Color(0xFFC81E1E)),
          ]),
          Text('${_pct(o['done_pct'])} done · ${fmtN(t.n('litres'))} L · ₹${money2(t.n('amount'))} · last order ${t.s('last').isEmpty ? '—' : dShort(t.s('last'))}'
              '${t.n('pending') > 0 && t.s('oldest').isNotEmpty ? ' · oldest pending ${dShort(t.s('oldest'))}' : ''}', style: sub),
        ]),
      ),
    );
  }
}

/// One Regional Officer: every order (tap for every detail) and the orders by sales area.
class RoOfficerScreen extends ConsumerWidget {
  const RoOfficerScreen({super.key, required this.g, required this.o});
  final J g, o;

  static const _st = {'pending': ('Pending', Color(0xFFB45309)), 'transit': ('In transit', Color(0xFF1A56DB)), 'completed': ('Completed', Color(0xFF047857)), 'rejected': ('Rejected', Color(0xFFC81E1E))};

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = o.obj('totals');
    final sa = o.strings('sales_areas');
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    final orders = o.list('orders');
    return Scaffold(
      appBar: AppBar(title: Text(o.s('label'))),
      body: ListView(key: const Key('ro-officer'), padding: const EdgeInsets.fromLTRB(12, 10, 12, 32), children: [
        Text('${roName(o.s('region')).isEmpty ? '—' : roName(o.s('region'))} · ${sa.length} sales area${sa.length == 1 ? '' : 's'} · ${fmtN(t.n('total'))} order${t.n('total') == 1 ? '' : 's'}, '
            '${fmtN(t.n('completed'))} completed, ${fmtN(t.n('pending'))} pending', style: sub),
        const SizedBox(height: 8),
        FilledButton.icon(
          key: const Key('ro-officer-xlsx'),
          onPressed: () => downloadRoExcel(context, ref, ref.read(roFiltersProvider), only: o.s('username')),
          icon: const Icon(Icons.download, size: 18),
          label: Text('Download ${o.s('label')}\'s report (Excel)'),
        ),
        const SizedBox(height: 12),
        Text('Orders — every detail', style: Theme.of(context).textTheme.titleSmall),
        if (orders.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 16), child: Text('No orders in this period.')),
        for (final x in orders) _OrderTile(x, _st),
        const SizedBox(height: 14),
        Text('Orders by sales area (SA)', style: Theme.of(context).textTheme.titleSmall),
        if (o.list('by_sales_area').isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 12), child: Text('No sales areas assigned.')),
        for (final d in o.list('by_sales_area'))
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(d.s('sales_area').isEmpty ? '—' : d.s('sales_area'), style: const TextStyle(fontWeight: FontWeight.w600)),
            subtitle: Text('${d.s('ro').isNotEmpty && d.s('ro') != o.s('region') ? '${roName(d.s('ro'))} · ' : ''}${fmtN(d.n('total'))} orders · ${fmtN(d.n('pending'))} pending · '
                '${fmtN(d.n('transit'))} in transit · ${fmtN(d.n('completed'))} completed · ${fmtN(d.n('rejected'))} rejected · ${fmtN(d.n('litres'))} L'),
          ),
      ]),
    );
  }
}

class _OrderTile extends StatelessWidget {
  const _OrderTile(this.x, this.st);
  final J x;
  final Map<String, (String, Color)> st;
  @override
  Widget build(BuildContext context) {
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    final s = st[x.s('stage')] ?? (x.s('stage'), const Color(0xFF6B7280));
    final items = x.list('items');
    final unpriced = x.b('unpriced') && !items.any((i) => i.has('amount'));
    final amt = unpriced ? '—' : '₹${money2(x.n('total'))}${x.b('est') ? ' est.' : ''}';
    Widget kv(String k, String v, [String? extra]) => v.isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(width: 130, child: Text(k, style: sub)),
              Expanded(child: Text(extra == null || extra.isEmpty ? v : '$v\n$extra', style: const TextStyle(fontSize: 13))),
            ]),
          );
    String dt(String v) => v.isEmpty ? '' : '${fmtDate(v)}${v.length >= 16 ? ' ${v.substring(11, 16)}' : ''}';
    final inv = x.s('inv_no').isNotEmpty ? x.s('inv_no') : (x.b('tax_inv') ? '${x.s('inv_mode')} (no number)' : '');
    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: ExpansionTile(
        key: Key('ro-order-${x.s('ref')}'),
        tilePadding: const EdgeInsets.symmetric(horizontal: 12),
        title: Row(children: [
          Expanded(child: Text(x.s('ref'), style: const TextStyle(fontWeight: FontWeight.w700))),
          Text(s.$1, style: TextStyle(color: s.$2, fontWeight: FontWeight.w600, fontSize: 13)),
        ]),
        subtitle: Text('${x.s('type')} · ${dShort(x.s('date'))}\n${x.s('outlet')} · ${x.s('sap')} · ${x.s('sales_area').isNotEmpty ? x.s('sales_area') : x.s('district')}\n'
            '${fmtN(x.n('ea'))} EA · ${fmtN(x.n('litres'))} L · $amt', style: sub),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        children: [
          kv('Outlet', x.s('outlet'), x.s('address')),
          kv('SAP code', x.s('sap'), x.s('gstin').isNotEmpty ? 'GSTIN ${x.s('gstin')}' : null),
          kv('Region / District', '${roName(x.s('ro'))} / ${x.s('district')}', '${x.s('state')}${x.s('sales_area').isNotEmpty ? ' · ${x.s('sales_area')}' : ''}'),
          kv('Sales Order no.', x.s('so_no')),
          kv('Tax Invoice no.', inv, x.s('inv_date').isNotEmpty ? 'dated ${fmtDate(x.s('inv_date'))}' : null),
          kv('Placed by', x.s('placed_by'), dt(x.s('placed_at'))),
          kv('Submitted', dt(x.s('submitted_at'))),
          kv(x.s('status') == 'rejected' ? 'Rejected by' : 'Approved by', x.s('decided_by'), dt(x.s('decided_at'))),
          kv(x.s('status') == 'rejected' ? 'Reason for rejection' : 'Approval comment', x.s('comment')),
          kv('Payment receipt uploaded', dt(x.s('receipt_at'))),
          kv('Dispatched (in transit)', dt(x.s('dispatch_at'))),
          kv('Proof of Delivery uploaded', dt(x.s('pod_at'))),
          kv('Delivery confirmed', dt(x.s('delivered_at'))),
          kv('Remarks', x.s('remarks')),
          if (items.isEmpty) Text('No items', style: sub),
          for (final i in items)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(i.s('item'), style: const TextStyle(fontWeight: FontWeight.w600)),
                Text('${fmtN(i.n('ea'))} EA · ${fmtN(i.n('vol'))} L · rate ${i.has('rate') ? money2(i.n('rate')) : '—'}${i.b('est') ? '*' : ''} · amount ${i.has('amount') ? money2(i.n('amount')) : '—'} · '
                    'GST ${i.has('gst') ? '${fmtN(i.n('gst'))}%' : '—'} ${i.has('gst_amount') ? money2(i.n('gst_amount')) : '—'} · line total ${i.has('line_total') ? money2(i.n('line_total')) : '—'}', style: const TextStyle(fontSize: 12.5)),
              ]),
            ),
          if (items.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Total: ${fmtN(x.n('ea'))} EA · ${fmtN(x.n('litres'))} L · ${money2(x.n('taxable'))} + GST ${money2(x.n('gst_amount'))} = ${money2(x.n('total'))}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
            ),
          if (x.b('est')) Text('* Price not fixed on the order yet (it is pending): the current list price is shown.', style: sub),
          if (x.s('status') == 'approved' && x.s('so_no').isNotEmpty)
            Wrap(spacing: 8, children: [
              OutlinedButton(onPressed: () => context.push('/order/${x.i('id')}/doc/so'), child: const Text('Sales Order')),
              if (x.b('tax_inv') && x.s('inv_mode') != 'manual') OutlinedButton(onPressed: () => context.push('/order/${x.i('id')}/doc/invoice'), child: const Text('Tax Invoice')),
            ]),
        ],
      ),
    );
  }
}
