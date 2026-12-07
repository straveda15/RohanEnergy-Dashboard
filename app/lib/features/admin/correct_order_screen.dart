import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../orders/application/order_list_controller.dart';
import '../orders/presentation/order_detail_page.dart';
import 'admin_widgets.dart';
import 'correct_order.dart';

/// The Rohan Energy Super Admin's "Edit order & rates" (orders.js renderForm with focMode / rateMode): quantity and FOC of every line; for an order HPCL
/// placed also the rate, final rate and GST %. The order stays pending; the change is recorded in its history.
class CorrectOrderScreen extends ConsumerWidget {
  const CorrectOrderScreen({super.key, required this.id});
  final int id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(correctOrderProvider(id));
    final c = ref.read(correctOrderProvider(id).notifier);
    final q = s.q;
    final o = q?.obj('order');
    return Scaffold(
      appBar: AppBar(title: Text(o == null ? 'Edit order' : 'Edit order ${o.s('ref')}')),
      body: q == null
          ? (s.loadError != null ? ErrorView(message: ErrorView.messageOf(s.loadError!), onRetry: c.load) : const LoadingView())
          : ListView(
              key: const Key('correct-list'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                Note(q.s('banner'), key: const Key('correct-banner')),
                const SizedBox(height: 12),
                KV('Order date', fmtDate(o!.s('order_date'))),
                const Hint('The order date cannot be changed.'),
                const SizedBox(height: 12),
                SyncField(key: const Key('correct-sap'), label: 'SAP code *', value: s.sap, digits: true, dense: false, onChanged: c.setSap, error: s.errors['sap_code'] ?? (q.sn('sap_error'))),
                if (q.has('outlet')) _Outlet(q.obj('outlet')),
                const SizedBox(height: 14),
                Text('Order items', style: Theme.of(context).textTheme.titleSmall),
                Hint(
                  'Boxes with a ✎ can be changed — ${q.b('rates') ? 'quantity, FOC, rate, final rate and GST %' : 'quantity and FOC'}. Grey fields are filled in automatically and cannot be edited.',
                ),
                const SizedBox(height: 8),
                for (var k = 0; k < s.lines.length; k++) _LineCard(key: ValueKey(s.lines[k].key), id: id, k: k, s: s),
                if (q.strings('free_items').isNotEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: OutlinedButton.icon(
                      key: const Key('correct-add'),
                      onPressed: () async {
                        final it = await showModalBottomSheet<String>(
                          context: context,
                          useSafeArea: true,
                          builder: (ctx) => ListView(
                            shrinkWrap: true,
                            children: [
                              const ListTile(
                                title: Text('Add item', style: TextStyle(fontWeight: FontWeight.w600)),
                              ),
                              for (final n in q.strings('free_items')) ListTile(key: Key('correct-pick-$n'), title: Text(n), onTap: () => Navigator.pop(ctx, n)),
                            ],
                          ),
                        );
                        if (it != null) c.add(it);
                      },
                      icon: const Icon(Icons.add),
                      label: const Text('Add item'),
                    ),
                  ),
                ErrText(s.errors['items'] ?? ''),
                _Totals(q.obj('totals'), rates: q.b('rates')),
                const SizedBox(height: 12),
                SyncField(key: const Key('correct-remarks'), label: 'Remarks (optional)', value: s.remarks, onChanged: c.setRemarks, maxLines: 3, dense: false),
                if (s.message != null) Note(s.message!, color: kErr, key: const Key('correct-message')),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        key: const Key('correct-save'),
                        onPressed: s.saving
                            ? null
                            : () async {
                                final m = ScaffoldMessenger.of(context);
                                final router = GoRouter.of(context);
                                final ref0 = await c.save();
                                if (ref0 == null) return;
                                ref.invalidate(orderDetailProvider(id));
                                ref.invalidate(orderListProvider);
                                ref.invalidate(ordersMetaProvider);
                                m.showSnackBar(SnackBar(content: Text('Order $ref0 updated')));
                                if (router.canPop()) router.pop();
                              },
                        child: Text(s.saving ? 'Saving…' : 'Save changes'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    OutlinedButton(onPressed: () => context.pop(), child: const Text('Cancel')),
                  ],
                ),
              ],
            ),
    );
  }
}

class _Outlet extends StatelessWidget {
  const _Outlet(this.o);
  final J o;
  @override
  Widget build(BuildContext context) => Card(
    key: const Key('correct-outlet'),
    margin: const EdgeInsets.only(top: 8),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(o.s('outlet'), style: const TextStyle(fontWeight: FontWeight.w600)),
          for (final (k, v) in [
            ('Zone', 'zone'),
            ('Regional office', 'ro'),
            ('State', 'state'),
            ('District', 'district'),
            ('Sales area', 'sales_area'),
            ('Address', 'address'),
            ('Phone', 'phone'),
            ('GSTIN', 'gstin'),
          ])
            if (o.s(v).isNotEmpty) KV(k, o.s(v), width: 110),
        ],
      ),
    ),
  );
}

class _LineCard extends ConsumerWidget {
  const _LineCard({super.key, required this.id, required this.k, required this.s});
  final int id, k;
  final CorrectState s;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final c = ref.read(correctOrderProvider(id).notifier);
    final l = s.lines[k];
    final r = s.line(k);
    final e = s.errors;
    final rates = s.rates;
    final unit = r?.s('unit') ?? 'EA';
    final item = l.item;
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 6, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(item, style: const TextStyle(fontWeight: FontWeight.w600)),
                ),
                IconButton(key: Key('correct-remove-$item'), tooltip: 'Remove', icon: const Icon(Icons.close), onPressed: () => c.remove(l.key)),
              ],
            ),
            if ((r?.s('available') ?? '').isNotEmpty) Hint(r!.s('available')),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: SyncField(
                    key: Key('correct-qty-$item'),
                    label: '✎ Quantity ($unit)',
                    value: l.qty,
                    digits: true,
                    onChanged: (v) => c.setQty(l.key, v),
                    error: [e['item_$k'], r?.s('over_error'), r?.s('min_error')].firstWhere((x) => (x ?? '').isNotEmpty, orElse: () => null),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SyncField(
                    key: Key('correct-foc-$item'),
                    label: '✎ FOC (EA)',
                    value: l.manual ? (l.foc ?? '') : (r?.s('foc') ?? ''),
                    digits: true,
                    enabled: r?.b('foc_editable') ?? true,
                    helper: (r?.b('foc_editable') ?? true) ? null : 'The 1X5L has no FOC',
                    onChanged: (v) => c.setFoc(l.key, v),
                    error: e['foc_$k'],
                  ),
                ),
              ],
            ),
            if ((r?.s('ctn_note') ?? '').isNotEmpty) Hint('cartons (1 carton = ${r!.i('per_carton')} cans) ${r.s('ctn_note')}'),
            if ((r?.s('foc_note') ?? '').isNotEmpty) Hint(r!.s('foc_note'), key: Key('correct-focnote-$item'), color: kGreen),
            if ((r?.s('calc_note') ?? '').isNotEmpty) Hint(r!.s('calc_note'), color: kGreen),
            if (rates) ...[
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SyncField(
                      key: Key('correct-rate-$item'),
                      label: '✎ Rate (₹/EA, before GST)',
                      value: l.rate ?? '',
                      decimal: true,
                      onChanged: (v) => c.setRate(l.key, v),
                      error: e['rate_$k'],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: SyncField(
                      key: Key('correct-final-$item'),
                      label: '✎ Final rate (incl. GST)',
                      value: l.fin ?? '',
                      decimal: true,
                      onChanged: (v) => c.setFinal(l.key, v),
                      onDone: () => c.finalDone(l.key),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 110,
                    child: SyncField(key: Key('correct-gst-$item'), label: '✎ GST %', value: l.gst ?? '', decimal: true, onChanged: (v) => c.setGst(l.key, v), error: e['gst_$k']),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [KV('GST (₹)', r?.s('gst_amount') ?? '—', width: 90), KV('Total (₹, incl. GST)', r?.s('amount') ?? '—', width: 90, bold: true)],
                    ),
                  ),
                ],
              ),
            ] else ...[
              KV('Rate (₹ per EA, incl. GST)', r?.s('list_rate') ?? '—'),
              KV('Amount (₹, incl. GST)', r?.s('amount') ?? '—', bold: true),
            ],
            KV('Volume (litres)', r?.s('vol') ?? '—'),
          ],
        ),
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals(this.t, {required this.rates});
  final J t;
  final bool rates;
  @override
  Widget build(BuildContext context) => Card(
    key: const Key('correct-totals'),
    margin: const EdgeInsets.only(top: 10),
    color: kGrey,
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('Total', style: TextStyle(fontWeight: FontWeight.w700)),
          KV('Quantity', t.s('ea'), key: const Key('correct-total-ea')),
          KV('FOC (EA)', t.s('foc')),
          KV('Volume', t.s('vol')),
          if (rates) KV('GST (₹)', t.s('gst')),
          KV(rates ? 'Total (₹, incl. GST)' : 'Amount (₹, incl. GST)', t.s('amount'), bold: true, key: const Key('correct-total-amount')),
        ],
      ),
    ),
  );
}

/// The order page's button for the correction (the server's can.correct): the web's words.
String correctLabel(bool byHpcl) => byHpcl ? 'Edit order & rates' : 'Edit order';
