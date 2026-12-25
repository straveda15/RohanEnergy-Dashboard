import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../files/file_actions.dart';
import '../files/file_source.dart';
import '../orders/application/new_order_controller.dart';
import '../orders/application/order_list_controller.dart';
import '../orders/data/order_models.dart';
import '../sap/sap_data.dart' show roName;
import 'admin_data.dart';
import 'admin_widgets.dart';

/// orders.js openBulk / bulkFile / renderBulkPreview / bulkCreate / renderBulkDone: one order per outlet (SAP code) and PO date from the bulk order sheet.
/// The server reads the sheet exactly as the web does, checks every row and creates the orders; a retry never creates them twice (client_ref).
class BulkScreen extends ConsumerStatefulWidget {
  const BulkScreen({super.key});
  @override
  ConsumerState<BulkScreen> createState() => _BulkScreenState();
}

class _BulkScreenState extends ConsumerState<BulkScreen> {
  String? file, error, message;
  J? preview, done;
  bool busy = false, uncertain = false;
  String clientRef = newClientRef();

  AdminRepository get _repo => ref.read(adminRepositoryProvider);

  Future<void> _choose() async {
    final f = await ref.read(fileSourceProvider).document(['xlsx', 'xls', 'csv']);
    if (f == null || !mounted) return;
    setState(() {
      busy = true;
      error = null;
      message = null;
      preview = null;
      done = null;
      file = f.name;
    });
    try {
      final j = await _repo.bulkPreview(f.name, f.bytes);
      if (mounted) {
        setState(() {
          busy = false;
          preview = j;
          clientRef = newClientRef();
          uncertain = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.message;
        });
      }
    }
  }

  Future<void> _create(String mode) async {
    setState(() {
      busy = true;
      message = null;
    });
    try {
      final j = await _repo.bulkCreate((preview!['rows'] as List?) ?? const [], mode, clientRef);
      ref.invalidate(orderListProvider);
      ref.invalidate(ordersMetaProvider);
      ref.invalidate(myDraftsProvider);
      if (mounted) {
        setState(() {
          busy = false;
          done = j;
          preview = null;
          uncertain = false;
        });
      }
    } on ApiException catch (e) {
      final net = e.kind == ApiErrorKind.network || e.kind == ApiErrorKind.timeout;
      if (mounted) {
        setState(() {
          busy = false;
          uncertain = net;
          message = net ? 'We could not confirm that the orders were created (${e.message}) Press the button again: they will not be created twice.' : e.message;
        });
      }
    }
  }

  Future<void> _template() async {
    final m = ScaffoldMessenger.of(context);
    try {
      final d = await _repo.bulkTemplate();
      if (mounted) await showFileReady(context, ref, d);
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final meta = ref.watch(ordersMetaProvider).value;
    final kind = meta?.me.kind ?? '';
    final hp = kind == 'hpcl' || (meta?.me.hsuper ?? false); // HPCL (also its Super Admin): no drafts, placed at once
    final ordersPage = kind == 'rohan' ? 'myorders' : 'allorders';
    return Scaffold(
      appBar: AppBar(
        title: Text(
          done != null
              ? 'Bulk order — done'
              : preview != null
              ? 'Bulk order — preview'
              : 'Bulk order',
        ),
      ),
      body: busy && preview == null && done == null
          ? const LoadingView(label: 'Reading the sheet…')
          : ListView(
              key: const Key('bulk-list'),
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [if (done != null) ..._done(done!, ordersPage) else if (preview != null) ..._preview(preview!, hp) else ..._start(kind, meta?.me)],
            ),
    );
  }

  List<Widget> _start(String kind, MetaMe? me) => [
    const Note('Upload the bulk order Excel sheet. One order is created for each outlet (SAP code) and PO date. You will see a preview before anything is created.'),
    const SizedBox(height: 12),
    FilledButton.icon(key: const Key('bulk-choose'), onPressed: busy ? null : _choose, icon: const Icon(Icons.upload_file), label: const Text('Choose the Excel file')),
    if (error != null) Note(error!, color: kErr, key: const Key('bulk-error')),
    SectionCard(
      title: 'How the sheet is read',
      children: [
        for (final t in [
          kind == 'admin' && !(me?.hsuper ?? false) ? 'The PO Date can be today or an earlier date.' : 'The PO Date must be today, as on New Order.',
          'Columns used: PO Date, ORDER Qty, Brand (TATA HP or HP DEF / HPCL; add 5L for the 5 L cans) and SAP_CODE; NAME and Pack Size are checked if present. Rate, amount, zone, RO and the other columns are ignored — the outlet details come from the SAP code.',
          'ORDER Qty is what is billed: cans for the 20 L products, cartons of 4 cans for the 5 L (5 → 20 EA, no FOC). On the 20 L the FOC is added on top (54 + 3 FOC → 57 EA, 1,140 L). The FOC always comes from the FOC page\'s list for the ORDER Qty (a different FOC Qty in the sheet is not used); the Sales Order and Tax Invoice list the FOC as a free line.',
          'The downloaded sheet format fills in the outlet details, FOC, rate and amount by itself, and lists the outlets you may order for. Download it again when outlets, prices or FOC change.',
          if (kind == 'hpcl' || (me?.hsuper ?? false)) 'Orders placed by Bulk upload are submitted straight away for approval (no drafts). An order below the minimum quantity, or for a product whose price Rohan Energy has not set, is not placed and its rows are listed.',
          kind == 'admin'
              ? '${(me?.ast ?? const []).isNotEmpty ? 'Only outlets of your states (${me!.ast.join(', ')}) are accepted.' : 'Outlets of every zone are accepted.'} Rows with a problem are listed and skipped.'
              : 'Only outlets of your zone${(me?.zones ?? const []).isEmpty ? '' : ' (${me!.zones.join(', ')})'}${(me?.ros ?? const []).isNotEmpty ? ' and your regions (${me!.ros.map(roName).join(', ')})' : ''} are accepted. Rows with a problem are listed and skipped.',
        ])
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('•  '),
                Expanded(child: Text(t, style: const TextStyle(fontSize: 13))),
              ],
            ),
          ),
        const SizedBox(height: 10),
        Align(
          alignment: Alignment.centerLeft,
          child: OutlinedButton.icon(key: const Key('bulk-template'), onPressed: _template, icon: const Icon(Icons.download), label: const Text('Download the sheet format')),
        ),
      ],
    ),
  ];

  Widget _orderCard(J o, {bool done = false, String mode = ''}) => Card(
    key: Key('bulk-order-${o.s('sap_code')}-${o.s('date')}'),
    margin: const EdgeInsets.only(top: 8),
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (done) Text(o.s('ref'), style: const TextStyle(fontWeight: FontWeight.w700)),
          Text(o.s('outlet'), style: const TextStyle(fontWeight: FontWeight.w600)),
          Hint('${o.s('sap_code')} · PO date ${fmtDayMonth(o.s('date'))}${done ? '' : ' · row ${o.strings('rows').join(', ')}'}'),
          for (final t in o.strings('items_text')) Text(t, style: const TextStyle(fontSize: 13)),
          Hint('${o.s('qty_text')} EA · ${o.s('vol_text')} litres'),
          if (!done)
            for (final n in o.list('notes_text')) Hint(n.s('text'), color: n.b('warn') ? const Color(0xFFB45309) : null),
          if (done)
            Hint(switch (o.s('status')) {
              'pending' => 'Pending approval',
              'draft' => 'Draft',
              final s => s,
            }, color: o.s('status') == 'pending' ? kGreen : null),
          if (done && o.b('below_min') && o.s('status') == 'draft' && mode == 'submit') Hint(o.s('min_msg'), color: kRed),
        ],
      ),
    ),
  );

  Widget _errors(J j) {
    final e = j.list('errors');
    if (e.isEmpty) return const SizedBox.shrink();
    return SectionCard(
      key: const Key('bulk-problems'),
      title: '${e.length} row${e.length > 1 ? 's' : ''} not created',
      children: [
        for (final x in e)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text('Row ${x.s('row')} · ${x.s('sap_code')}${x.s('name').isNotEmpty ? ' · ${x.s('name')}' : ''}\n${x.s('error')}', style: const TextStyle(fontSize: 13, color: kRed)),
          ),
      ],
    );
  }

  List<Widget> _preview(J j, bool hp) {
    final hsuper = ref.read(ordersMetaProvider).value?.me.hsuper ?? false;
    final os = j.list('orders');
    final sum = j.obj('sum');
    final small = sum.i('small');
    final rows = (j['rows'] as List?)?.length ?? 0;
    return [
      Hint('$file · $rows row${rows > 1 ? 's' : ''} read. Nothing has been created yet.'),
      Card(
        key: const Key('bulk-summary'),
        color: kGrey,
        margin: const EdgeInsets.only(top: 8),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Wrap(
            spacing: 18,
            runSpacing: 8,
            children: [
              for (final (v, l) in [
                ('${os.length}', 'order${os.length == 1 ? '' : 's'} ready'),
                (sum.s('ea'), 'EA'),
                (sum.s('vol'), 'litres'),
                ('${j.list('errors').length}', 'row${j.list('errors').length == 1 ? '' : 's'} with problems'),
              ])
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(v, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                    Text(l, style: const TextStyle(fontSize: 12)),
                  ],
                ),
            ],
          ),
        ),
      ),
      if (os.isEmpty) const Note('No order can be created from this sheet.', color: kWarn),
      for (final o in os) _orderCard(o),
      _errors(j),
      if (small > 0 && !hp)
        Note('$small order${small > 1 ? 's are' : ' is'} below the minimum quantity: “Create & submit” will keep ${small > 1 ? 'them' : 'it'} as draft${small > 1 ? 's' : ''}.', color: kWarn),
      if (hp && os.isNotEmpty) Note('These orders are placed at once and sent ${hsuper ? 'for approval' : 'to the Super Admin for confirmation'}. An order placed by HPCL cannot be edited afterwards.'),
      if (message != null) Note(message!, color: kErr, key: const Key('bulk-message')),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          if (!hp) OutlinedButton(key: const Key('bulk-drafts'), onPressed: busy || os.isEmpty ? null : () => _create('draft'), child: Text('Create ${os.length} as drafts')),
          FilledButton(
            key: const Key('bulk-submit'),
            onPressed: busy || os.isEmpty ? null : () => _create('submit'),
            child: Text(
              busy
                  ? 'Creating…'
                  : hp
                  ? 'Place ${os.length} order${os.length == 1 ? '' : 's'} & send ${hsuper ? 'for approval' : 'to Super Admin'}'
                  : 'Create ${os.length} & submit for approval',
            ),
          ),
          TextButton(onPressed: busy || uncertain ? null : _choose, child: const Text('Choose another file')),
        ],
      ),
    ];
  }

  List<Widget> _done(J j, String ordersPage) {
    final made = j.list('orders').where((o) => o.has('id')).toList();
    final pend = made.where((o) => o.s('status') == 'pending').length;
    final drafts = made.length - pend;
    return [
      Text('${made.length} order${made.length == 1 ? '' : 's'} created', key: const Key('bulk-done-title'), style: Theme.of(context).textTheme.titleMedium),
      Hint(
        [
          if (pend > 0) '$pend sent for approval',
          if (drafts > 0) '$drafts saved as draft${drafts > 1 ? 's' : ''} (open them from ${ordersPage == 'myorders' ? 'My Orders' : 'All Orders'} to edit or submit)',
        ].join(' · '),
      ),
      for (final o in made) _orderCard(o, done: true, mode: j.s('mode')),
      _errors(j),
      if (j.list('errors').isNotEmpty)
        Note(
          'Fix these rows in the sheet and upload them again — rows that were created are already in ${ordersPage == 'myorders' ? 'My Orders' : 'All Orders'}, so do not upload those twice.',
          color: kWarn,
        ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          OutlinedButton(
            key: const Key('bulk-again'),
            onPressed: () => setState(() {
              done = null;
              preview = null;
              file = null;
              error = null;
            }),
            child: const Text('Upload another file'),
          ),
          FilledButton(key: const Key('bulk-go'), onPressed: () => context.go('/home/$ordersPage'), child: Text(ordersPage == 'myorders' ? 'Go to My Orders' : 'Go to All Orders')),
        ],
      ),
    ];
  }
}
