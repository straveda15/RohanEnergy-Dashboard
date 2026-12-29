import 'package:flutter/services.dart' show FilteringTextInputFormatter;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/util/format.dart';
import '../../../core/util/json.dart';
import '../../admin/correct_order_screen.dart';
import '../../../core/widgets/common.dart';
import '../application/new_order_controller.dart';
import '../application/order_list_controller.dart';
import '../data/order_detail_provider.dart';
import '../data/order_models.dart';
import '../data/orders_repository.dart';
import '../../files/documents_section.dart';
import '../../files/files_section.dart';
import '../../shell/live_updates.dart';
import 'order_labels.dart';
import 'returns_page.dart';

export '../data/order_detail_provider.dart';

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
      final r = await f();
      final changed = r is Order ? r : (r is SaveResult ? r.order : null);
      if (changed != null && mounted) ref.read(orderDetailProvider(widget.id).notifier).show(changed);
      m.showSnackBar(SnackBar(content: Text(r is SaveResult ? submittedText(r.order, r.order2) : done)));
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

  /// A sheet with one text box: the comment / reason / UTR, under a short summary of the order. Returns null when cancelled.
  Future<String?> _ask({required String title, required String label, required String button, String? hint, bool required = false, String? Function(String)? check, Key? key, Color? color, Order? summary}) {
    final c = TextEditingController();
    String? err;
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => Padding(
          padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(ctx).bottom),
          child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
              if (summary != null) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(color: AppColors.subtle, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(summary.outlet ?? '', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                        Text('SAP ${summary.sapCode ?? ''} · ${summary.ro ?? ''}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                        Text('Placed by ${summary.createdByName ?? summary.createdBy}', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                      ]),
                    ),
                    const SizedBox(width: 10),
                    Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                      Text('${fmtN(summary.totalVol)} L', style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                      Text('${fmtN(summary.totalEa)} EA', style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                    ]),
                  ]),
                ),
              ],
              const SizedBox(height: 14),
              TextField(
                key: const Key('ask-field'),
                controller: c,
                autofocus: required,
                maxLength: 500,
                maxLines: required ? 3 : 2,
                decoration: InputDecoration(labelText: label, hintText: hint, errorText: err, errorMaxLines: 3, border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 8),
              FilledButton(
                key: key ?? const Key('ask-ok'),
                style: FilledButton.styleFrom(backgroundColor: color, minimumSize: const Size.fromHeight(46)),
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
              const SizedBox(height: 4),
              TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            ]),
          ),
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

  /// Approve / Reject, always in reach at the bottom of the screen.
  Widget _decideBar(Order o) => Material(
        color: Colors.white,
        shape: const Border(top: BorderSide(color: AppColors.border)),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
        Expanded(
          child: OutlinedButton.icon(
            key: const Key('act-reject'),
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFC81E1E)),
            onPressed: _busy
                ? null
                : () async {
                    final why = await _ask(
                        title: 'Reject order ${o.ref}',
                        summary: o,
                        color: AppColors.red,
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
                    final note = await _ask(title: 'Approve order ${o.ref}', summary: o, color: const Color(0xFF057A55), label: 'Comment (optional)', button: 'Approve', key: const Key('approve-ok'));
                    if (note != null) await _run(() => _repo.decide(o.id, approve: true, seenUpdatedAt: o.updatedAt, comment: note), 'Order ${o.ref} approved');
                  },
            icon: const Icon(Icons.check),
            label: const Text('Approve'),
          ),
        ),
      ]),
          ),
        ),
      );

  List<Widget> _actions(Order o) {
    final c = o.can;
    final out = <Widget>[];
    if (nextStep(o) == 'confirm') {
      final short = o.pay?.status == 'short';
      final p = o.pay;
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text(short
            ? 'Paid ${rupees(p?.amount)} of ${rupees(p?.total)}, remaining ${rupees(_remaining(p))}. Proceed ahead with a reason, or enter the remaining amount once it is paid.'
            : '${o.pay?.status == 'rejected' ? 'The payment was rejected — confirm it once it has been made. ' : ''}'
                'Confirm that the payment has been received: you enter the amount paid and the UTR id or transaction id. If it was not received, reject it with the reason. '
                '${o.receipt == null ? 'The payment receipt comes after this step.' : 'The Proof of Delivery comes after this step.'}'),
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
        if (c.payProceed)
          Expanded(
            child: FilledButton(
              key: const Key('act-pay-proceed'),
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFEA580C)),
              onPressed: _busy ? null : () => _proceedPayment(o),
              child: const Text('Proceed ahead'),
            ),
          ),
        if (c.payProceed && c.payConfirm) const SizedBox(width: 12),
        if (c.payConfirm)
          Expanded(
            child: (short ? OutlinedButton.new : FilledButton.new)(
              key: const Key('act-pay-confirm'),
              onPressed: _busy ? null : () => _confirmPayment(o, balance: short),
              child: Text(short ? '+ Enter remaining amount' : 'Confirm payment'),
            ),
          ),
      ]));
    }
    if (c.payBalance) {
      out.add(Padding(
        padding: const EdgeInsets.only(top: 8),
        child: OutlinedButton(
          key: const Key('act-pay-balance'),
          style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFC2410C)),
          onPressed: _busy ? null : () => _confirmPayment(o, balance: true),
          child: const Text('+ Enter remaining amount'),
        ),
      ));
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

  static double? _remaining(OrderPay? p) => p?.amount == null || p?.total == null ? null : ((p!.total! - p.amount!) * 100).round() / 100;

  /// The web's Confirm payment window: the amount paid and the UTR / transaction id. [balance]: the rest of a short payment (one more payment, up to what remains).
  Future<void> _confirmPayment(Order o, {bool balance = false}) async {
    final total = o.pay?.total ?? o.payTotal;
    final paid = balance ? (o.pay?.amount ?? 0.0) : 0.0;
    final res = await showDialog<({String utr, String amount})>(
      context: context,
      builder: (ctx) => _PayDialog(total: total, paid: paid, more: balance && total != null && paid > 0),
    );
    if (res == null) return;
    final short = total != null && res.amount.isNotEmpty && (double.tryParse(res.amount) ?? 0) < (total - paid) - 0.001;
    final due = total == null ? null : ((total - paid) * 100).round() / 100;
    final left = due == null || res.amount.isEmpty ? null : (((due - (double.tryParse(res.amount) ?? 0)) * 100).round() / 100);
    final done = short ? (balance ? 'Payment saved, ${rupees(left)} remaining' : 'Saved as a short payment') : balance ? 'Paid in full' : 'Payment confirmed';
    await _run(() => _repo.confirmPayment(o.id, res.utr, amount: res.amount), done);
  }

  /// Carry on with a short payment: the reason is kept on the order.
  Future<void> _proceedPayment(Order o) async {
    final why = await _ask(
        title: 'Proceed with a short payment',
        label: 'Reason (required)',
        button: 'Proceed ahead',
        required: true,
        hint: 'The next steps open for this order. It stays marked as a short payment, with your reason.',
        check: (v) => v.isEmpty ? 'Enter the reason for proceeding.' : v.length < 3 ? 'The reason is too short.' : null);
    if (why != null) await _run(() => _repo.proceedPayment(o.id, why), 'Reason saved. The order can go ahead');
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
      appBar: AppBar(
        title: Text(o?.ref ?? 'Order'),
        bottom: _busy ? const PreferredSize(preferredSize: Size.fromHeight(3), child: LinearProgressIndicator(minHeight: 3)) : null,
      ),
      bottomNavigationBar: o != null && o.can.decide ? _decideBar(o) : null,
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
                if (o.status == 'approved' && (o.pay?.short ?? false)) _shortNote(o),
                if (o.taxInv && o.status == 'approved' && o.invoiceEdits != null)
                  const _Note(key: Key('invoice-edited'), color: Color(0xFFE1EFFE), child: Text('ⓘ The Tax Invoice of this order has been edited after it was generated.')),
                if (o.taxInv && o.status == 'approved' && o.deliveryStage == 'delivered')
                  _Note(color: const Color(0xFFE1EFFE), child: Text('🔒 This order is completed (delivery confirmed), so its Tax Invoice is final and can no longer be edited${o.invoiceMode == 'manual' ? ' or replaced' : ''}.')),
                ..._actions(o),
                UploadStep(order: o, meta: meta, onChanged: () => ref.invalidate(orderDetailProvider(widget.id))),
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
                  if (o.voucherNo != null) _kv(o.split ? 'Sales Order no. (HP DEF)' : 'Sales Order no.', o.voucherNo),
                  if (o.voucherNo2 != null) _kv('Sales Order no. (TATA)', o.voucherNo2),
                  if (o.invoiceNo != null) _kv(o.split ? 'Tax Invoice no. (HP DEF)' : 'Tax Invoice no.', o.invoiceNo),
                  if (o.invoiceNo2 != null) _kv('Tax Invoice no. (TATA)', o.invoiceNo2),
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
    final tata = o.tataFlow;
    final up = <String>[];
    if (o.status == 'draft') up.addAll(['Submitted for approval', dec]);
    if (o.status == 'pending') up.add(dec);
    if (o.status == 'rejected') up.addAll(['Edit & resubmit', dec]);
    // Tata Motors goods: Transit -> Proof of Delivery -> Confirm payment -> Payment receipt -> Delivery confirmed (the web's timelineHtml)
    if (o.status != 'approved') {
      final cp = pay ? ['Confirm payment'] : <String>[];
      up.addAll(['Sales Order Generated', 'Transit', ...(tata ? ['Proof of Delivery', ...cp, 'Payment Receipt'] : [...cp, 'Payment Receipt', 'Proof of Delivery']), 'Delivery Confirmed']);
    } else if (o.deliveryStage != 'delivered') {
      final cp = (!pay || o.pay?.status == 'confirmed') ? <String>[] : ['Confirm payment'];
      if (tata) {
        up.addAll([if (o.pod == null) 'Proof of Delivery', ...cp, if (!o.hasReceipt) 'Payment Receipt', 'Delivery Confirmed']);
      } else {
        up.addAll([...cp, if (!o.hasReceipt) 'Payment Receipt', 'Proof of Delivery', 'Delivery Confirmed']);
      }
    }
    return up;
  }

  /// The orange note of a short payment (the web's shortNote): what was paid, what remains, and who proceeded with which reason.
  Widget _shortNote(Order o) {
    final p = o.pay!;
    return Container(
      key: const Key('short-note'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0xFFFFF7ED), border: Border.all(color: const Color(0xFFFDBA74)), borderRadius: BorderRadius.circular(8)),
      child: Text.rich(TextSpan(style: const TextStyle(color: Color(0xFF9A3412)), children: [
        const TextSpan(text: 'Short payment: ', style: TextStyle(fontWeight: FontWeight.w700)),
        TextSpan(text: 'Paid ${rupees(p.amount)} · Remaining ${rupees(_remaining(p))} · Total ${rupees(p.total)}.'),
        if (p.status == 'short') const TextSpan(text: ' The next steps open after somebody proceeds with a reason, or the remaining amount is entered.'),
        if (p.status != 'short' && p.shortReason.isNotEmpty) TextSpan(text: ' Proceeded by ${p.shortBy}: “${p.shortReason}”'),
      ])),
    );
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

  /// The newest "Payment confirmed" row shows the amount paid (the web's lastPaid).
  bool get isLastPaid => o.events.lastIndexWhere((x) => x.action == 'payment_confirmed') == o.events.indexOf(e);

  @override
  Widget build(BuildContext context) {
    final bad = e.action == 'rejected' || e.action == 'return_rejected' || e.action == 'payment_rejected';
    final orange = e.action == 'payment_short' || e.action == 'payment_proceeded' || (e.action == 'payment_balance' && !(e.comment ?? '').contains('paid in full'));
    final who = e.username == 'system' ? 'Automatic' : '${e.userLabel}${(e.org ?? '').isNotEmpty ? ' · ${orgLabel(e.org)}' : ''}';
    final comment = (e.comment ?? '').trim();
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(bad ? Icons.cancel : orange ? Icons.error : Icons.check_circle, size: 18, color: bad ? const Color(0xFFC81E1E) : orange ? const Color(0xFFEA580C) : const Color(0xFF057A55)),
        const SizedBox(width: 8),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(eventLabel(o, e.action), style: const TextStyle(fontWeight: FontWeight.w600)),
            Text('$who · ${e.createdAt}', style: const TextStyle(color: Color(0xFF6B7280), fontSize: 12.5)),
            if (comment.isNotEmpty)
              Text(
                  e.action == 'payment_confirmed'
                      ? 'UTR / transaction id: $comment${isLastPaid && o.pay?.amount != null ? ' · Amount paid ${rupees(o.pay!.amount)}' : ''}'
                      : e.action == 'payment_rejected' || e.action == 'payment_proceeded'
                          ? 'Reason: $comment'
                          : comment,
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

/// The web's Confirm payment window: the amount paid and the UTR / transaction id. [total]: what the order comes to (null = an order without prices: no amount
/// is asked for). [paid]: already received on a short payment - the amount asked for is then the next payment, up to what remains.
class _PayDialog extends StatefulWidget {
  const _PayDialog({required this.total, required this.paid, required this.more});
  final double? total;
  final double paid;
  final bool more;

  @override
  State<_PayDialog> createState() => _PayDialogState();
}

class _PayDialogState extends State<_PayDialog> {
  final _amt = TextEditingController();
  final _utr = TextEditingController();
  String? _amtErr, _utrErr;

  double? get _due => widget.total == null ? null : ((widget.total! - widget.paid) * 100).round() / 100;
  double? get _typed => double.tryParse(_amt.text.trim());

  @override
  void dispose() {
    _amt.dispose();
    _utr.dispose();
    super.dispose();
  }

  /// The hint under the amount box, as the web's (red: over / zero, orange: short).
  (String, bool, bool) _hint() {
    final due = _due, n = _typed;
    if (due == null || _amt.text.trim().isEmpty || n == null) return ('', false, false);
    if (n > due + 0.001) return ('The amount paid cannot be more than the ${widget.more ? 'remaining amount' : 'total'} (${rupees(due)}).', true, false);
    if (!(n > 0)) return ('The amount paid must be more than 0.', true, false);
    if (n < due - 0.001) {
      final left = ((due - n) * 100).round() / 100;
      return (widget.more ? '${rupees(left)} will still remain.' : 'Short by ${rupees(left)}. The order will be marked orange and you will be asked for a reason to proceed.', false, true);
    }
    return ('', false, false);
  }

  void _save() {
    final utr = _utr.text.trim();
    final amount = _amt.text.trim();
    String? ae, ue;
    if (widget.total != null) {
      if (amount.isEmpty) {
        ae = 'Enter the amount paid.';
      } else if (!RegExp(r'^\d{1,12}(\.\d{1,2})?$').hasMatch(amount)) {
        ae = 'Enter the amount paid in numbers only.';
      } else if (!((_typed ?? 0) > 0)) {
        ae = 'The amount paid must be more than 0.${widget.more ? '' : ' If nothing was received, reject the payment.'}';
      } else if ((_typed ?? 0) > (_due ?? 0) + 0.001) {
        ae = 'The amount paid cannot be more than the ${widget.more ? 'remaining' : 'total'} amount.';
      }
    }
    if (utr.isEmpty) {
      ue = 'Enter the UTR id or transaction id.';
    } else if (!RegExp(r'^[A-Za-z0-9][A-Za-z0-9\-_/.]{5,39}$').hasMatch(utr)) {
      ue = 'Enter a valid UTR id / transaction id (6 to 40 letters, digits, - _ / .).';
    }
    if (ae != null || ue != null) return setState(() { _amtErr = ae; _utrErr = ue; });
    Navigator.pop(context, (utr: utr, amount: amount));
  }

  @override
  Widget build(BuildContext context) {
    final (hint, bad, warn) = _hint();
    final n = _typed, due = _due;
    final blocked = due != null && n != null && (n > due + 0.001 || !(n > 0));
    final short = due != null && n != null && n > 0 && n < due - 0.001;
    return AlertDialog(
      title: Text(widget.more ? 'Enter remaining amount' : 'Confirm payment'),
      content: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (widget.total != null) ...[
            Text('Order total ${rupees(widget.total)}${widget.more ? ' · already paid ${rupees(widget.paid)} · remaining ${rupees(due)}' : ''}',
                style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13)),
            const SizedBox(height: 10),
            TextField(
              key: const Key('pay-amount'),
              controller: _amt,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^\d{0,12}\.?\d{0,2}'))],
              onChanged: (_) => setState(() => _amtErr = null),
              decoration: InputDecoration(
                labelText: '${widget.more ? 'Amount paid now' : 'Amount paid'} (₹) (required)',
                hintText: 'Amount received',
                errorText: _amtErr,
                errorMaxLines: 3,
                border: const OutlineInputBorder(),
              ),
            ),
            if (hint.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 4),
                child: Text(hint, key: const Key('pay-hint'), style: TextStyle(fontSize: 12.5, color: bad ? const Color(0xFFC81E1E) : warn ? const Color(0xFFC2410C) : const Color(0xFF6B7280))),
              ),
            const SizedBox(height: 8),
          ],
          TextField(
            key: const Key('ask-field'),
            controller: _utr,
            maxLength: 40,
            onChanged: (_) => setState(() => _utrErr = null),
            decoration: InputDecoration(labelText: 'UTR id / transaction id', hintText: '6 to 40 letters, digits, - _ / .', errorText: _utrErr, errorMaxLines: 3, border: const OutlineInputBorder()),
          ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(
          key: const Key('ask-ok'),
          onPressed: blocked ? null : _save,
          child: Text(short ? (widget.more ? 'Save part payment' : 'Save short payment') : '✓ Confirm payment'),
        ),
      ],
    );
  }
}
