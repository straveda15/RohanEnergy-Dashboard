import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/util/format.dart';
import '../../../core/util/json.dart';
import '../../admin/correct_order_screen.dart';
import '../../../core/widgets/common.dart';
import '../application/new_order_controller.dart';
import '../application/order_list_controller.dart';
import '../data/order_models.dart';
import '../data/orders_repository.dart';
import '../../files/documents_section.dart';
import '../../files/files_section.dart';
import '../../shell/live_updates.dart';
import 'order_labels.dart';
import 'returns_page.dart';

final orderDetailProvider = FutureProvider.autoDispose.family<Order, int>((ref, id) => ref.watch(ordersRepositoryProvider).get(id, figures: true));

/// One order: details, lines, history and the actions this user may take (the server's "can" flags only).
class OrderDetailPage extends ConsumerStatefulWidget {
  const OrderDetailPage({super.key, required this.id});
  final int id;

  @override
  ConsumerState<OrderDetailPage> createState() => _OrderDetailPageState();
}

class _OrderDetailPageState extends ConsumerState<OrderDetailPage> {
  bool _busy = false;

  OrdersRepository get _repo => ref.read(ordersRepositoryProvider);

  /// Runs an action, then shows the server's new state everywhere (this page, the lists, the badge).
  Future<void> _run(Future<Object?> Function() f, String done, {bool leave = false}) async {
    setState(() => _busy = true);
    final m = ScaffoldMessenger.of(context);
    final router = GoRouter.maybeOf(context);
    try {
      await f();
      m.showSnackBar(SnackBar(content: Text(done)));
      if (leave && router != null && router.canPop()) router.pop();
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text(e.message), duration: const Duration(seconds: 6)));
    } finally {
      if (mounted) setState(() => _busy = false);
      ref.invalidate(orderDetailProvider(widget.id));
      ref.invalidate(orderListProvider);
      ref.invalidate(ordersMetaProvider);
      ref.invalidate(myDraftsProvider);
    }
  }

  /// A dialog with one text box: the comment / reason / UTR. Returns null when cancelled.
  Future<String?> _ask({required String title, required String label, required String button, String? hint, bool required = false, String? Function(String)? check, Key? key}) {
    final c = TextEditingController();
    String? err;
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text(title),
          content: TextField(
            key: const Key('ask-field'),
            controller: c,
            autofocus: true,
            maxLength: 500,
            maxLines: required ? 3 : 2,
            decoration: InputDecoration(labelText: label, hintText: hint, errorText: err, errorMaxLines: 3, border: const OutlineInputBorder()),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              key: key ?? const Key('ask-ok'),
              onPressed: () {
                final v = c.text.trim();
                final e = check?.call(v);
                if (e != null) {
                  set(() => err = e);
                  return;
                }
                Navigator.pop(ctx, v);
              },
              child: Text(button),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirm(String title, String body, String button) async =>
      await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(title: Text(title), content: Text(body), actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(key: const Key('confirm-ok'), onPressed: () => Navigator.pop(ctx, true), child: Text(button)),
        ]),
      ) ==
      true;

  List<Widget> _actions(Order o) {
    final c = o.can;
    final out = <Widget>[];
    if (c.decide) {
      out.add(Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('act-reject'),
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFC81E1E)),
            onPressed: _busy
                ? null
                : () async {
                    final why = await _ask(
                        title: 'Reject order ${o.ref}',
                        label: 'Reason (required)',
                        button: 'Reject',
                        required: true,
                        hint: 'A comment for the ${o.docType == 'invoice' ? 'HPCL' : 'Rohan'} officer…',
                        check: (v) => v.isEmpty ? 'Please enter a reason for rejecting this order.' : null);
                    if (why != null) await _run(() => _repo.decide(o.id, approve: false, seenUpdatedAt: o.updatedAt, comment: why), 'Order ${o.ref} rejected');
                  },
            icon: const Icon(Icons.close),
            label: const Text('Reject'),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: FilledButton.icon(
            key: const Key('act-approve'),
            style: FilledButton.styleFrom(backgroundColor: const Color(0xFF057A55)),
            onPressed: _busy
                ? null
                : () async {
                    final note = await _ask(title: 'Approve order ${o.ref}', label: 'Comment (optional)', button: 'Approve', key: const Key('approve-ok'));
                    if (note != null) await _run(() => _repo.decide(o.id, approve: true, seenUpdatedAt: o.updatedAt, comment: note), 'Order ${o.ref} approved');
                  },
            icon: const Icon(Icons.check),
            label: const Text('Approve'),
          ),
        ),
      ]));
    }
    if (c.payConfirm || c.payReject) {
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(o.pay?.status == 'rejected'
            ? 'The payment was rejected — confirm it once it has been made.'
            : 'Confirm that the payment has been received with the UTR id or transaction id. If it was not received, reject it with the reason.'),
      ));
      out.add(Row(children: [
        if (c.payReject)
          Expanded(
            child: OutlinedButton(
              key: const Key('act-pay-reject'),
              onPressed: _busy
                  ? null
                  : () async {
                      final why = await _ask(
                          title: 'Reject payment',
                          label: 'Reason (required)',
                          button: 'Reject payment',
                          required: true,
                          check: (v) => v.isEmpty ? 'Enter the reason for rejecting the payment.' : v.length < 3 ? 'The reason is too short.' : null);
                      if (why != null) await _run(() => _repo.rejectPayment(o.id, why), 'Payment rejected');
                    },
              child: const Text('Reject payment'),
            ),
          ),
        if (c.payReject) const SizedBox(width: 12),
        if (c.payConfirm)
          Expanded(
            child: FilledButton(
              key: const Key('act-pay-confirm'),
              onPressed: _busy
                  ? null
                  : () async {
                      final utr = await _ask(
                          title: 'Confirm payment',
                          label: 'UTR id / transaction id',
                          button: 'Confirm payment',
                          hint: '6 to 40 letters, digits, - _ / .',
                          check: (v) => v.isEmpty ? 'Enter the UTR id or transaction id.' : null);
                      if (utr != null) await _run(() => _repo.confirmPayment(o.id, utr), 'Payment confirmed');
                    },
              child: const Text('Confirm payment'),
            ),
          ),
      ]));
    }
    final row = <Widget>[
      if (c.edit)
        OutlinedButton.icon(
          key: const Key('act-edit'),
          onPressed: _busy
              ? null
              : () {
                  ref.read(editRequestProvider.notifier).open(o);
                  context.go('/home/neworder');
                },
          icon: const Icon(Icons.edit),
          label: Text(o.status == 'rejected' ? 'Edit & resubmit' : 'Edit'),
        ),
      if (c.submit && o.status == 'draft')
        FilledButton(
          key: const Key('act-submit'),
          onPressed: _busy
              ? null
              : () async {
                  if (await _confirm('Submit for approval', 'The order will be sent for approval to ${o.approversLabel} — any one of them decides it.', 'Submit order')) {
                    await _run(() => _repo.submit(o.id), 'Order ${o.ref} submitted for approval');
                  }
                },
          child: const Text('Submit for approval'),
        ),
      if (c.delete)
        TextButton.icon(
          key: const Key('act-delete'),
          style: TextButton.styleFrom(foregroundColor: const Color(0xFFC81E1E)),
          onPressed: _busy
              ? null
              : () async {
                  if (await _confirm('Delete draft', 'Delete draft ${o.ref}? This cannot be undone.', 'Delete')) {
                    await _run(() => _repo.delete(o.id), 'Draft ${o.ref} deleted', leave: true);
                  }
                },
          icon: const Icon(Icons.delete_outline),
          label: const Text('Delete'),
        ),
    ];
    if (c.returnRequest) {
      row.add(OutlinedButton.icon(
        key: const Key('act-return'),
        onPressed: _busy ? null : () => _requestReturn(o),
        icon: const Icon(Icons.assignment_return_outlined),
        label: const Text('Request return'),
      ));
    }
    if (row.isNotEmpty) out.add(Padding(padding: const EdgeInsets.only(top: 8), child: Wrap(spacing: 8, runSpacing: 8, children: row)));
    if (c.correct) {   // the Rohan Super Admin corrects someone else's pending order (the web's "Edit order & rates")
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton.icon(
          key: const Key('act-correct'),
          onPressed: _busy ? null : () => context.push('/order/${o.id}/correct'),
          icon: const Icon(Icons.edit_note),
          label: Text(correctLabel(o.docType == 'invoice')),
        ),
      ));
    }
    return out;
  }

  /// A return of a completed order: reason and credit note are both required (orders.php ordRetRequest).
  Future<void> _requestReturn(Order o) async {
    final reason = TextEditingController(), cn = TextEditingController();
    Map<String, String> errs = {};
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: Text('Request return of ${o.ref}'),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
              key: const Key('ret-reason'),
              controller: reason,
              maxLength: 500,
              maxLines: 2,
              decoration: InputDecoration(labelText: 'Reason for the return', errorText: errs['reason'], border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 8),
            TextField(
              key: const Key('ret-cn'),
              controller: cn,
              maxLength: 200,
              decoration: InputDecoration(labelText: 'Credit note (number or details)', errorText: errs['credit_note'], border: const OutlineInputBorder()),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              key: const Key('ret-send'),
              onPressed: () {
                final e = <String, String>{
                  if (reason.text.trim().length < 3) 'reason': 'Enter the reason for the return.',
                  if (cn.text.trim().isEmpty) 'credit_note': 'Enter the credit note (number or details).',
                };
                if (e.isNotEmpty) return set(() => errs = e);
                Navigator.pop(ctx, true);
              },
              child: const Text('Request return'),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      await _run(() => _repo.requestReturn(o.id, reason: reason.text.trim(), creditNote: cn.text.trim()), 'Return requested for ${o.ref}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(orderDetailProvider(widget.id));
    final meta = ref.watch(ordersMetaProvider).value;
    ref.listen(pollTickProvider, (_, _) {   // the web's refreshDetail: not while an action runs or a dialog / another screen is on top
      if (!_busy && (ModalRoute.of(context)?.isCurrent ?? false)) ref.invalidate(orderDetailProvider(widget.id));
    });
    final o = a.value;
    return Scaffold(
      appBar: AppBar(title: Text(o?.ref ?? 'Order')),
      body: o == null
          ? (a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(orderDetailProvider(widget.id))) : const LoadingView())
          : RefreshIndicator(
              onRefresh: () async => ref.invalidate(orderDetailProvider(widget.id)),
              child: ListView(key: const Key('order-detail'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
                Wrap(spacing: 6, runSpacing: 4, children: orderPills(o)),
                const SizedBox(height: 10),
                if (o.status == 'rejected')
                  _Note(
                    color: const Color(0xFFFDE8E8),
                    child: Text('Rejected by ${o.decidedByName ?? (o.docType == 'invoice' ? 'the Super Admin' : 'HPCL')}'
                        '${(o.reviewComment ?? '').isNotEmpty ? ': “${o.reviewComment}”' : ''}'),
                  ),
                if (o.status == 'pending') _Note(color: const Color(0xFFE1EFFE), child: Text('This order is waiting for approval by ${o.approversLabel}.')),
                if (o.taxInv && o.status == 'approved' && o.invoiceEdits != null)
                  const _Note(key: Key('invoice-edited'), color: Color(0xFFE1EFFE), child: Text('ⓘ The Tax Invoice of this order has been edited after it was generated.')),
                if (o.taxInv && o.status == 'approved' && o.deliveryStage == 'delivered')
                  _Note(color: const Color(0xFFE1EFFE), child: Text('🔒 This order is completed (delivery confirmed), so its Tax Invoice is final and can no longer be edited${o.invoiceMode == 'manual' ? ' or replaced' : ''}.')),
                ..._actions(o),
                const SizedBox(height: 12),
                _Card(title: 'Outlet', children: [
                  _kv('Outlet', o.outlet),
                  _kv('SAP code', o.sapCode),
                  _kv('Regional office', o.ro),
                  _kv('District / State', [o.district, o.state].where((x) => (x ?? '').isNotEmpty).join(' / ')),
                  _kv('Sales area', o.salesArea),
                  _kv('Zone', o.zone),
                ]),
                _Card(title: 'Order', children: [
                  _kv('Order date', fmtDate(o.orderDate)),
                  _kv(o.docType == 'invoice' ? 'Placed by' : 'Created by', '${o.createdByName ?? o.createdBy}${o.docType == 'invoice' ? ' (HPCL)' : ''}'),
                  if (o.voucherNo != null) _kv('Sales Order no.', o.voucherNo),
                  if (o.invoiceNo != null) _kv('Tax Invoice no.', o.invoiceNo),
                  if ((o.remarks ?? '').isNotEmpty) _kv('Remarks', o.remarks),
                ]),
                if (o.figures != null) ..._figures(J(o.figures!)) else _Card(title: 'Items', children: [
                  for (final i in o.items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(i.item, style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text('${fmtN(i.ea)} EA · ${fmtN(i.vol)} L'),
                        if (i.foc > 0)
                          Text(i.paid != null ? '${fmtN(i.paid!)} ordered + ${fmtN(i.foc)} EA FOC (free of cost)' : 'Includes ${fmtN(i.foc)} EA FOC (free of cost)',
                              style: const TextStyle(color: Color(0xFF047857), fontSize: 13)),
                        if ((o.docType == 'invoice' || o.taxInv) && i.rate != null)
                          Text('Rate ${fmtMoney(i.rate!)} per EA + ${i.gst ?? 18}% GST', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
                      ]),
                    ),
                  const Divider(),
                  Text('Total ${fmtN(o.totalEa)} EA · ${fmtN(o.totalVol)} L', key: const Key('detail-total'), style: const TextStyle(fontWeight: FontWeight.w700)),
                ]),
                DocumentsSection(order: o),
                FilesSection(order: o, meta: meta, onChanged: () => ref.invalidate(orderDetailProvider(widget.id))),
                if (o.ret != null)
                  _Card(title: 'Return', children: [
                    Align(alignment: Alignment.centerLeft, child: returnPill(o.ret!.status)),
                    const SizedBox(height: 6),
                    _kv('Reason', o.ret!.reason),
                    _kv('Credit note', o.ret!.creditNote),
                    _kv('Requested by', '${o.ret!.requestedByName}${o.ret!.requestedAt != null ? ' · ${o.ret!.requestedAt}' : ''}'),
                    if (o.ret!.decidedByName != null)
                      _kv(o.ret!.status == 'approved' ? 'Approved by' : 'Rejected by',
                          '${o.ret!.decidedByName}${(o.ret!.decisionComment ?? '').isNotEmpty ? ': “${o.ret!.decisionComment}”' : ''}'),
                  ]),
                _Card(title: 'Status', children: [
                  for (final e in o.events) _EventTile(o, e),
                  for (final t in _upcoming(o, meta?.perms)) _UpcomingTile(t),
                ]),
              ]),
            ),
    );
  }

  /// The lines as the web's order page (itemsTable) and review (reviewItemsTable) show them: every figure from the server (get&figures=1).
  List<Widget> _figures(J f) {
    final priced = f.b('priced');
    const grey = TextStyle(color: Color(0xFF6B7280), fontSize: 13);
    const green = TextStyle(color: Color(0xFF047857), fontSize: 13);
    Widget kv(String k, String v, {bool bold = false}) => Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(children: [Expanded(child: Text(k, style: grey)), Text(v, style: TextStyle(fontSize: 13.5, fontWeight: bold ? FontWeight.w700 : FontWeight.normal))]),
        );
    final it = f.obj('items');
    final out = <Widget>[
      _Card(title: 'Items', children: [
        for (final l in it.list('lines'))
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l.s('item'), style: const TextStyle(fontWeight: FontWeight.w600)),
              if (l.s('foc_note').isNotEmpty) Text(l.s('foc_note'), style: green),
              if (l.s('calc_note').isNotEmpty) Text(l.s('calc_note'), style: green),
              kv('Qty (EA)', l.s('qty')),
              kv('Volume (L)', l.s('vol')),
              if (priced) ...[kv('Rate (₹/EA, incl. GST)', l.s('rate')), kv('GST', l.s('gst')), kv('Amount (₹, incl. GST)', l.s('amount'), bold: true)],
            ]),
          ),
        const Divider(),
        Text('Total ${it.obj('total').s('qty')} EA · ${it.obj('total').s('vol')} L', key: const Key('detail-total'), style: const TextStyle(fontWeight: FontWeight.w700)),
        if (priced) kv('Amount (₹, incl. GST)', it.obj('total').s('amount'), bold: true),
        if (it.s('note').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text(it.s('note'), style: grey)),
      ]),
    ];
    if (f.has('review')) {
      final r = f.obj('review');
      out.add(_Card(title: 'Review', children: [
        for (final l in r.list('lines'))
          Padding(
            key: Key('review-${l.s('item')}'),
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(l.s('item'), style: const TextStyle(fontWeight: FontWeight.w600)),
              if (l.s('calc_note').isNotEmpty) Text(l.s('calc_note'), style: green),
              kv('Ordered (EA)', l.s('ordered')),
              kv('FOC (EA)', l.s('foc')),
              kv('Total qty (EA)', l.s('total')),
              kv('Volume (L)', l.s('vol')),
              if (priced) ...[kv('Rate after FOC (₹/EA, incl. GST)', l.s('rate_after_foc')), kv('GST', l.s('gst')), kv('Amount (₹, incl. GST)', l.s('amount'), bold: true)],
            ]),
          ),
        const Divider(),
        kv('Total qty (EA)', r.obj('total').s('total'), bold: true),
        kv('Volume (L)', r.obj('total').s('vol')),
        if (priced) kv('Amount (₹, incl. GST)', r.obj('total').s('amount'), bold: true),
        for (final n in r.strings('notes')) Padding(padding: const EdgeInsets.only(top: 6), child: Text(n, style: grey)),
      ]));
    }
    return out;
  }

  /// Steps still to come, as the web lists them (orders.js timelineHtml), for display.
  List<String> _upcoming(Order o, MetaPerms? perms) {
    final pay = perms?.paymentStep ?? true;
    final dec = o.docType == 'invoice' ? 'Superadmin: Approved / Rejected' : 'Approved / Rejected';
    final up = <String>[];
    if (o.status == 'draft') up.addAll(['Submitted for approval', dec]);
    if (o.status == 'pending') up.add(dec);
    if (o.status == 'rejected') up.addAll(['Edit & resubmit', dec]);
    if (o.status != 'approved') {
      up.addAll(['Sales Order Generated', 'Transit', if (pay) 'Confirm payment', 'Payment Receipt', 'Proof of Delivery', 'Delivery Confirmed']);
    } else if (o.deliveryStage != 'delivered') {
      up.addAll([if (pay && o.pay?.status != 'confirmed') 'Confirm payment', if (!o.hasReceipt) 'Payment Receipt', 'Proof of Delivery', 'Delivery Confirmed']);
    }
    return up;
  }

  static Widget _kv(String k, String? v) => (v ?? '').isEmpty
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            SizedBox(width: 120, child: Text(k, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13))),
            Expanded(child: Text(v!, style: const TextStyle(fontSize: 14))),
          ]),
        );
}

class _Card extends StatelessWidget {
  const _Card({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        margin: const EdgeInsets.only(top: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Text(title, style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 10),
            ...children,
          ]),
        ),
      );
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.child, required this.color});
  final Widget child;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 8),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8)),
        child: child,
      );
}

class _EventTile extends StatelessWidget {
  const _EventTile(this.o, this.e);
  final Order o;
  final OrderEvent e;

  @override
  Widget build(BuildContext context) {
    final bad = e.action == 'rejected' || e.action == 'return_rejected' || e.action == 'payment_rejected';
    final who = e.username == 'system' ? 'Automatic' : '${e.userLabel}${(e.org ?? '').isNotEmpty ? ' · ${orgLabel(e.org)}' : ''}';
    final comment = (e.comment ?? '').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(bad ? Icons.cancel : Icons.check_circle, size: 18, color: bad ? const Color(0xFFC81E1E) : const Color(0xFF057A55)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(eventLabel(o, e.action), style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('$who · ${e.createdAt}', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12.5)),
            if (comment.isNotEmpty)
              Text(e.action == 'payment_confirmed' ? 'UTR / transaction id: $comment' : e.action == 'payment_rejected' ? 'Reason: $comment' : comment,
                  style: const TextStyle(fontSize: 13)),
          ]),
        ),
      ]),
    );
  }
}

class _UpcomingTile extends StatelessWidget {
  const _UpcomingTile(this.t);
  final String t;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(children: [
          const Icon(Icons.radio_button_unchecked, size: 18, color: Color(0xFF9CA3AF)),
          const SizedBox(width: 8),
          Text(t, style: const TextStyle(color: Color(0xFF6B7280))),
        ]),
      );
}
