import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../shell/live_updates.dart';
import 'dash_data.dart';
import 'dash_exports.dart';
import 'dash_widgets.dart';

/// The filter names of the web's shared filter bar, in its order.
const _filterDefs = [('m', 'Month', 'months'), ('z', 'Zone', 'zones'), ('s', 'State', 'states'), ('r', 'Regional Office', 'ros'), ('i', 'Product', 'items'),
  ('os', 'Order Status', 'order_status'), ('ps', 'Payment Status', 'payment_status')];

/// Checks every 60 s (the web's startSalesPoll) whether the rows behind the Dashboard / Raw Data changed; if so both are read again.
mixin _SalesPoll<T extends ConsumerStatefulWidget> on ConsumerState<T> {
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    if (ref.read(pollIntervalProvider) != null) _poll = Timer.periodic(const Duration(seconds: 60), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    final cur = ref.read(dashViewProvider).value?.s('sig');
    if (!mounted || cur == null || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    try {
      final s = await ref.read(dashRepositoryProvider).sig(ref.read(dashFiltersProvider));
      if (mounted && s.isNotEmpty && s != cur) {
        ref.invalidate(dashViewProvider);
        ref.invalidate(rawViewProvider);
      }
    } catch (_) {}
  }
}

/// The shared filter bar: one chip per filter (a sheet with the options, several may be picked), the search and Reset.
class DashFilterBar extends ConsumerStatefulWidget {
  const DashFilterBar({super.key, required this.filters});

  /// dash_view `filters`: the options, and `selected` = the filters the server used
  final J filters;

  @override
  ConsumerState<DashFilterBar> createState() => _DashFilterBarState();
}

class _DashFilterBarState extends ConsumerState<DashFilterBar> {
  late final _q = TextEditingController(text: ref.read(dashFiltersProvider).q);
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    _q.dispose();
    super.dispose();
  }

  DashFilters get _cur {
    final sel = DashFilters.of(widget.filters.obj('selected'));
    return sel.withQ(ref.read(dashFiltersProvider).q);
  }

  Future<void> _pick(String k, String title, List<J> opts) async {
    final picked = await showModalBottomSheet<List<String>>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => _MultiPick(title: title, options: opts, selected: _cur[k]),
    );
    if (picked != null) ref.read(dashFiltersProvider.notifier).set(_cur.withList(k, picked));
  }

  @override
  Widget build(BuildContext context) {
    final f = widget.filters;
    final sel = DashFilters.of(f.obj('selected'));
    String label(String k, String name, List<J> opts) {
      final s = sel[k];
      if (s.isEmpty) return '$name: All';
      if (s.length == 1) return '$name: ${opts.where((o) => o.s('value') == s[0]).firstOrNull?.s('label') ?? s[0]}';
      return '$name: ${s.length} selected';
    }

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SizedBox(
        height: 44,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final (k, name, opt) in _filterDefs)
            if (f.list(opt).isNotEmpty || sel[k].isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: FilterChip(
                  key: Key('dash-f-$k'),
                  label: Text(label(k, name, f.list(opt))),
                  selected: sel[k].isNotEmpty,
                  onSelected: (_) => _pick(k, name, f.list(opt)),
                ),
              ),
        ]),
      ),
      const SizedBox(height: 4),
      Row(children: [
        Expanded(
          child: TextField(
            key: const Key('dash-search'),
            controller: _q,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search outlet, district...', border: OutlineInputBorder(), isDense: true),
            onChanged: (x) {
              _t?.cancel();
              _t = Timer(const Duration(milliseconds: 350), () => ref.read(dashFiltersProvider.notifier).set(_cur.withQ(x)));
            },
          ),
        ),
        const SizedBox(width: 6),
        TextButton(
          key: const Key('dash-f-reset'),
          onPressed: () {
            _q.clear();
            ref.read(dashFiltersProvider.notifier).set(const DashFilters());
          },
          child: const Text('Reset'),
        ),
      ]),
    ]);
  }
}

class _MultiPick extends StatefulWidget {
  const _MultiPick({required this.title, required this.options, required this.selected});
  final String title;
  final List<J> options;
  final List<String> selected;
  @override
  State<_MultiPick> createState() => _MultiPickState();
}

class _MultiPickState extends State<_MultiPick> {
  late final _sel = {...widget.selected};
  String _find = '';

  @override
  Widget build(BuildContext context) {
    final opts = widget.options.where((o) => _find.isEmpty || o.s('label').toLowerCase().contains(_find.toLowerCase())).toList();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .7,
      maxChildSize: .95,
      builder: (ctx, sc) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 8, 4),
          child: Row(children: [
            Expanded(child: Text(widget.title, style: Theme.of(context).textTheme.titleMedium)),
            FilledButton(key: const Key('pick-done'), onPressed: () => Navigator.pop(context, widget.options.map((o) => o.s('value')).where(_sel.contains).toList()), child: const Text('Done')),
          ]),
        ),
        if (widget.options.length > 8)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(decoration: const InputDecoration(prefixIcon: Icon(Icons.search), isDense: true, border: OutlineInputBorder(), hintText: 'Find'), onChanged: (x) => setState(() => _find = x)),
          ),
        Expanded(
          child: ListView(controller: sc, children: [
            CheckboxListTile(
              key: const Key('pick-all'),
              title: const Text('All'),
              value: _sel.isEmpty,
              onChanged: (_) => setState(_sel.clear),
            ),
            for (final o in opts)
              CheckboxListTile(
                key: Key('pick-${o.s('value')}'),
                title: Text(o.s('label')),
                value: _sel.contains(o.s('value')),
                onChanged: (v) => setState(() => v == true ? _sel.add(o.s('value')) : _sel.remove(o.s('value'))),
              ),
          ]),
        ),
      ]),
    );
  }
}

/// The page title bar's Export menu (Dashboard / Raw Data, as on the web).
class DashExportButton extends ConsumerWidget {
  const DashExportButton({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) => PopupMenuButton<String>(
        key: const Key('dash-export'),
        tooltip: 'Export',
        icon: const Icon(Icons.ios_share),
        onSelected: (k) => switch (k) {
          'dpdf' => exportDashboardPdf(context, ref),
          'exec' => exportExecutive(context, ref),
          'full' => downloadReport(context, ref, 'full'),
          'dcsv' => runDownload(context, ref, () => ref.read(dashRepositoryProvider).csv(ref.read(dashFiltersProvider))),
          'rpdf' => exportRawPdf(context, ref),
          'rxlsx' => downloadReport(context, ref, 'data'),
          _ => runDownload(context, ref, () => ref.read(dashRepositoryProvider).csv(ref.read(dashFiltersProvider), raw: true)),
        },
        itemBuilder: (_) => const [
          PopupMenuItem(enabled: false, height: 28, child: Text('DASHBOARD', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: muted))),
          PopupMenuItem(key: Key('exp-dpdf'), value: 'dpdf', child: Text('Export as PDF')),
          PopupMenuItem(key: Key('exp-exec'), value: 'exec', child: Text('Executive Summary', style: TextStyle(color: Color(0xFF1A56DB), fontWeight: FontWeight.w500))),
          PopupMenuItem(key: Key('exp-full'), value: 'full', child: Text('Full report (Excel)', style: TextStyle(color: Color(0xFF0E7A4F), fontWeight: FontWeight.w500))),
          PopupMenuItem(key: Key('exp-dcsv'), value: 'dcsv', child: Text('Export as CSV')),
          PopupMenuDivider(),
          PopupMenuItem(enabled: false, height: 28, child: Text('RAW DATA', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: muted))),
          PopupMenuItem(key: Key('exp-rpdf'), value: 'rpdf', child: Text('Export as PDF')),
          PopupMenuItem(key: Key('exp-rxlsx'), value: 'rxlsx', child: Text('Export as Excel', style: TextStyle(color: Color(0xFF0E7A4F), fontWeight: FontWeight.w500))),
          PopupMenuItem(key: Key('exp-rcsv'), value: 'rcsv', child: Text('Export as CSV')),
        ],
      );
}

/// The web's bell: the last 20 actions (super admins of Rohan Energy; anybody else sees "No recent activity").
class DashActivityButton extends ConsumerWidget {
  const DashActivityButton({super.key});

  static String ago(String dt) {
    final d = DateTime.tryParse(dt.replaceFirst(' ', 'T'));
    if (d == null) return '';
    final s = DateTime.now().difference(d).inSeconds;
    if (s < 60) return 'just now';
    if (s < 3600) return '${s ~/ 60}m ago';
    if (s < 86400) return '${s ~/ 3600}h ago';
    return '${s ~/ 86400}d ago';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButton(
        key: const Key('dash-activity'),
        tooltip: 'Activity',
        icon: const Icon(Icons.notifications_none),
        onPressed: () => showModalBottomSheet<void>(
          context: context,
          useSafeArea: true,
          isScrollControlled: true,
          builder: (_) => DraggableScrollableSheet(
            expand: false,
            initialChildSize: .6,
            builder: (ctx, sc) => FutureBuilder<List<J>>(
              future: ref.read(dashRepositoryProvider).activity(),
              builder: (ctx, s) => ListView(controller: sc, key: const Key('activity-list'), children: [
                const Padding(padding: EdgeInsets.fromLTRB(16, 16, 16, 8), child: Text('Activity', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
                if (!s.hasData) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('Loading...', style: TextStyle(color: faint))))
                else if (s.data!.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Center(child: Text('No recent activity', style: TextStyle(color: faint))))
                else
                  for (final e in s.data!)
                    ListTile(
                      dense: true,
                      leading: const Icon(Icons.history, size: 20),
                      title: Text.rich(TextSpan(children: [TextSpan(text: e.s('username'), style: const TextStyle(fontWeight: FontWeight.w600)), TextSpan(text: ' ${e.s('action')}', style: const TextStyle(color: muted))])),
                      subtitle: Text('${e.s('details')}\n${ago(e.s('created_at'))}', maxLines: 3, overflow: TextOverflow.ellipsis),
                    ),
              ]),
            ),
          ),
        ),
      );
}

/// One outlet (tap an outlet in the table): its totals, by month, and every row (the web's showOutletDive).
Future<void> showOutletDive(BuildContext context, WidgetRef ref, String name) => showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .85,
        maxChildSize: .95,
        builder: (ctx, sc) => FutureBuilder<J>(
          future: ref.read(dashRepositoryProvider).outlet(ref.read(dashFiltersProvider), name),
          builder: (ctx, s) {
            if (s.hasError) return ErrorView(message: ErrorView.messageOf(s.error!));
            if (!s.hasData) return const LoadingView();
            final d = s.data!;
            if (!d.b('found')) return const EmptyView(message: 'No rows for this outlet.');
            final cols = d.strings('cols');
            return ListView(controller: sc, key: const Key('outlet-dive'), padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: [
              Text(d.s('title'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              Text(d.s('meta'), style: const TextStyle(fontSize: 12, color: muted)),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final c in d.list('cards'))
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                    decoration: BoxDecoration(color: hexColor(c.s('color')).withAlpha(0x10), border: Border.all(color: hexColor(c.s('color')).withAlpha(0x30)), borderRadius: BorderRadius.circular(8)),
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text(c.s('label').toUpperCase(), style: const TextStyle(fontSize: 10, color: muted, letterSpacing: .3)),
                      Text(c.s('value'), style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: hexColor(c.s('color')))),
                    ]),
                  ),
              ]),
              const SizedBox(height: 12),
              Wrap(spacing: 6, runSpacing: 6, children: [
                for (final m in d.list('months'))
                  Container(
                    width: 104,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(color: const Color(0xFFF9FAFB), border: Border.all(color: const Color(0xFFE5E7EB)), borderRadius: BorderRadius.circular(6)),
                    child: Column(children: [
                      Text(m.s('label'), style: const TextStyle(fontSize: 10, color: faint)),
                      Text(m.s('value'), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700)),
                      const SizedBox(height: 3),
                      ClipRRect(borderRadius: BorderRadius.circular(2), child: LinearProgressIndicator(value: m.n('pct') / 100, minHeight: 3, backgroundColor: const Color(0xFFE5E7EB), color: const Color(0xFF1A56DB))),
                    ]),
                  ),
              ]),
              const SizedBox(height: 12),
              for (final r in d.list('rows').isEmpty ? const <List<String>>[] : [for (final x in (d['rows'] as List)) [for (final c in x as List) '${c ?? ''}']])
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text('${r[0]} · ${r.elementAtOrNull(1) ?? ''}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13))),
                      Text('${r.elementAtOrNull(3) ?? ''} L', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                    ]),
                    Text([for (final (i, c) in cols.indexed) if (i == 2 || i > 3) '${c == 'EA' ? 'EA' : c}: ${r.elementAtOrNull(i) ?? ''}'].join(' · '), style: const TextStyle(fontSize: 12, color: muted)),
                  ]),
                ),
            ]);
          },
        ),
      ),
    );

/// The Dashboard: the figures, the charts, the heatmap, the top outlets and the filtered rows, for the filters picked.
class DashboardPage extends ConsumerStatefulWidget {
  const DashboardPage({super.key});
  @override
  ConsumerState<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends ConsumerState<DashboardPage> with _SalesPoll {
  bool _momOpen = true;

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(dashViewProvider);
    final v = a.value;
    if (v == null) return a.hasError ? ErrorView(message: 'Could not load the dashboard: ${ErrorView.messageOf(a.error!)}', onRetry: () => ref.invalidate(dashViewProvider)) : const LoadingView();
    final raw = ref.watch(rawViewProvider);
    final ch = v.obj('charts');
    final mom = v.obj('mom');
    final pd = ch.obj('product_daily');
    final w = MediaQuery.sizeOf(context).width;
    final tileW = w >= 700 ? (w - 24 - 24) / 3 : (w - 24 - 8) / 2;
    void dl(String key, [String? arg]) => downloadReport(context, ref, key, arg);
    return RefreshIndicator(
      onRefresh: () async {
        ref.invalidate(dashViewProvider);
        ref.invalidate(rawViewProvider);
      },
      child: ListView(key: const Key('dashboard'), padding: const EdgeInsets.fromLTRB(12, 8, 12, 32), children: [
        DashFilterBar(filters: v.obj('filters')),
        if (a.isLoading) const Padding(padding: EdgeInsets.only(top: 6), child: LinearProgressIndicator()),
        if (v.has('mom'))
          Container(
            key: const Key('dash-mom'),
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.fromLTRB(12, 4, 4, 10),
            decoration: BoxDecoration(color: const Color(0xFFF9FAFB), border: Border.all(color: const Color(0xFFE5E7EB)), borderRadius: BorderRadius.circular(10)),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              InkWell(
                onTap: () => setState(() => _momOpen = !_momOpen),
                child: Row(children: [
                  Expanded(child: Text.rich(TextSpan(children: [const TextSpan(text: 'MONTH-OVER-MONTH CHANGES '), TextSpan(text: '(${mom.i('count')})', style: const TextStyle(fontWeight: FontWeight.w400, color: faint))]), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: muted, letterSpacing: .3))),
                  DlButton(onPressed: () => dl('mom'), tooltip: 'Download month-over-month changes (Excel)'),
                  Icon(_momOpen ? Icons.remove : Icons.add, size: 18, color: faint),
                  const SizedBox(width: 6),
                ]),
              ),
              if (_momOpen)
                Wrap(spacing: 8, runSpacing: 8, children: [
                  for (final x in mom.list('alerts'))
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE5E7EB)), borderRadius: BorderRadius.circular(8)),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Text(x.i('dir') > 0 ? '▲' : (x.i('dir') < 0 ? '▼' : '—'), style: TextStyle(fontSize: 13, color: _dirColor(x.i('dir')))),
                        const SizedBox(width: 8),
                        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                          Text(x.s('state'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF374151))),
                          Text.rich(TextSpan(children: [TextSpan(text: '${x.s('prev')} → ${x.s('cur')} '), TextSpan(text: x.s('change'), style: TextStyle(color: _dirColor(x.i('dir')), fontWeight: FontWeight.w500))]),
                              style: const TextStyle(fontSize: 11, color: faint)),
                        ]),
                      ]),
                    ),
                ]),
            ]),
          ),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final m in v.list('metrics')) MetricTile(m, width: tileW, onDownload: () => dl(m.s('report'), m.sn('arg'))),
        ]),
        if (v.list('targets').isNotEmpty)
          Container(
            key: const Key('dash-targets'),
            margin: const EdgeInsets.only(top: 12),
            padding: const EdgeInsets.fromLTRB(14, 6, 4, 10),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE5E7EB))),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [const Expanded(child: Text('Target Progress', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF374151)))), DlButton(onPressed: () => dl('targets'))]),
              for (final t in v.list('targets'))
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, right: 10),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Expanded(child: Text(t.s('scope'), style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600))),
                      Text(t.s('text'), style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: hexColor(t.s('color')))),
                    ]),
                    const SizedBox(height: 3),
                    ClipRRect(borderRadius: BorderRadius.circular(4), child: LinearProgressIndicator(value: t.n('pct') / 100, minHeight: 8, backgroundColor: const Color(0xFFE5E7EB), color: hexColor(t.s('color')))),
                  ]),
                ),
            ]),
          ),
        ChartCard(key: const Key('chart-daily'), title: 'Cumulative daily sales', sub: 'Running total — by state', onDownload: () => dl('daily'), child: CumulativeChart(ch.obj('cumulative'))),
        ChartCard(
          key: const Key('chart-state'),
          title: 'Volume by state',
          sub: 'MTD total (litres)',
          onDownload: () => dl('state'),
          child: BarsChart(
            labels: ch.obj('state').strings('labels'),
            wrapLabels: true,
            radius: 4,
            series: [('Volume', const Color(0xFF888888), nums(ch.obj('state')['data']))],
            barColors: [for (final c in ch.obj('state').strings('colors')) hexColor(c)],
          ),
        ),
        ChartCard(key: const Key('chart-product'), title: 'Volume by product', sub: 'MTD split (litres)', onDownload: () => dl('product'), child: ProductDonut(ch.obj('product'))),
        ChartCard(
          key: const Key('chart-product-daily'),
          title: 'Daily sales by product',
          sub: 'Litres per billing day — stacked by product',
          onDownload: () => dl('productDaily'),
          child: Column(children: [
            BarsChart(labels: pd.strings('labels'), radius: 2, series: [for (final s in pd.list('series')) (s.s('label'), hexColor(s.s('color')).withAlpha(0xCC), nums(s['data']))]),
            const SizedBox(height: 6),
            Legend([for (final s in pd.list('series')) (s.s('label'), hexColor(s.s('color')))]),
          ]),
        ),
        ChartCard(key: const Key('chart-ro'), title: 'Volume by Regional Office', sub: 'MTD total (litres)', onDownload: () => dl('ro'), child: RoBars(ch.obj('ro'))),
        ChartCard(
          key: const Key('chart-trend'),
          title: 'Daily sales per day',
          sub: 'Total litres billed each billing day',
          onDownload: () => dl('trend'),
          child: BarsChart(labels: ch.obj('trend').strings('labels'), series: [('Litres', const Color(0x660E9F6E), nums(ch.obj('trend')['data']))]),
        ),
        ChartCard(key: const Key('chart-heatmap'), title: 'State × Month heatmap', sub: 'Volume intensity by state and month', onDownload: () => dl('heatmap'), child: Heatmap(v.obj('heatmap'))),
        ChartCard(
          key: const Key('dash-top'),
          title: 'Top outlets by volume (MTD)',
          sub: v.obj('top').s('count_text'),
          onDownload: () => dl('top'),
          child: Column(children: [for (final r in v.obj('top').list('rows')) _TopRow(r, onTap: () => showOutletDive(context, ref, r.s('outlet')))]),
        ),
        ChartCard(
          key: const Key('dash-data'),
          title: 'Filtered data',
          sub: v.s('raw_count_text'),
          onDownload: () => dl('data'),
          child: switch (raw) {
            AsyncValue(value: final r?) => RawTable(
                raw: r,
                shrink: true,
                sortable: false,
                onSort: null,
                onOutlet: (o) => showOutletDive(context, ref, o),
                onMore: (n) => ref.read(rawStateProvider.notifier).more(n),
              ),
            AsyncValue(error: final e?) => Text(ErrorView.messageOf(e)),
            _ => const SizedBox(height: 80, child: Center(child: CircularProgressIndicator())),
          },
        ),
      ]),
    );
  }
}

Color _dirColor(int d) => d > 0 ? const Color(0xFF059669) : (d < 0 ? const Color(0xFFDC2626) : muted);

class _TopRow extends StatelessWidget {
  const _TopRow(this.r, {required this.onTap});
  final J r;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => InkWell(
        key: Key('top-${r.s('rank')}'),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 8),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 26, child: Text(r.s('rank'), style: const TextStyle(color: faint, fontSize: 12))),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(r.s('outlet'), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13)),
                const SizedBox(height: 3),
                Wrap(spacing: 6, runSpacing: 3, crossAxisAlignment: WrapCrossAlignment.center, children: [
                  StateBadge(r.s('state'), r.s('state_class')),
                  Text('${r.s('district')} · ${r.s('ro')}', style: const TextStyle(fontSize: 11.5, color: muted)),
                  Text(r.s('sales_area'), style: const TextStyle(fontSize: 11, color: faint)),
                ]),
              ]),
            ),
            const SizedBox(width: 8),
            Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              Text('${r.s('vol')} L', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
              Text('${r.s('ea')} EA', style: const TextStyle(fontSize: 11.5, color: muted)),
            ]),
          ]),
        ),
      );
}

/// Raw Data: every filtered row, the columns this user may see, sorted by a tap on a column heading.
class RawDataPage extends ConsumerStatefulWidget {
  const RawDataPage({super.key});
  @override
  ConsumerState<RawDataPage> createState() => _RawDataPageState();
}

class _RawDataPageState extends ConsumerState<RawDataPage> with _SalesPoll {
  @override
  Widget build(BuildContext context) {
    final v = ref.watch(dashViewProvider);
    final a = ref.watch(rawViewProvider);
    final r = a.value;
    if (v.value == null || r == null) {
      final e = v.error ?? a.error;
      return e != null ? ErrorView(message: 'Could not load the data: ${ErrorView.messageOf(e)}', onRetry: () => ref.invalidate(rawViewProvider)) : const LoadingView();
    }
    return Column(key: const Key('rawdata'), crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.fromLTRB(12, 8, 12, 0), child: DashFilterBar(filters: v.value!.obj('filters'))),
      Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 4),
        child: Row(children: [
          Expanded(
            child: Text.rich(TextSpan(children: [
              const TextSpan(text: 'Full transaction data ', style: TextStyle(fontWeight: FontWeight.w600)),
              TextSpan(text: r.s('month_label'), style: const TextStyle(color: faint)),
            ])),
          ),
          Text(r.s('count_text'), key: const Key('raw-count'), style: const TextStyle(fontSize: 12, color: faint)),
          DlButton(onPressed: () => downloadReport(context, ref, 'data'), tooltip: 'Download the filtered data (Excel)'),
        ]),
      ),
      if (a.isLoading || v.isLoading) const LinearProgressIndicator(minHeight: 2),
      Expanded(
        child: RawTable(
          raw: r,
          onSort: (k) => ref.read(rawStateProvider.notifier).sortBy(k),
          onOutlet: (o) => showOutletDive(context, ref, o),
          onMore: (n) => ref.read(rawStateProvider.notifier).more(n),
        ),
      ),
    ]);
  }
}
