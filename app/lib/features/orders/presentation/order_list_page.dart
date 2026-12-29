import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/ui.dart';

import '../../../core/util/format.dart';
import '../../../core/widgets/common.dart';
import '../application/order_list_controller.dart';
import '../data/order_models.dart';
import '../../shell/live_updates.dart';
import 'order_labels.dart';

/// My Orders / Pending Approvals / All Orders: the server's list for this user, newest first, 30 at a time.
class OrderListPage extends ConsumerStatefulWidget {
  const OrderListPage({super.key, required this.page});
  final String page; // myorders | approvals | allorders

  @override
  ConsumerState<OrderListPage> createState() => _OrderListPageState();
}

class _OrderListPageState extends ConsumerState<OrderListPage> {
  final _q = TextEditingController();
  Timer? _t;

  @override
  void dispose() {
    _t?.cancel();
    _q.dispose();
    super.dispose();
  }

  OrderListController get _c => ref.read(orderListProvider(widget.page).notifier);

  Future<void> _pickMonth(ListFilters f) async {
    final now = DateTime.now();
    final months = [for (var i = 0; i < 24; i++) DateTime(now.year, now.month - i)];
    final picked = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      builder: (ctx) => ListView(children: [
        ListTile(title: const Text('Any month'), onTap: () => Navigator.pop(ctx, '')),
        for (final m in months)
          ListTile(
            title: Text(fmtDate('${m.year}-${m.month.toString().padLeft(2, '0')}-01').substring(2)),
            onTap: () => Navigator.pop(ctx, '${m.year}-${m.month.toString().padLeft(2, '0')}'),
          ),
      ]),
    );
    if (picked != null) _c.setFilters(f.copyWith(month: picked, from: '', to: ''));
  }

  Future<void> _pickDates(ListFilters f) async {
    final now = DateTime.now();
    final r = await showDateRangePicker(context: context, firstDate: DateTime(2020), lastDate: now);
    String d(DateTime x) => '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
    if (r != null) _c.setFilters(f.copyWith(from: d(r.start), to: d(r.end), month: ''));
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(orderListProvider(widget.page));
    ref.listen(pollTickProvider, (_, _) {
      if (ModalRoute.of(context)?.isCurrent ?? true) _c.poll();   // not while a sheet or dialog is open, like the web
    });
    final meta = ref.watch(ordersMetaProvider).value;
    final f = s.filters;
    final approvals = widget.page == 'approvals';
    final zones = meta?.me.kind == 'admin' ? meta!.zones.keys.toList() : const <String>[];

    Widget chip(String label, bool on, VoidCallback tap, {Key? key}) => FilterChip(
        key: key, visualDensity: VisualDensity.compact, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, showCheckmark: false, label: Text(label), selected: on, onSelected: (_) => tap());

    return Column(children: [
      if (!approvals)
        FilterPanel(margin: const EdgeInsets.fromLTRB(12, 10, 12, 2), active: [f.status, f.month, f.from, f.zone].where((x) => x.isNotEmpty).length, children: [
          TextField(
            key: Key('list-search-${widget.page}'),
            controller: _q,
            decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Order no., outlet or SAP code', contentPadding: EdgeInsets.symmetric(vertical: 10)),
            onChanged: (v) {
              _t?.cancel();
              _t = Timer(const Duration(milliseconds: 400), () => _c.setFilters(f.copyWith(q: v.trim())));
            },
          ),
          const SizedBox(height: 8),
          ChipWrap(children: [
            for (final st in ['', 'draft', 'pending', 'approved', 'rejected'])
              chip(st.isEmpty ? 'All' : statusLabel[st]!, f.status == st, () => _c.setFilters(f.copyWith(status: st)), key: Key('status-${st.isEmpty ? 'all' : st}')),
            chip(f.month.isEmpty ? 'Month' : fmtDate('${f.month}-01').substring(2), f.month.isNotEmpty, () => _pickMonth(f)),
            chip(f.from.isEmpty ? 'Dates' : '${fmtDate(f.from)} – ${fmtDate(f.to)}', f.from.isNotEmpty, () => _pickDates(f)),
            if (zones.isNotEmpty)
              PopupMenuButton<String>(
                onSelected: (z) => _c.setFilters(f.copyWith(zone: z)),
                itemBuilder: (_) => [const PopupMenuItem(value: '', child: Text('All zones')), for (final z in zones) PopupMenuItem(value: z, child: Text(z))],
                child: Chip(visualDensity: VisualDensity.compact, materialTapTargetSize: MaterialTapTargetSize.shrinkWrap, label: Text(f.zone.isEmpty ? 'Zone' : f.zone)),
              ),
            if (f.any)
              TextButton(
                onPressed: () {
                  _q.clear();
                  _c.setFilters(const ListFilters());
                },
                child: const Text('Clear'),
              ),
          ]),
        ]),
      Expanded(child: _body(s)),
    ]);
  }

  Widget _body(OrderListState s) {
    if (s.loading && s.orders.isEmpty) return const LoadingView();
    if (s.error != null && s.orders.isEmpty) return ErrorView(message: ErrorView.messageOf(s.error!), onRetry: _c.refresh);
    return RefreshIndicator(
      onRefresh: _c.refresh,
      child: s.orders.isEmpty
          ? ListView(children: [
              SizedBox(
                height: 300,
                child: EmptyView(message: widget.page == 'approvals' ? 'No orders are waiting for your approval.' : 'No orders found.'),
              ),
            ])
          : NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.pixels > n.metrics.maxScrollExtent - 400) _c.loadMore();
                return false;
              },
              child: ListView.builder(
                key: Key('order-list-${widget.page}'),
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 24),
                itemCount: s.orders.length + 1,
                itemBuilder: (_, i) {
                  if (i == s.orders.length) {
                    return Padding(
                      padding: const EdgeInsets.all(16),
                      child: s.loadingMore
                          ? const Center(child: CircularProgressIndicator())
                          : s.hasMore
                              ? TextButton(onPressed: _c.loadMore, child: const Text('Load more'))
                              : Center(child: Text('${s.orders.length} order${s.orders.length == 1 ? '' : 's'}', style: const TextStyle(color: Color(0xFF6B7280)))),
                    );
                  }
                  return OrderCard(s.orders[i]);
                },
              ),
            ),
    );
  }
}

class OrderCard extends StatelessWidget {
  const OrderCard(this.o, {super.key});
  final Order o;

  @override
  Widget build(BuildContext context) {
    const sub = TextStyle(color: AppColors.muted, fontSize: 12);
    final stripe = switch (o.status) { 'approved' => AppColors.green, 'pending' => AppColors.amber, 'rejected' => AppColors.red, _ => AppColors.borderStrong };
    return Card(
      key: Key('order-${o.ref}'),
      margin: const EdgeInsets.only(bottom: 8),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => context.push('/order/${o.id}'),
        child: Container(
          decoration: BoxDecoration(border: Border(left: BorderSide(color: stripe, width: 3))),
          padding: const EdgeInsets.fromLTRB(11, 11, 12, 11),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(o.ref, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary)),
              const SizedBox(width: 8),
              Expanded(child: Text(fmtDate(o.orderDate), style: sub, textAlign: TextAlign.right)),
            ]),
            const SizedBox(height: 6),
            Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(o.outlet ?? '', maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 14, height: 1.25, fontWeight: FontWeight.w600)),
                  const SizedBox(height: 2),
                  Text('SAP ${o.sapCode ?? ''}', style: sub),
                ]),
              ),
              const SizedBox(width: 10),
              Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text('${fmtN(o.totalVol)} L', style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                Text('${fmtN(o.totalEa)} EA', style: sub),
              ]),
            ]),
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 4, children: [
              ...orderPills(o),
              if (o.can.decide) const Pill('Waiting for you', color: Color(0xFF5521B5), bg: Color(0xFFEDEBFE)),
            ]),
          ]),
        ),
      ),
    );
  }
}
