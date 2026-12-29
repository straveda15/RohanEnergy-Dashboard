import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../admin/admin_widgets.dart';
import 'distributor_data.dart';

/// One product of the Purchase Order being edited.
class _Line {
  _Line({required this.pid, required this.item, required this.hasFoc, String ea = '', String foc = '', String rate = '', String gst = ''})
      : ea0 = ea,
        foc0 = foc,
        eaBox = TextEditingController(text: ea),
        focBox = TextEditingController(text: foc),
        rateBox = TextEditingController(text: rate),
        gstBox = TextEditingController(text: gst);
  final int pid;
  final String item, ea0, foc0;
  final bool hasFoc;
  final TextEditingController eaBox, focBox, rateBox, gstBox;
  bool typed = false; // the FOC was typed: it stays; otherwise it follows the FOC list when the quantity changes

  ({int pid, String ea, String foc, String rate, String gst}) get send {
    final ea = eaBox.text.trim();
    return (pid: pid, ea: ea, foc: typed ? focBox.text.trim() : (ea == ea0 ? foc0 : ''), rate: rateBox.text.trim(), gst: gstBox.text.trim());
  }

  void dispose() {
    eaBox.dispose();
    focBox.dispose();
    rateBox.dispose();
    gstBox.dispose();
  }
}

/// Edit order & rates (distributor.js openEdit), like correcting a normal order: the items, quantity, FOC, final rate and GST % of a pending Purchase Order.
/// Every figure shown is the server's (po_edit with preview).
class PoEditPage extends ConsumerStatefulWidget {
  const PoEditPage({super.key, required this.po});
  final J po;
  @override
  ConsumerState<PoEditPage> createState() => _PoEditPageState();
}

class _PoEditPageState extends ConsumerState<PoEditPage> {
  late final List<_Line> rows = [
    for (final i in widget.po.list('items'))
      _Line(pid: i.i('pid'), item: i.s('item'), hasFoc: i.b('has_foc'), ea: '${i.i('paid')}', foc: '${i.i('foc')}', rate: i.s('rate_incl'), gst: i.s('gst'))
  ];
  final _removed = <_Line>[];
  J? figures;
  Map<String, String> fieldErr = {};
  String err = '';
  bool busy = false;
  Timer? _later;
  int _asked = 0;

  int get id => widget.po.i('id');

  @override
  void initState() {
    super.initState();
    _changed();
  }

  @override
  void dispose() {
    _later?.cancel();
    for (final r in [...rows, ..._removed]) {
      r.dispose();
    }
    super.dispose();
  }

  /// The figures are asked shortly after the typing stops.
  void _changed() {
    _later?.cancel();
    setState(() => figures = null);
    final n = ++_asked;
    if (rows.any((r) => r.eaBox.text.trim().isEmpty)) return;
    _later = Timer(const Duration(milliseconds: 300), () async {
      try {
        final f = await ref.read(distRepositoryProvider).edit(id, [for (final r in rows) r.send], preview: true);
        if (!mounted || n != _asked) return;
        setState(() {
          figures = f;
          fieldErr = {};
          err = '';
          for (final l in f.list('lines')) {
            final r = rows.where((x) => x.pid == l.i('pid')).firstOrNull;
            if (r != null && !r.typed && r.hasFoc) r.focBox.text = '${l.i('foc')}';
          }
        });
      } catch (e) {
        if (mounted && n == _asked) _failed(e);
      }
    });
  }

  void _failed(Object e) => setState(() {
        fieldErr = e is ApiException ? e.fields : {};
        err = ErrorView.messageOf(e);
      });

  Future<void> _save() async {
    setState(() {
      busy = true;
      err = '';
    });
    final m = ScaffoldMessenger.of(context);
    final nav = Navigator.of(context);
    try {
      await ref.read(distRepositoryProvider).edit(id, [for (final r in rows) r.send]);
      ref.invalidate(poListProvider);
      m.showSnackBar(const SnackBar(content: Text('Purchase Order updated')));
      nav.pop();
    } catch (e) {
      if (mounted) _failed(e);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Widget _box(Key key, TextEditingController c, String label, {bool money = false, String? error, VoidCallback? onTyped}) => TextField(
        key: key,
        controller: c,
        keyboardType: money ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.number,
        inputFormatters: [money ? FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')) : FilteringTextInputFormatter.digitsOnly],
        onChanged: (_) {
          onTyped?.call();
          _changed();
        },
        decoration: InputDecoration(labelText: label, errorText: error, errorMaxLines: 3, isDense: true, border: const OutlineInputBorder()),
      );

  @override
  Widget build(BuildContext context) {
    final brand = widget.po.s('brand');
    final products = ref.watch(poMetaProvider).value?.list('products') ?? const <J>[];
    final rest = [for (final p in products) if (p.s('brand') == brand && !rows.any((r) => r.pid == p.i('pid'))) p];
    final lines = {for (final l in figures?.list('lines') ?? const <J>[]) l.i('pid'): l};
    final t = figures?.obj('totals');
    return Scaffold(
      appBar: AppBar(title: Text('Edit ${widget.po.s('po_no')}')),
      body: ListView(key: const Key('po-edit-page'), padding: const EdgeInsets.fromLTRB(14, 8, 14, 32), children: [
        SectionCard(title: widget.po.s('dist'), sub: widget.po.s('brand_name'), children: [
          for (final r in rows)
            Padding(
              key: ValueKey(r.pid),
              padding: const EdgeInsets.only(bottom: 14),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Expanded(child: Text(r.item, style: const TextStyle(fontWeight: FontWeight.w600))),
                  if (rows.length > 1)
                    IconButton(
                      key: Key('pe-rm-${r.pid}'),
                      tooltip: 'Remove',
                      icon: const Icon(Icons.delete_outline, size: 20, color: kRed),
                      onPressed: busy
                          ? null
                          : () {
                              rows.remove(r);
                              _removed.add(r);
                              _changed();
                            },
                    ),
                ]),
                const SizedBox(height: 6),
                _box(Key('pe-ea-${r.pid}'), r.eaBox, 'Quantity (EA)', error: fieldErr['ea_${r.pid}']),
                const SizedBox(height: 10),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (r.hasFoc) ...[SizedBox(width: 78, child: _box(Key('pe-foc-${r.pid}'), r.focBox, 'FOC (EA)', error: fieldErr['foc_${r.pid}'], onTyped: () => r.typed = true)), const SizedBox(width: 8)],
                  Expanded(child: _box(Key('pe-rate-${r.pid}'), r.rateBox, 'Final rate (incl. GST)', money: true, error: fieldErr['rate_${r.pid}'])),
                  const SizedBox(width: 8),
                  SizedBox(width: 68, child: _box(Key('pe-gst-${r.pid}'), r.gstBox, 'GST %', money: true, error: fieldErr['gst_${r.pid}'])),
                ]),
                if (lines[r.pid] case final l?) ...[
                  const SizedBox(height: 8),
                  if (l.i('foc') > 0) Text('+ ${fmtN(l.i('foc'))} EA FOC (free of cost) = ${fmtN(l.n('ea'))} EA', style: const TextStyle(color: Color(0xFF047857), fontSize: 13)),
                  Hint('Volume: ${fmtN(l.n('litres'))} L'),
                  Hint('Rate ${rupees(l.n('rate_incl'))} per EA (incl. GST) · Amount ${rupees(l.n('amount'))}'),
                ],
              ]),
            ),
          if (rest.isNotEmpty)
            Wrap(spacing: 8, children: [
              for (final p in rest)
                ActionChip(
                  key: Key('pe-add-${p.i('pid')}'),
                  avatar: const Icon(Icons.add, size: 16),
                  label: Text(p.s('name')),
                  onPressed: busy
                      ? null
                      : () {
                          rows.add(_Line(pid: p.i('pid'), item: p.s('name'), hasFoc: p.b('foc'), rate: p.has('rate_incl') ? p.s('rate_incl') : '', gst: p.s('gst')));
                          _changed();
                        },
                ),
            ]),
          const Divider(height: 24),
          for (final row in [
            ('Quantity (incl. FOC)', t == null ? '—' : '${fmtN(t.n('ea'))} EA', 'pe-total-ea'),
            if (t != null && t.n('foc') > 0) ('of which FOC (free)', '${fmtN(t.n('foc'))} EA', 'pe-total-foc'),
            ('Volume', t == null ? '—' : '${fmtN(t.n('litres'))} L', 'pe-total-vol'),
            ('Amount (incl. GST)', t == null ? '—' : rupees(t.n('amount')), 'pe-total'),
          ])
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Row(children: [Expanded(child: Hint(row.$1)), Text(row.$2, key: Key(row.$3), style: const TextStyle(fontWeight: FontWeight.w700))]),
            ),
          ErrText(fieldErr['items'] ?? err),
          const SizedBox(height: 10),
          BusyButton(key: const Key('pe-save'), label: 'Save changes', busy: busy, onPressed: _save),
        ]),
      ]),
    );
  }
}
