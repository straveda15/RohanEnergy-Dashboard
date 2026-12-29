import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../admin/admin_widgets.dart';
import '../orders/data/order_models.dart' show FileRule;
import 'distributor_data.dart';
import 'po_actions.dart';
import 'po_edit.dart';

Color _pillColor(String s) => switch (s) {
      'completed' => const Color(0xFF047857),
      'rejected' => const Color(0xFFC81E1E),
      'pending' => const Color(0xFFB45309),
      _ => const Color(0xFF1D4ED8),
    };

class PoPill extends StatelessWidget {
  const PoPill(this.status, {super.key, required this.admin, this.tata = false});
  final String status;
  final bool admin, tata;
  @override
  Widget build(BuildContext context) {
    final c = _pillColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Text(poStatusLabel(status, admin: admin, tata: tata), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
    );
  }
}

/// The Purchase Order list: the Distributor's own ("Purchase Orders", page dpo) or every Distributor's (the Super Admin's "Purchase Orders", page purchase).
class PoListPage extends ConsumerStatefulWidget {
  const PoListPage({super.key, required this.admin});
  final bool admin;
  @override
  ConsumerState<PoListPage> createState() => _PoListPageState();
}

class _PoListPageState extends ConsumerState<PoListPage> {
  String filter = '', q = '';
  Timer? _live;

  @override
  void initState() {
    super.initState();
    // the web re-reads the list every 8 s while it is open
    _live = Timer.periodic(const Duration(seconds: 15), (_) {
      if (mounted && ModalRoute.of(context)?.isCurrent == true) ref.invalidate(poListProvider);
    });
  }

  @override
  void dispose() {
    _live?.cancel();
    super.dispose();
  }

  /// The quick buttons of a card: the step that is due and the uploaded documents, without opening the Purchase Order.
  List<Widget> _quick(J p, FileRule rule) {
    final adm = widget.admin, id = p.i('id'), step = poStep(p, admin: adm);
    Widget go(String key, String label, IconData icon, VoidCallback f) =>
        FilledButton.icon(key: Key(key), style: FilledButton.styleFrom(visualDensity: VisualDensity.compact), onPressed: f, icon: Icon(icon, size: 16), label: Text(label));
    Widget doc(String kind, String label) => OutlinedButton.icon(
          key: Key('po-q-doc-$kind-$id'),
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: () => poOpenFile(context, ref, p, kind),
          icon: const Icon(Icons.attach_file, size: 16),
          label: Text(label),
        );
    return [
      // approving is done on the Review page, never straight from the list
      if (step == 'decide') ...[
        go('po-q-review-$id', 'Review', Icons.fact_check_outlined, () => _open(id)),
        OutlinedButton.icon(
          key: Key('po-q-edit-$id'),
          style: OutlinedButton.styleFrom(visualDensity: VisualDensity.compact),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PoEditPage(po: p))),
          icon: const Icon(Icons.edit_note, size: 16),
          label: const Text('Edit'),
        ),
      ],
      if (step == 'invoice') go('po-q-upload-$id', 'Upload invoice', Icons.upload_file, () => poUpload(context, ref, p, 'pod', rule)),
      if (step == 'delivery') go('po-q-upload-$id', 'Upload POD', Icons.upload_file, () => poUpload(context, ref, p, 'pod', rule)),
      if (step == 'receipt') go('po-q-upload-$id', 'Upload receipt', Icons.upload_file, () => poUpload(context, ref, p, 'payment', rule)),
      if (step == 'pay') go('po-q-pay-$id', 'Confirm payment', Icons.check, () => poAskPay(context, ref, p)),
      if (p.obj('files').has('pod')) doc('pod', poIsTata(p) ? 'POD' : 'Invoice'),
      if (p.obj('files').has('payment')) doc('payment', 'Receipt'),
    ];
  }

  void _open(int id) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PoDetailPage(id: id, admin: widget.admin)));

  bool _match(J p) {
    final st = p.s('status');
    if (filter.isNotEmpty && !(filter == 'open' ? const {'approved', 'pod', 'paid'}.contains(st) : st == filter)) return false;
    final t = q.trim().toLowerCase();
    return t.isEmpty || '${p.s('po_no')} ${p.s('dist')} ${p.s('utr')} ${poItemsText(p)}'.toLowerCase().contains(t);
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(poListProvider);
    final v = a.value;
    if (v == null) return a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(poListProvider)) : const LoadingView();
    final all = v.list('pos');
    final rows = all.where(_match).toList();
    final rule = poFileRule(ref.watch(poMetaProvider).value);
    num sum(Iterable<J> l) => l.fold<num>(0, (t, p) => t + p.n('amount'));
    List<J> of(Set<String> s) => all.where((p) => s.contains(p.s('status'))).toList();
    final pend = of({'pending'}), prog = of({'approved', 'pod', 'paid'}), done = of({'completed'}), rej = of({'rejected'});
    Widget metric(String k, String n, String sub, Color c) => Expanded(
          child: Card(
            margin: const EdgeInsets.all(3),
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(k, style: const TextStyle(fontSize: 11, color: Color(0xFF6B7280)), maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(n, style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: c)),
                Text(sub, style: const TextStyle(fontSize: 11), maxLines: 1, overflow: TextOverflow.ellipsis),
              ]),
            ),
          ),
        );
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(poListProvider),
      child: ListView(key: const Key('po-list'), padding: const EdgeInsets.fromLTRB(10, 8, 10, 24), children: [
        Row(children: [
          metric(widget.admin ? 'Pending approval' : 'Waiting for approval', '${pend.length}', rupees(sum(pend)), const Color(0xFFB45309)),
          metric('In progress', '${prog.length}', widget.admin ? rupees(sum(prog)) : 'invoice / payment / receipt', const Color(0xFF1D4ED8)),
        ]),
        Row(children: [
          metric('Completed', '${done.length}', rupees(sum(done)), const Color(0xFF047857)),
          metric('Rejected', '${rej.length}', rupees(sum(rej)), const Color(0xFFC81E1E)),
        ]),
        const SizedBox(height: 6),
        Wrap(spacing: 6, children: [
          for (final f in const [('', 'All'), ('pending', 'Pending'), ('open', 'In progress'), ('completed', 'Completed'), ('rejected', 'Rejected')])
            ChoiceChip(key: Key('po-f-${f.$1}'), label: Text(f.$2), selected: filter == f.$1, onSelected: (_) => setState(() => filter = f.$1)),
        ]),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: TextField(
            key: const Key('po-search'),
            onChanged: (t) => setState(() => q = t),
            decoration: InputDecoration(isDense: true, border: const OutlineInputBorder(), prefixIcon: const Icon(Icons.search), hintText: 'PO number, ${widget.admin ? 'distributor, ' : ''}item, UTR…'),
          ),
        ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.all(24),
            child: Text(
              all.isNotEmpty ? 'No Purchase Order matches these filters.' : (widget.admin ? 'No Purchase Order has been placed yet.' : 'You have not placed a Purchase Order yet. Use the “New Purchase” tab.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Theme.of(context).colorScheme.outline),
            ),
          ),
        for (final p in rows)
          Card(
            key: Key('po-${p.i('id')}'),
            child: InkWell(
              onTap: () => _open(p.i('id')),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(p.s('po_no'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Text(fmtDate(p.s('created_at')), style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280))),
                    const SizedBox(width: 8),
                    Flexible(child: Align(alignment: Alignment.centerRight, child: PoPill(p.s('status'), admin: widget.admin, tata: poIsTata(p)))),
                  ]),
                  if (widget.admin) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${p.s('dist')} · ${p.s('dist_user')}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(poItemsText(p), style: const TextStyle(fontSize: 13))),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${p.s('brand_name').isEmpty ? '' : '${p.s('brand_name')} · '}${fmtN(p.n('ea'))} EA · ${fmtN(p.n('litres'))} L · ${rupees(p.n('amount'))}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                  if (_quick(p, rule) case final buttons when buttons.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Wrap(spacing: 8, runSpacing: 4, children: buttons)),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

const _evLabels = {
  'placed': 'Purchase Order placed',
  'approved': 'Approved',
  'rejected': 'Rejected',
  'invoice': 'Invoice uploaded',
  'edited': 'Purchase Order edited',
  'pod': 'Invoice uploaded',
  'delivery': 'Proof of Delivery uploaded',
  'payment': 'Payment confirmed',
  'receipt': 'Payment receipt uploaded',
  'completed': 'Completed',
};

/// One Purchase Order (distributor.js openPo): its details, the status history with the next steps, and what the user can do now.
class PoDetailPage extends ConsumerStatefulWidget {
  const PoDetailPage({super.key, required this.id, required this.admin});
  final int id;
  final bool admin;
  @override
  ConsumerState<PoDetailPage> createState() => _PoDetailPageState();
}

class _PoDetailPageState extends ConsumerState<PoDetailPage> {
  bool busy = false;

  @override
  void dispose() {
    super.dispose();
  }

  void _reload() => ref.invalidate(poListProvider);

  Future<void> _run(Future<void> Function() f) async {
    final m = ScaffoldMessenger.of(context);
    setState(() => busy = true);
    try {
      await f();
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
    } finally {
      if (mounted) setState(() => busy = false);
      _reload();
    }
  }

  /// Approve / Reject as on a normal order: a sheet with what is being decided and the comment (required when rejecting).
  Future<void> _decide(J p, bool approve) async {
    final why = await showModalBottomSheet<String>(context: context, isScrollControlled: true, useSafeArea: true, builder: (_) => _DecideSheet(po: p, approve: approve));
    if (why == null || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    await _run(() async {
      await ref.read(distRepositoryProvider).decide(p.i('id'), approve: approve, comment: why);
      m.showSnackBar(SnackBar(content: Text(approve ? 'Purchase Order approved' : 'Purchase Order rejected')));
    });
  }

  /// Approve / Reject, always in reach at the bottom of the screen.
  Widget _decideBar(J p) => Material(
        color: Colors.white,
        shape: const Border(top: BorderSide(color: Color(0xFFE5E7EB))),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(children: [
              Expanded(
                child: OutlinedButton.icon(
                  key: const Key('po-reject'),
                  style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFC81E1E)),
                  onPressed: busy ? null : () => _decide(p, false),
                  icon: const Icon(Icons.close),
                  label: const Text('Reject'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: FilledButton.icon(
                  key: const Key('po-approve'),
                  style: FilledButton.styleFrom(backgroundColor: const Color(0xFF057A55)),
                  onPressed: busy ? null : () => _decide(p, true),
                  icon: const Icon(Icons.check),
                  label: const Text('Approve'),
                ),
              ),
            ]),
          ),
        ),
      );

  /// A pending Purchase Order for Rohan: the same cards as a normal order waiting for approval (order_detail_page.dart).
  Widget _review(BuildContext context, J p, List<Widget> timeline) {
    final d = p.obj('dist_info');
    const green = TextStyle(color: Color(0xFF047857), fontSize: 13);
    Widget kv(String k, String v, {bool bold = false}) => Padding(
          padding: const EdgeInsets.only(top: 2),
          child: Row(children: [
            Expanded(child: Text(k, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13))),
            Text(v, style: TextStyle(fontSize: 13.5, fontWeight: bold ? FontWeight.w700 : FontWeight.normal)),
          ]),
        );
    return ListView(key: const Key('po-detail'), padding: const EdgeInsets.fromLTRB(12, 8, 12, 32), children: [
      Row(children: [Expanded(child: Text(p.s('po_no'), style: Theme.of(context).textTheme.titleLarge)), PoPill(p.s('status'), admin: true, tata: poIsTata(p))]),
      const SizedBox(height: 8),
      const Note('This Purchase Order is waiting for approval by Rohan Energy. Approving uses up the stock of these items.'),
      OutlinedButton.icon(
        key: const Key('po-edit'),
        onPressed: busy ? null : () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PoEditPage(po: p))),
        icon: const Icon(Icons.edit_note),
        label: const Text('Edit order & rates'),
      ),
      SectionCard(title: 'Distributor', children: [
        KV('Distributor', p.s('dist')),
        KV('Username', p.s('dist_user')),
        for (final f in const [('contact', 'Contact'), ('phone', 'Phone'), ('state', 'State'), ('gstin', 'GSTIN'), ('address', 'Address')])
          if (d.s(f.$1).isNotEmpty) KV(f.$2, d.s(f.$1)),
      ]),
      SectionCard(title: 'Order', children: [
        KV('PO date', fmtDate(p.s('created_at'))),
        KV('Placed by', '${p.s('dist')} (Distributor)'),
        const KV('Order to', 'Rohan Energy'),
        KV('Product', p.s('brand_name')),
        if (p.s('remarks').isNotEmpty) KV('Remarks', p.s('remarks')),
      ]),
      SectionCard(title: 'Review', children: [
        for (final i in p.list('items'))
          Padding(
            key: Key('review-${i.i('pid')}'),
            padding: const EdgeInsets.only(bottom: 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Text(i.s('item'), style: const TextStyle(fontWeight: FontWeight.w600)),
              if (i.s('calc_note').isNotEmpty) Text(i.s('calc_note'), style: green),
              kv('Ordered (EA)', fmtN(i.n('paid'))),
              kv('FOC (EA)', fmtN(i.n('foc'))),
              kv('Total qty (EA)', fmtN(i.n('ea'))),
              kv('Volume (L)', fmtN(i.n('litres'))),
              kv('Rate after FOC (₹/EA, incl. GST)', rupees(i.n('rate_after_foc'))),
              kv('GST', '${fmtN(i.n('gst'))}%'),
              kv('Amount (₹, incl. GST)', rupees(i.n('amount')), bold: true),
            ]),
          ),
        const Divider(),
        kv('Total qty (EA)', fmtN(p.n('ea')), bold: true),
        kv('Volume (L)', fmtN(p.n('litres'))),
        kv('Amount (₹, incl. GST)', rupees(p.n('amount')), bold: true),
        const Padding(padding: EdgeInsets.only(top: 6), child: Hint('To change the FOC of a line, use Edit order & rates — it has a FOC column.')),
      ]),
      SectionCard(title: 'Status history', sub: 'Every step is recorded with user and time. Greyed steps are still to come.', children: timeline),
    ]);
  }

  Widget _file(J p, String kind) {
    if (!p.obj('files').has(kind)) return const SizedBox.shrink();
    final f = p.obj('files').obj(kind);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        const Icon(Icons.attach_file, size: 16),
        Expanded(child: Text('${f.s('name')} · ${poSize(f.i('size'))}', style: const TextStyle(fontSize: 13))),
        TextButton(key: Key('po-open-$kind'), onPressed: busy ? null : () => poOpenFile(context, ref, p, kind), child: const Text('Open')),
        IconButton(key: Key('po-download-$kind'), tooltip: 'Download', onPressed: busy ? null : () => poSaveFile(context, ref, p, kind), icon: const Icon(Icons.download_outlined, size: 20)),
      ]),
    );
  }

  Widget _uploadBox(J p, String kind, bool replace, FileRule rule) {
    final lbl = poDocName(p, kind);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Hint('${replace ? 'Wrong file? Upload the correct $lbl: it replaces this one until the payment is confirmed.' : 'Upload the $lbl'} (PDF, Word, Excel, CSV or an image, max ${poSize(rule.maxBytes)}).'
          '${kind == 'payment' || poIsTata(p) ? ' The Purchase Order is completed with it and the units are added to the Distributor inventory.' : ''}'),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: FilledButton.icon(
          key: Key('po-upload-$kind'),
          onPressed: busy ? null : () => poUpload(context, ref, p, kind, rule),
          icon: const Icon(Icons.upload_file, size: 18),
          label: Text(replace ? 'Replace' : 'Upload $lbl'),
        ),
      ),
    ]);
  }

  static const _grey = Color(0xFF9CA3AF);

  Widget _step(String title, {Color color = _grey, IconData icon = Icons.radio_button_unchecked, Widget? body}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(icon, size: 18, color: color),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title, style: TextStyle(fontWeight: FontWeight.w600, color: color == _grey ? const Color(0xFF6B7280) : null)),
              ?body,
            ]),
          ),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(poListProvider);
    final p = list.value?.list('pos').where((x) => x.i('id') == widget.id).firstOrNull;
    final rule = poFileRule(ref.watch(poMetaProvider).value);
    return Scaffold(
      appBar: AppBar(title: Text(p == null ? 'Purchase Order' : 'Purchase Order ${p.s('po_no')}')),
      bottomNavigationBar: p != null && widget.admin && p.s('status') == 'pending' ? _decideBar(p) : null,
      body: p == null
          ? (list.hasError ? ErrorView(message: ErrorView.messageOf(list.error!), onRetry: _reload) : (list.isLoading ? const LoadingView() : const EmptyView(message: 'This Purchase Order was not found.')))
          : _body(context, p, rule),
    );
  }

  Widget _body(BuildContext context, J p, FileRule rule) {
    final adm = widget.admin, st = p.s('status'), tata = poIsTata(p);
    final canDecide = adm && st == 'pending';
    final items = p.list('items');
    final log = p.list('log');
    final acts = log.map((e) => e.s('action')).toList();
    final lastInv = [acts.lastIndexOf('invoice'), acts.lastIndexOf('pod')].reduce((a, b) => a > b ? a : b);
    final timeline = <Widget>[];
    for (var i = 0; i < log.length; i++) {
      final e = log[i], a = e.s('action');
      final bad = a == 'rejected';
      final isLast = i == log.length - 1;
      final body = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Hint('${e.s('by')} · ${fmtDateTime(e.s('at'))}'),
        if ((a == 'invoice' || a == 'pod') && i == lastInv) ...[_file(p, 'pod'), if (st == 'pod') ...[const SizedBox(height: 6), _uploadBox(p, 'pod', true, rule)]],
        if (a == 'delivery') _file(p, 'pod'),
        if ((a == 'invoice' || a == 'pod') && i != lastInv) Hint('${e.s('note')} (replaced by a newer invoice)'),
        if (a == 'receipt') _file(p, 'payment'),
        if (a == 'payment') Text('UTR / transaction id ${p.s('utr')} · ${fmtDate(p.s('pay_date'))} · amount paid ${rupees(p.nn('pay_amount'))}', style: const TextStyle(fontSize: 13)),
        if (e.s('note').isNotEmpty && !const {'invoice', 'pod', 'delivery', 'receipt', 'payment'}.contains(a)) Text(e.s('note'), style: const TextStyle(fontSize: 13)),
      ]);
      timeline.add(_step(_evLabels[a] ?? a,
          color: bad ? const Color(0xFFC81E1E) : (isLast && st == 'pending' ? const Color(0xFFB45309) : const Color(0xFF047857)),
          icon: bad ? Icons.cancel : (isLast && st == 'pending' ? Icons.schedule : Icons.check_circle),
          body: body));
    }
    final up = <(String, Widget?)>[];
    if (st == 'pending') up.add(('Approved / Rejected by Rohan Energy', null));
    if (tata) {
      if (st == 'pending' || st == 'approved') up.add(('Proof of Delivery', st == 'approved' ? _uploadBox(p, 'pod', false, rule) : null));
    } else {
      if (st == 'pending' || st == 'approved') up.add(('Invoice', st == 'approved' ? _uploadBox(p, 'pod', false, rule) : null));
      if (st == 'pending' || st == 'approved' || st == 'pod') {
        up.add((
          'Confirm payment',
          st == 'pod'
              ? (adm
                  ? const Hint('Waiting for the Distributor to confirm the payment.')
                  : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Hint('Confirm the payment you made to Rohan Energy with its UTR / transaction id.'),
                      Padding(padding: const EdgeInsets.only(top: 6), child: FilledButton.icon(key: const Key('po-pay'), onPressed: busy ? null : () => poAskPay(context, ref, p), icon: const Icon(Icons.check, size: 18), label: const Text('Confirm payment'))),
                    ]))
              : null
        ));
      }
      if (st != 'completed' && st != 'rejected') up.add(('Payment receipt', st == 'paid' ? _uploadBox(p, 'payment', false, rule) : null));
    }
    if (st != 'completed' && st != 'rejected') up.add(('Completed: units added to the Distributor inventory', null));
    for (final u in up) {
      timeline.add(_step(u.$1, body: u.$2));
    }

    if (canDecide) return _review(context, p, timeline);

    return ListView(key: const Key('po-detail'), padding: const EdgeInsets.fromLTRB(12, 8, 12, 32), children: [
      Row(children: [Expanded(child: Text(p.s('po_no'), style: Theme.of(context).textTheme.titleLarge)), PoPill(st, admin: adm, tata: tata)]),
      SectionCard(title: 'Purchase Order details', sub: '${adm ? 'Placed by the Distributor ${p.s('dist')}.' : 'Placed by you.'} It is decided by Rohan Energy.', children: [
        if (st == 'rejected') Note('Rejected by ${p.s('decided_by').isEmpty ? 'Rohan Energy' : p.s('decided_by')}${p.s('review_comment').isEmpty ? '' : ': “${p.s('review_comment')}”'}', color: kErr),
        if (st == 'pending')
          Note('This Purchase Order is waiting for approval by Rohan Energy. ${adm ? 'Approving uses up the stock of these items.' : (tata ? 'When it is approved, upload the Proof of Delivery: that completes it.' : 'When it is approved you upload the invoice, confirm the payment (UTR number) and upload the payment receipt.')}'),
        KV('PO date', fmtDate(p.s('created_at'))),
        KV('Distributor', p.s('dist')),
        const KV('Order to', 'Rohan Energy'),
        if (p.s('brand_name').isNotEmpty) KV('Product', p.s('brand_name')),
        KV('Total quantity', '${fmtN(p.n('ea'))} EA${p.i('foc') > 0 ? ' (incl. ${fmtN(p.i('foc'))} FOC)' : ''} · ${fmtN(p.n('litres'))} L'),
        KV('Total amount', '${rupees(p.n('amount'))} incl. GST', bold: true),
        KV(st == 'rejected' ? 'Rejected by' : 'Approved by', p.s('decided_by').isEmpty ? '—' : '${p.s('decided_by')}${p.s('decided_at').isEmpty ? '' : ' · ${fmtDateTime(p.s('decided_at'))}'}'),
        if (p.s('utr').isNotEmpty) KV('Payment', 'UTR ${p.s('utr')} · ${fmtDate(p.s('pay_date'))} · ${rupees(p.nn('pay_amount'))}'),
        const Divider(height: 24),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.s('item'), style: const TextStyle(fontWeight: FontWeight.w600)),
              if (i.i('foc') > 0) Hint('Ordered ${fmtN(i.n('paid'))} EA + ${fmtN(i.i('foc'))} EA FOC'),
              Text('${fmtN(i.n('ea'))} EA · ${fmtN(i.n('litres'))} L · ${rupees(i.n('rate_incl'))} per EA · ${rupees(i.n('amount'))}', style: const TextStyle(fontSize: 13)),
            ]),
          ),
        if (p.s('remarks').isNotEmpty) ...[const SizedBox(height: 10), const Text('Remarks', style: TextStyle(color: Color(0xFF6B7280), fontSize: 13)), Text('“${p.s('remarks')}”')],
      ]),
      SectionCard(title: 'Status history', sub: 'Every step is recorded with user and time. Greyed steps are still to come.', children: timeline),
    ]);
  }
}

/// New Purchase (distributor.js newPage): the quantity of each product the Distributor may order. The FOC, the totals and the amount are the server's
/// (po_quote); HP DEF and TATA Motors on one form become two Purchase Orders.
class NewPurchasePage extends ConsumerStatefulWidget {
  const NewPurchasePage({super.key});
  @override
  ConsumerState<NewPurchasePage> createState() => _NewPurchasePageState();
}

class _NewPurchasePageState extends ConsumerState<NewPurchasePage> {
  final qty = <int, TextEditingController>{};
  final remarks = TextEditingController();
  Map<String, String> fieldErr = {};
  String err = '';
  bool busy = false;
  J? quote; // the server's figures for what is typed now
  Timer? _later;
  int _asked = 0;

  @override
  void dispose() {
    _later?.cancel();
    for (final c in qty.values) {
      c.dispose();
    }
    remarks.dispose();
    super.dispose();
  }

  List<({int pid, String ea})> _typed() => [
        for (final e in qty.entries)
          if ((int.tryParse(e.value.text) ?? 0) > 0) (pid: e.key, ea: '${int.parse(e.value.text)}')
      ];

  /// The figures are asked shortly after the typing stops.
  void _changed() {
    _later?.cancel();
    setState(() {
      quote = null;
      err = '';
    });
    final n = ++_asked;
    if (_typed().isEmpty) return;
    _later = Timer(const Duration(milliseconds: 300), () async {
      try {
        final q = await ref.read(distRepositoryProvider).quote(_typed());
        if (mounted && n == _asked) setState(() => quote = q);
      } catch (e) {
        if (mounted && n == _asked) setState(() => err = ErrorView.messageOf(e));
      }
    });
  }

  Future<void> _place() async {
    final items = _typed();
    setState(() => err = '');
    if (items.isEmpty) {
      setState(() => err = 'Enter the quantity of at least one product.');
      return;
    }
    setState(() => busy = true);
    J q;
    try {
      q = await ref.read(distRepositoryProvider).quote(items);
    } catch (e) {
      if (mounted) setState(() => err = ErrorView.messageOf(e));
      return;
    } finally {
      if (mounted) setState(() => busy = false);
    }
    if (!mounted) return;
    final lines = q.list('lines'), t = q.obj('totals');
    final two = lines.map((l) => l.s('brand')).toSet().length > 1;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Place this Purchase Order?'),
        content: SingleChildScrollView(
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('It is sent to Rohan Energy for approval. Please check the items and the total.'),
            if (two) const Padding(padding: EdgeInsets.only(top: 6), child: Text('HP DEF and TATA Motors are placed as two separate Purchase Orders.', style: TextStyle(fontWeight: FontWeight.w600))),
            const SizedBox(height: 8),
            for (final l in lines) Text('${l.s('item')}: ${fmtN(l.n('paid'))} EA${l.i('foc') > 0 ? ' + ${fmtN(l.i('foc'))} FOC = ${fmtN(l.n('ea'))} EA' : ''} · ${rupees(l.n('amount'))}'),
            const Divider(),
            Text('${fmtN(t.n('ea'))} EA · ${fmtN(t.n('litres'))} L · ${rupees(t.n('amount'))}', style: const TextStyle(fontWeight: FontWeight.w700)),
            if (remarks.text.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Remarks: “${remarks.text.trim()}”')),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(key: const Key('np-confirm'), onPressed: () => Navigator.pop(ctx, true), child: Text(two ? 'Yes, place both' : 'Yes, place Purchase Order')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    setState(() {
      busy = true;
      fieldErr = {};
    });
    try {
      final r = await ref.read(distRepositoryProvider).create(items, remarks.text.trim());
      ref.invalidate(poListProvider);
      for (final c in qty.values) {
        c.clear();
      }
      remarks.clear();
      quote = null;
      final first = r.obj('po').s('po_no');
      m.showSnackBar(SnackBar(content: Text(r.has('po2') ? 'Purchase Orders $first and ${r.obj('po2').s('po_no')} placed' : 'Purchase Order $first placed')));
      router.go('/home/dpo');
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          fieldErr = e.fields;
          err = e.message;
        });
      }
    } catch (e) {
      if (mounted) setState(() => err = ErrorView.messageOf(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(poMetaProvider);
    final m = a.value;
    if (m == null) return a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(poMetaProvider)) : const LoadingView();
    final prods = m.list('products');
    final noPrice = prods.where((p) => !p.has('rate_incl')).map((p) => p.s('name')).toList();
    final brands = m.obj('me').strings('brands');
    final hp = brands.isEmpty || brands.contains('hp'), tata = brands.contains('tata');
    final lines = {for (final l in quote?.list('lines') ?? const <J>[]) l.i('pid'): l};
    final t = quote?.obj('totals');
    return ListView(key: const Key('new-purchase'), padding: const EdgeInsets.fromLTRB(14, 8, 14, 32), children: [
      Note('Your Purchase Order is sent to Rohan Energy for approval.'
          '${hp ? ' HP DEF: once approved, upload the invoice, confirm the payment (UTR number) and upload the payment receipt.' : ''}'
          '${tata ? ' TATA Motors: once approved, upload the Proof of Delivery.' : ''}'
          '${hp && tata ? ' Both on one form are placed as two Purchase Orders.' : ''}'
          ' The units are added to your inventory when it is completed.'),
      if (noPrice.isNotEmpty) Note('The price of ${noPrice.join(', ')} has not been set yet, so it cannot be ordered. Please contact Rohan Energy.', color: kWarn),
      SectionCard(title: 'Create Purchase Order · ${poBrandNames(brands)}', sub: 'The Purchase Order number is generated on save. FOC (free of cost) comes on top of the quantity you order and is not billed.', children: [
        KV('Distributor', m.obj('me').s('label')),
        const KV('Order to', 'Rohan Energy'),
        const Divider(height: 24),
        for (final p in prods)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(p.s('name'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  Hint(p.has('rate_incl') ? '${rupees(p.n('rate_incl'))} per EA incl. GST' : 'Price not set'),
                  if (lines[p.i('pid')] case final l?)
                    Hint('${l.i('foc') > 0 ? '+ ${fmtN(l.i('foc'))} EA FOC = ${fmtN(l.n('ea'))} EA · ' : ''}${fmtN(l.n('litres'))} L · ${rupees(l.n('amount'))}', key: Key('np-line-${p.i('pid')}')),
                ]),
              ),
              SizedBox(
                width: 110,
                child: TextField(
                  key: Key('np-qty-${p.i('pid')}'),
                  controller: qty.putIfAbsent(p.i('pid'), TextEditingController.new),
                  enabled: p.has('rate_incl') && !busy,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  onChanged: (_) => _changed(),
                  decoration: InputDecoration(labelText: 'Qty (EA)', isDense: true, border: const OutlineInputBorder(), errorText: fieldErr['ea_${p.i('pid')}'], errorMaxLines: 3),
                ),
              ),
            ]),
          ),
        const Divider(),
        Text(t == null ? 'Total: —' : 'Total: ${fmtN(t.n('ea'))} EA${t.n('foc') > 0 ? ' (incl. ${fmtN(t.n('foc'))} FOC)' : ''} · ${fmtN(t.n('litres'))} L · ${rupees(t.n('amount'))}',
            key: const Key('np-total'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        TextField(controller: remarks, maxLength: 500, minLines: 1, maxLines: 3, decoration: const InputDecoration(labelText: 'Remarks (optional)', hintText: 'Delivery address, urgency, notes for Rohan Energy…', border: OutlineInputBorder())),
        ErrText(fieldErr['items'] ?? err),
        const SizedBox(height: 8),
        BusyButton(key: const Key('np-place'), label: 'Place Purchase Order →', busy: busy, onPressed: _place),
      ]),
    ]);
  }
}

class _DecideSheet extends StatefulWidget {
  const _DecideSheet({required this.po, required this.approve});
  final J po;
  final bool approve;
  @override
  State<_DecideSheet> createState() => _DecideSheetState();
}

class _DecideSheetState extends State<_DecideSheet> {
  final c = TextEditingController();
  String? err;

  @override
  void dispose() {
    c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.po, ok = widget.approve;
    return Padding(
      padding: EdgeInsets.fromLTRB(16, 4, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text('${ok ? 'Approve' : 'Reject'} Purchase Order ${p.s('po_no')}', style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Text('${p.s('dist')} · ${p.s('brand_name')}', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
          Hint('${fmtN(p.n('ea'))} EA · ${fmtN(p.n('litres'))} L · ${rupees(p.n('amount'))}'),
          const SizedBox(height: 14),
          TextField(
            key: const Key('po-comment'),
            controller: c,
            autofocus: !ok,
            maxLength: 500,
            maxLines: ok ? 2 : 3,
            decoration: InputDecoration(labelText: ok ? 'Comment (optional)' : 'Reason (required)', hintText: ok ? null : 'A comment for the Distributor…', errorText: err, errorMaxLines: 3, border: const OutlineInputBorder()),
          ),
          const SizedBox(height: 8),
          FilledButton(
            key: const Key('po-decide-ok'),
            style: FilledButton.styleFrom(backgroundColor: ok ? const Color(0xFF057A55) : kRed, minimumSize: const Size.fromHeight(46)),
            onPressed: () {
              final v = c.text.trim();
              if (!ok && v.isEmpty) {
                setState(() => err = 'Please enter a reason for rejecting this Purchase Order.');
                return;
              }
              Navigator.pop(context, v);
            },
            child: Text(ok ? 'Approve' : 'Reject'),
          ),
          const SizedBox(height: 4),
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        ]),
      ),
    );
  }
}
