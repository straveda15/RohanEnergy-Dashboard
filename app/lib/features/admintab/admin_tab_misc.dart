import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import '../admin/admin_widgets.dart' show SectionCard;
import '../entry/entry_data.dart';

const _muted = Color(0xFF6B7280);
const _faint = Color(0xFF9CA3AF);
const _bar = Color(0xFFEEF2FF), _barLine = Color(0xFFC7D2FE), _barText = Color(0xFF3730A3);

/// The bar over "All entries" when rows are ticked (index.html #bulk-bar): the field (Order Status / Payment Status), the value, Apply, Clear.
class BulkBar extends StatefulWidget {
  const BulkBar({super.key, required this.count, required this.bulk, required this.onApply, required this.onClear});
  final int count;

  /// entry_form `bulk`: {fields: [{value, label}], values}
  final J bulk;
  final Future<void> Function(String field, String value) onApply;
  final VoidCallback onClear;
  @override
  State<BulkBar> createState() => _BulkBarState();
}

class _BulkBarState extends State<BulkBar> {
  late String _field = widget.bulk.list('fields').firstOrNull?.s('value') ?? 'orderStatus';
  late String _value = widget.bulk.strings('values').firstOrNull ?? '---';
  bool _busy = false;

  @override
  Widget build(BuildContext context) {
    Widget drop(String key, String v, List<(String, String)> items, void Function(String) on) => DropdownButton<String>(
          key: Key(key),
          value: v,
          isDense: true,
          style: const TextStyle(fontSize: 12, color: Colors.black87),
          items: [for (final i in items) DropdownMenuItem(value: i.$1, child: Text(i.$2))],
          onChanged: (x) => setState(() => on(x ?? v)),
        );
    return Container(
      key: const Key('bulk-bar'),
      margin: const EdgeInsets.only(top: 6),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(color: _bar, border: Border.all(color: _barLine), borderRadius: BorderRadius.circular(8)),
      child: Wrap(spacing: 10, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        Text('${widget.count} selected', key: const Key('bulk-count'), style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: _barText)),
        drop('bulk-field', _field, [for (final f in widget.bulk.list('fields')) (f.s('value'), f.s('label'))], (x) => _field = x),
        drop('bulk-value', _value, [for (final v in widget.bulk.strings('values')) (v, v)], (x) => _value = x),
        FilledButton(
          key: const Key('bulk-apply'),
          onPressed: _busy
              ? null
              : () async {
                  setState(() => _busy = true);
                  await widget.onApply(_field, _value);
                  if (mounted) setState(() => _busy = false);
                },
          child: const Text('Apply to Selected'),
        ),
        OutlinedButton(key: const Key('bulk-clear'), onPressed: widget.onClear, child: const Text('Clear Selection')),
      ]),
    );
  }
}

/// "Monthly Targets": a volume target per zone, state or regional office for a month (save_target), and the list of targets (get_targets).
class TargetsCard extends ConsumerStatefulWidget {
  const TargetsCard({super.key, required this.form});

  /// entry_form (admin): `scope` = the choices per scope
  final J form;
  @override
  ConsumerState<TargetsCard> createState() => _TargetsCardState();
}

class _TargetsCardState extends ConsumerState<TargetsCard> {
  List<J>? _t;
  String _month = '', _scope = 'zone', _value = '';
  final _vol = TextEditingController();

  List<String> get _values => widget.form.obj('scope').strings(_scope);

  @override
  void initState() {
    super.initState();
    _value = _values.firstOrNull ?? '';
    _load();
  }

  @override
  void dispose() {
    _vol.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final t = await ref.read(entryRepositoryProvider).targets();
      if (mounted) setState(() => _t = t);
    } catch (_) {}
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pickMonth() async {
    final now = DateTime.now();
    final cur = DateTime.tryParse('$_month-01') ?? now;
    final d = await showDatePicker(context: context, initialDate: cur, firstDate: DateTime(2020), lastDate: DateTime(now.year + 3, 12, 31), helpText: 'Pick a day of the month');
    if (d != null) setState(() => _month = '${d.year}-${'${d.month}'.padLeft(2, '0')}');
  }

  /// saveTargetEntry
  Future<void> _save() async {
    final vol = orZero(jsParseInt(_vol.text)).toInt();
    if (_month.isEmpty || _value.isEmpty || vol == 0) return _toast('Fill all fields');
    try {
      await ref.read(entryRepositoryProvider).saveTarget(_month, _scope, _value, vol);
      if (!mounted) return;
      _toast('Target set: $_value = ${fmtIN(vol)}L');
      _vol.clear();
      _load();
    } on ApiException catch (e) {
      if (mounted) _toast('Error: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    const dec = InputDecoration(isDense: true, border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10));
    final t = _t;
    return SectionCard(title: 'Monthly Targets', sub: 'Set volume targets per zone, state, or RO. Progress bars appear on the dashboard.', children: [
      Row(children: [
        Expanded(
          child: InkWell(
            key: const Key('tgt-month'),
            onTap: _pickMonth,
            child: InputDecorator(decoration: dec.copyWith(labelText: 'Month', suffixIcon: const Icon(Icons.calendar_month_outlined, size: 18)), child: Text(_month.isEmpty ? '—' : fmtMonthLong(_month))),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DropdownButtonFormField<String>(
            key: const Key('tgt-scope'),
            initialValue: _scope,
            decoration: dec.copyWith(labelText: 'Scope'),
            items: const [DropdownMenuItem(value: 'zone', child: Text('Zone')), DropdownMenuItem(value: 'state', child: Text('State')), DropdownMenuItem(value: 'ro', child: Text('RO'))],
            onChanged: (v) => setState(() {
              _scope = v ?? 'zone';
              _value = _values.firstOrNull ?? '';   // onTgtScopeChange: the first choice is taken
            }),
          ),
        ),
      ]),
      const SizedBox(height: 8),
      KeyedSubtree(
        key: ValueKey('tgt-$_scope'),
        child: DropdownButtonFormField<String>(
          key: const Key('tgt-value'),
          initialValue: _values.contains(_value) ? _value : null,
          isExpanded: true,
          decoration: dec.copyWith(labelText: 'Value'),
          items: [for (final v in _values.toSet()) DropdownMenuItem(value: v, child: Text(v, overflow: TextOverflow.ellipsis))],
          onChanged: (v) => setState(() => _value = v ?? ''),
        ),
      ),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(child: TextField(key: const Key('tgt-vol'), controller: _vol, keyboardType: TextInputType.number, decoration: dec.copyWith(labelText: 'Target (litres)', hintText: '50000'))),
        const SizedBox(width: 8),
        FilledButton(key: const Key('tgt-save'), onPressed: _save, child: const Text('Set Target')),
      ]),
      const SizedBox(height: 10),
      if (t == null)
        const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
      else if (t.isEmpty)
        const Padding(padding: EdgeInsets.all(12), child: Center(child: Text('No targets set', style: TextStyle(color: _faint))))
      else
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 220),
          child: ListView(shrinkWrap: true, children: [
            for (final x in t)
              Container(
                key: Key('tgt-row-${x.s('month')}-${x.s('scope_type')}-${x.s('scope_value')}'),
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
                child: Row(children: [
                  SizedBox(width: 110, child: Text(fmtMonthLong(x.s('month')), style: const TextStyle(fontSize: 12))),
                  Expanded(
                    child: Text.rich(TextSpan(style: const TextStyle(fontSize: 12), children: [
                      TextSpan(text: '${x.s('scope_type')}: '),
                      TextSpan(text: x.s('scope_value'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    ])),
                  ),
                  Text('${fmtIN(x.n('target_vol'))} L', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                ]),
              ),
          ]),
        ),
    ]);
  }
}

/// "Activity Log": the last 100 changes (audit_log), newest first; Refresh reads them again.
class AuditCard extends ConsumerStatefulWidget {
  const AuditCard({super.key});
  @override
  ConsumerState<AuditCard> createState() => AuditCardState();
}

class AuditCardState extends ConsumerState<AuditCard> {
  List<J>? _log;
  String _err = '';
  static const _colors = {'submit': Color(0xFF6B7280), 'edit': Color(0xFF1A56DB), 'delete': Color(0xFFDC2626), 'approve': Color(0xFF059669), 'reject': Color(0xFFDC2626), 'import': Color(0xFF7C3AED)};

  @override
  void initState() {
    super.initState();
    reload();
  }

  Future<void> reload() async {
    try {
      final l = await ref.read(entryRepositoryProvider).audit();
      if (mounted) {
        setState(() {
        _log = l;
        _err = '';
      });
      }
    } catch (e) {
      if (mounted) setState(() => _err = 'Error: ${e is ApiException ? e.message : e}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = _log;
    return SectionCard(
      title: 'Activity Log',
      trailing: OutlinedButton(key: const Key('audit-refresh'), onPressed: reload, child: const Text('Refresh')),
      children: [
        if (_err.isNotEmpty)
          Text(_err, style: const TextStyle(color: Color(0xFFDC2626)))
        else if (l == null)
          const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
        else if (l.isEmpty)
          const Padding(padding: EdgeInsets.all(12), child: Center(child: Text('No log entries', style: TextStyle(color: _faint))))
        else
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 420),
            child: ListView(key: const Key('audit-list'), shrinkWrap: true, children: [
              for (final e in l)
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(
                      width: 72,
                      child: Container(
                        alignment: Alignment.center,
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        decoration: BoxDecoration(color: (_colors[e.s('action')] ?? _muted).withValues(alpha: 0.09), borderRadius: BorderRadius.circular(12)),
                        child: Text(e.s('action').toUpperCase(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 10, fontWeight: FontWeight.w700, color: _colors[e.s('action')] ?? _muted)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(e.s('username'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        Text(e.s('details').isEmpty ? '—' : e.s('details'), style: const TextStyle(fontSize: 12, height: 1.35, color: Color(0xFF374151))),
                        Text(e.s('created_at'), style: const TextStyle(fontSize: 11, color: _faint)),
                      ]),
                    ),
                  ]),
                ),
            ]),
          ),
      ],
    );
  }
}
