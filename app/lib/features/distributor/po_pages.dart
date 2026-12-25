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
import '../files/files_section.dart';
import '../orders/data/order_models.dart' show FileRule;
import 'distributor_data.dart';

Color _pillColor(String s) => switch (s) {
      'completed' => const Color(0xFF047857),
      'rejected' => const Color(0xFFC81E1E),
      'pending' => const Color(0xFFB45309),
      _ => const Color(0xFF1D4ED8),
    };

class PoPill extends StatelessWidget {
  const PoPill(this.status, {super.key, required this.admin});
  final String status;
  final bool admin;
  @override
  Widget build(BuildContext context) {
    final c = _pillColor(status);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: c.withValues(alpha: .12), borderRadius: BorderRadius.circular(20)),
      child: Text(poStatusLabel(status, admin: admin), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: c, fontSize: 12, fontWeight: FontWeight.w600)),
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
              onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PoDetailPage(id: p.i('id'), admin: widget.admin))),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text(p.s('po_no'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    const SizedBox(width: 8),
                    Text(fmtDate(p.s('created_at')), style: const TextStyle(fontSize: 12.5, color: Color(0xFF6B7280))),
                    const SizedBox(width: 8),
                    Flexible(child: Align(alignment: Alignment.centerRight, child: PoPill(p.s('status'), admin: widget.admin))),
                  ]),
                  if (widget.admin) Padding(padding: const EdgeInsets.only(top: 4), child: Text('${p.s('dist')} · ${p.s('dist_user')}', style: const TextStyle(fontWeight: FontWeight.w600))),
                  Padding(padding: const EdgeInsets.only(top: 4), child: Text(poItemsText(p), style: const TextStyle(fontSize: 13))),
                  Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text('${fmtN(p.n('ea'))} EA · ${fmtN(p.n('litres'))} L · ${rupees(p.n('amount'))}', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                  ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}

String _size(int b) => b >= 1048576 ? '${(b / 1048576).toStringAsFixed(1)} MB' : '${fmtN((b / 1024).ceil().clamp(1, 1 << 30))} KB';

const _evLabels = {
  'placed': 'Purchase Order placed',
  'approved': 'Approved',
  'rejected': 'Rejected',
  'invoice': 'Invoice uploaded',
  'pod': 'Invoice uploaded',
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
  final rates = <String, TextEditingController>{};
  final comment = TextEditingController();
  String? commentErr;
  bool busy = false;

  @override
  void dispose() {
    for (final c in rates.values) {
      c.dispose();
    }
    comment.dispose();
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

  Future<void> _decide(J p, bool approve) async {
    if (!approve && comment.text.trim().isEmpty) {
      setState(() => commentErr = 'Write the reason for rejecting.');
      return;
    }
    setState(() => commentErr = null);
    final m = ScaffoldMessenger.of(context);
    await _run(() async {
      await ref.read(distRepositoryProvider).decide(p.i('id'), approve: approve, comment: comment.text.trim(), rates: {for (final e in rates.entries) e.key: e.value.text.trim()});
      m.showSnackBar(SnackBar(content: Text(approve ? 'Purchase Order approved' : 'Purchase Order rejected')));
    });
  }

  Future<void> _open(J p, String kind) async {
    await _run(() async {
      final d = await ref.read(distRepositoryProvider).download(p.i('id'), kind);
      await ref.read(openFileProvider)(d.name, d.bytes);
    });
  }

  Future<void> _upload(J p, String kind, FileRule rule) async {
    final what = kind == 'payment' ? 'payment receipt' : 'invoice';
    final ready = await pickAndPrepare(context, ref, kind, rule);
    if (ready == null || !mounted) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Upload $what'),
        content: Text('${ready.name} · ${_size(ready.bytes.length)}${ready.note != null ? '\n\n${ready.note}' : ''}'
            '${kind == 'payment' ? '\n\nThe Purchase Order is completed with it and the units are added to your inventory.' : ''}'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(key: const Key('po-upload-ok'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Upload')),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    final progress = ValueNotifier<double>(0);
    final nav = Navigator.of(context, rootNavigator: true);
    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => PopScope(
        canPop: false,
        child: AlertDialog(title: const Text('Uploading…'), content: ValueListenableBuilder<double>(valueListenable: progress, builder: (_, v, _) => LinearProgressIndicator(value: v > 0 ? v : null))),
      ),
    );
    try {
      await ref.read(distRepositoryProvider).upload(p.i('id'), kind, ready.name, ready.bytes, onProgress: (s, t) => progress.value = t > 0 ? s / t : 0);
      m.showSnackBar(SnackBar(content: Text(kind == 'payment' ? 'Payment receipt uploaded: Purchase Order completed' : 'Invoice uploaded')));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
    } finally {
      nav.pop();
      progress.dispose();
      _reload();
    }
  }

  Future<void> _pay(J p) async {
    final utr = TextEditingController();
    String? err;
    final done = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, set) => AlertDialog(
          title: const Text('Confirm payment'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Enter the UTR id or transaction id of the payment. It is recorded in the Purchase Order history.'),
            const SizedBox(height: 10),
            Text('Total amount', style: Theme.of(ctx).textTheme.bodySmall),
            Text(rupees(p.n('amount')), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            TextField(
              key: const Key('po-utr'),
              controller: utr,
              maxLength: 40,
              autocorrect: false,
              textCapitalization: TextCapitalization.characters,
              decoration: InputDecoration(labelText: 'UTR id or transaction id (required)', errorText: err, border: const OutlineInputBorder()),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(
              key: const Key('po-pay-ok'),
              onPressed: () async {
                if (utr.text.trim().isEmpty) {
                  set(() => err = 'Enter the UTR id or transaction id.');
                  return;
                }
                try {
                  await ref.read(distRepositoryProvider).pay(p.i('id'), utr.text.trim());
                  if (ctx.mounted) Navigator.pop(ctx, true);
                } catch (e) {
                  set(() => err = ErrorView.messageOf(e));
                }
              },
              child: const Text('✓ Confirm payment'),
            ),
          ],
        ),
      ),
    );
    utr.dispose();
    _reload();
    if (done == true && mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Payment confirmed: now upload the payment receipt')));
  }

  Widget _file(J p, String kind) {
    if (!p.obj('files').has(kind)) return const SizedBox.shrink();
    final f = p.obj('files').obj(kind);
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        const Icon(Icons.attach_file, size: 16),
        Expanded(child: Text('${f.s('name')} · ${_size(f.i('size'))}', style: const TextStyle(fontSize: 13))),
        TextButton(key: Key('po-open-$kind'), onPressed: busy ? null : () => _open(p, kind == 'pod' ? 'invoice' : 'payment'), child: const Text('Open')),
      ]),
    );
  }

  Widget _uploadBox(J p, String kind, bool replace, FileRule rule) {
    final lbl = kind == 'pod' ? 'invoice' : 'payment receipt';
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Hint('${replace ? 'Wrong file? Upload the correct $lbl: it replaces this one until the payment is confirmed.' : 'Upload the $lbl'} (PDF, Word, Excel, CSV or an image, max ${_size(rule.maxBytes)}).'
          '${kind == 'payment' ? ' The Purchase Order is completed with it and the units are added to your inventory.' : ''}'),
      Padding(
        padding: const EdgeInsets.only(top: 6),
        child: FilledButton.icon(
          key: Key('po-upload-$kind'),
          onPressed: busy ? null : () => _upload(p, kind == 'pod' ? 'invoice' : 'payment', rule),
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
    final meta = ref.watch(poMetaProvider).value;
    final p = list.value?.list('pos').where((x) => x.i('id') == widget.id).firstOrNull;
    final types = meta?.obj('receipt').strings('types') ?? const <String>[];
    final max = meta?.obj('receipt').i('max_bytes') ?? 0;
    final rule = FileRule(maxBytes: max > 0 ? max : 10485760, types: types.isEmpty ? const ['pdf', 'xls', 'xlsx', 'doc', 'docx', 'csv', 'jpg', 'jpeg', 'png'] : types);
    return Scaffold(
      appBar: AppBar(title: Text(p == null ? 'Purchase Order' : 'Purchase Order ${p.s('po_no')}')),
      body: p == null
          ? (list.hasError ? ErrorView(message: ErrorView.messageOf(list.error!), onRetry: _reload) : (list.isLoading ? const LoadingView() : const EmptyView(message: 'This Purchase Order was not found.')))
          : _body(context, p, rule),
    );
  }

  Widget _body(BuildContext context, J p, FileRule rule) {
    final adm = widget.admin, st = p.s('status');
    final canRate = adm && st == 'pending';
    final items = p.list('items');
    if (canRate) {
      for (final i in items) {
        rates.putIfAbsent('${i.i('pid')}', () => TextEditingController(text: i.s('rate_incl')));
      }
    }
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
        if ((a == 'invoice' || a == 'pod') && i == lastInv) ...[_file(p, 'pod'), if (!adm && st == 'pod') ...[const SizedBox(height: 6), _uploadBox(p, 'pod', true, rule)]],
        if ((a == 'invoice' || a == 'pod') && i != lastInv) Hint('${e.s('note')} (replaced by a newer invoice)'),
        if (a == 'receipt') _file(p, 'payment'),
        if (a == 'payment') Text('UTR / transaction id ${p.s('utr')} · ${fmtDate(p.s('pay_date'))} · amount paid ${rupees(p.nn('pay_amount'))}', style: const TextStyle(fontSize: 13)),
        if (e.s('note').isNotEmpty && !const {'invoice', 'pod', 'receipt', 'payment'}.contains(a)) Text(e.s('note'), style: const TextStyle(fontSize: 13)),
      ]);
      timeline.add(_step(_evLabels[a] ?? a,
          color: bad ? const Color(0xFFC81E1E) : (isLast && st == 'pending' ? const Color(0xFFB45309) : const Color(0xFF047857)),
          icon: bad ? Icons.cancel : (isLast && st == 'pending' ? Icons.schedule : Icons.check_circle),
          body: body));
    }
    final up = <(String, Widget?)>[];
    if (st == 'pending') up.add(('Approved / Rejected by Rohan Energy', null));
    if (st == 'pending' || st == 'approved') up.add(('Invoice (uploaded by the Distributor)', st == 'approved' ? (adm ? const Hint('Waiting for the Distributor to upload the invoice.') : _uploadBox(p, 'pod', false, rule)) : null));
    if (st == 'pending' || st == 'approved' || st == 'pod') {
      up.add((
        'Confirm payment',
        st == 'pod'
            ? (adm
                ? const Hint('Waiting for the Distributor to confirm the payment.')
                : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Hint('Confirm the payment you made to Rohan Energy with its UTR / transaction id.'),
                    Padding(padding: const EdgeInsets.only(top: 6), child: FilledButton.icon(key: const Key('po-pay'), onPressed: busy ? null : () => _pay(p), icon: const Icon(Icons.check, size: 18), label: const Text('Confirm payment'))),
                  ]))
            : null
      ));
    }
    if (st != 'completed' && st != 'rejected') up.add(('Payment receipt', st == 'paid' ? (adm ? const Hint('Waiting for the Distributor to upload the payment receipt.') : _uploadBox(p, 'payment', false, rule)) : null));
    if (st != 'completed' && st != 'rejected') up.add(('Completed: units added to the Distributor inventory', null));
    for (final u in up) {
      timeline.add(_step(u.$1, body: u.$2));
    }

    return ListView(key: const Key('po-detail'), padding: const EdgeInsets.fromLTRB(12, 8, 12, 32), children: [
      Row(children: [Expanded(child: Text(p.s('po_no'), style: Theme.of(context).textTheme.titleLarge)), PoPill(st, admin: adm)]),
      SectionCard(title: 'Purchase Order details', sub: '${adm ? 'Placed by the Distributor ${p.s('dist')}.' : 'Placed by you.'} It is decided by Rohan Energy.', children: [
        if (st == 'rejected') Note('Rejected by ${p.s('decided_by').isEmpty ? 'Rohan Energy' : p.s('decided_by')}${p.s('review_comment').isEmpty ? '' : ': “${p.s('review_comment')}”'}', color: kErr),
        if (st == 'pending')
          Note('This Purchase Order is waiting for approval by Rohan Energy. ${adm ? 'Approving it uses up the stock of these items; the rate (incl. GST per EA) can be changed before approving.' : 'When it is approved you upload the invoice, confirm the payment (UTR number) and upload the payment receipt.'}'),
        KV('PO date', fmtDate(p.s('created_at'))),
        KV('Distributor', p.s('dist')),
        const KV('Order to', 'Rohan Energy'),
        KV('Total quantity', '${fmtN(p.n('ea'))} EA · ${fmtN(p.n('litres'))} L'),
        KV('Total amount', '${rupees(p.n('amount'))} incl. GST', bold: true),
        KV(st == 'rejected' ? 'Rejected by' : 'Approved by', p.s('decided_by').isEmpty ? '—' : '${p.s('decided_by')}${p.s('decided_at').isEmpty ? '' : ' · ${fmtDateTime(p.s('decided_at'))}'}'),
        if (p.s('utr').isNotEmpty) KV('Payment', 'UTR ${p.s('utr')} · ${fmtDate(p.s('pay_date'))} · ${rupees(p.nn('pay_amount'))}'),
        const Divider(height: 24),
        for (final i in items)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(i.s('item'), style: const TextStyle(fontWeight: FontWeight.w600)),
              if (canRate)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Row(children: [
                    Expanded(child: Text('${fmtN(i.n('ea'))} EA · ${fmtN(i.n('litres'))} L', style: const TextStyle(fontSize: 13))),
                    SizedBox(
                      width: 150,
                      child: TextField(
                        key: Key('po-rate-${i.i('pid')}'),
                        controller: rates['${i.i('pid')}'],
                        keyboardType: const TextInputType.numberWithOptions(decimal: true),
                        inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                        decoration: const InputDecoration(labelText: 'Rate incl. GST / EA', isDense: true, border: OutlineInputBorder()),
                      ),
                    ),
                  ]),
                )
              else
                Text('${fmtN(i.n('ea'))} EA · ${fmtN(i.n('litres'))} L · ${rupees(i.n('rate_incl'))} per EA · ${rupees(i.n('amount'))}', style: const TextStyle(fontSize: 13)),
            ]),
          ),
        if (p.s('remarks').isNotEmpty) ...[const SizedBox(height: 10), const Text('Remarks', style: TextStyle(color: Color(0xFF6B7280), fontSize: 13)), Text('“${p.s('remarks')}”')],
        if (canRate) ...[
          const SizedBox(height: 14),
          TextField(
            key: const Key('po-comment'),
            controller: comment,
            maxLength: 500,
            minLines: 1,
            maxLines: 3,
            decoration: InputDecoration(labelText: 'Your comment (optional when approving, required when rejecting)', errorText: commentErr, border: const OutlineInputBorder()),
          ),
          Row(children: [
            Expanded(child: OutlinedButton(key: const Key('po-reject'), style: OutlinedButton.styleFrom(foregroundColor: kRed), onPressed: busy ? null : () => _decide(p, false), child: const Text('✕ Reject'))),
            const SizedBox(width: 10),
            Expanded(child: FilledButton(key: const Key('po-approve'), onPressed: busy ? null : () => _decide(p, true), child: const Text('✓ Approve'))),
          ]),
        ],
      ]),
      SectionCard(title: 'Status history', sub: 'Every step is recorded with user and time. Greyed steps are still to come.', children: timeline),
    ]);
  }
}

/// New Purchase (distributor.js newPage): the quantity of each HP DEF product; the server prices it and the Purchase Order goes to Rohan Energy.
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

  @override
  void dispose() {
    for (final c in qty.values) {
      c.dispose();
    }
    remarks.dispose();
    super.dispose();
  }

  int _n(int pid) => int.tryParse(qty[pid]?.text ?? '') ?? 0;

  Future<void> _place(List<J> prods) async {
    final lines = [
      for (final p in prods)
        if (_n(p.i('pid')) > 0) p
    ];
    setState(() => err = '');
    if (lines.isEmpty) {
      setState(() => err = 'Enter the quantity of at least one product.');
      return;
    }
    num ea = 0, l = 0, amt = 0;
    for (final p in lines) {
      final n = _n(p.i('pid'));
      ea += n;
      l += n * p.n('litres');
      amt += n * p.n('rate_incl');
    }
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Place this Purchase Order?'),
        content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('It is sent to Rohan Energy for approval. Please check the items and the total.'),
          const SizedBox(height: 8),
          for (final p in lines) Text('${p.s('name')} × ${fmtN(_n(p.i('pid')))} = ${rupees(_n(p.i('pid')) * p.n('rate_incl'))}'),
          const Divider(),
          Text('${fmtN(ea)} EA · ${fmtN(l)} L · ${rupees(amt)}', style: const TextStyle(fontWeight: FontWeight.w700)),
          if (remarks.text.trim().isNotEmpty) Padding(padding: const EdgeInsets.only(top: 6), child: Text('Remarks: “${remarks.text.trim()}”')),
        ]),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          FilledButton(key: const Key('np-confirm'), onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, place Purchase Order')),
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
      final po = await ref.read(distRepositoryProvider).create([for (final p in lines) (pid: p.i('pid'), ea: '${_n(p.i('pid'))}')], remarks.text.trim());
      ref.invalidate(poListProvider);
      for (final c in qty.values) {
        c.clear();
      }
      remarks.clear();
      m.showSnackBar(SnackBar(content: Text('Purchase Order ${po.s('po_no')} placed')));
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
    num ea = 0, l = 0, amt = 0;
    for (final p in prods) {
      final n = _n(p.i('pid'));
      ea += n;
      l += n * p.n('litres');
      amt += n * p.n('rate_incl');
    }
    return ListView(key: const Key('new-purchase'), padding: const EdgeInsets.fromLTRB(14, 8, 14, 32), children: [
      const Note('Your Purchase Order is sent to Rohan Energy for approval. Once approved, you upload the invoice, confirm the payment (UTR number) and upload the payment receipt. The units are added to your inventory when the whole flow is completed.'),
      if (noPrice.isNotEmpty) Note('The price of ${noPrice.join(', ')} has not been set yet, so it cannot be ordered. Please contact Rohan Energy.', color: kWarn),
      SectionCard(title: 'Create Purchase Order · HP DEF', sub: 'The Purchase Order number is generated on save.', children: [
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
                  if (_n(p.i('pid')) > 0) Hint('${fmtN(_n(p.i('pid')) * p.n('litres'))} L · ${rupees(_n(p.i('pid')) * p.n('rate_incl'))}'),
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
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: 'Qty (EA)', isDense: true, border: const OutlineInputBorder(), errorText: fieldErr['ea_${p.i('pid')}'], errorMaxLines: 3),
                ),
              ),
            ]),
          ),
        const Divider(),
        Text('Total: ${fmtN(ea)} EA · ${fmtN(l)} L · ${rupees(amt)}', key: const Key('np-total'), style: const TextStyle(fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        TextField(controller: remarks, maxLength: 500, minLines: 1, maxLines: 3, decoration: const InputDecoration(labelText: 'Remarks (optional)', hintText: 'Delivery address, urgency, notes for Rohan Energy…', border: OutlineInputBorder())),
        ErrText(fieldErr['items'] ?? err),
        const SizedBox(height: 8),
        BusyButton(key: const Key('np-place'), label: 'Place Purchase Order →', busy: busy, onPressed: () => _place(prods)),
      ]),
    ]);
  }
}
