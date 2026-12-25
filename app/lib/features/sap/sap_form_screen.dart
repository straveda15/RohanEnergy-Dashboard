import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../auth/application/session_controller.dart';
import 'sap_data.dart';
import 'sap_page.dart';

final sapHistoryProvider = FutureProvider.autoDispose.family<List<J>, String>((ref, code) => ref.watch(sapRepositoryProvider).history(code));

/// Add a SAP number (row null), or edit / view one (orders.js openSapForm). Editors pick the region only: zone and state follow from it.
class SapFormScreen extends ConsumerStatefulWidget {
  const SapFormScreen({super.key, this.row});
  final J? row;

  @override
  ConsumerState<SapFormScreen> createState() => _SapFormScreenState();
}

class _SapFormScreenState extends ConsumerState<SapFormScreen> {
  late final Map<String, TextEditingController> _c = {for (final k in sapKeys) if (k != 'ro') k: TextEditingController(text: widget.row?.s(k) ?? '')};
  String _ro = '';
  Map<String, String> _err = {};
  String? _formErr;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final j = ref.read(sapPageProvider).data;
    final regs = _regions(j);
    _ro = widget.row?.s('ro') ?? (regs.length == 1 ? regs.first.ro : '');
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  List<SapRegion> _regions(SapList? j) {
    if (j == null) return const [];
    final regs = [...(j.canEdit ? j.editRegions : j.regions)];
    final ro0 = widget.row?.s('ro') ?? '';
    if (ro0.isNotEmpty && !regs.any((r) => r.ro == ro0)) {
      final x = j.region(ro0);
      if (x != null) regs.add(x);
    }
    return regs;
  }

  Future<void> _delete() async {
    final code = widget.row!.s('sap_code');
    final m = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    final repo = ref.read(sapRepositoryProvider);
    try {
      final j = await repo.delete(code);
      if (!mounted) return;
      final o = j.obj('outlet');
      final n = j.i('orders_n');
      final by = j.obj('orders').m.entries.map((e) => '${e.value} ${e.key}').join(', ');
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          key: const Key('sap-delete-dialog'),
          title: Text('Delete SAP number ${o.s('sap_code')}?'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(o.s('outlet_name'), style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${roName(o.s('ro'))} · ${o.s('district')} · ${o.s('sales_area')}', style: const TextStyle(fontSize: 12.5)),
            const SizedBox(height: 10),
            const Text('• The outlet is removed from the SAP list. It can no longer be chosen on a new order.'),
            if (j.i('logins') > 0) const Text('• Its outlet login (SAP No. tab) is deleted too.'),
            Text(n > 0 ? '• ${fmtN(n)} order${n == 1 ? '' : 's'} already use this number ($by). They are not deleted and keep their details; a draft cannot be submitted until the outlet is added again.' : '• No order uses this number.'),
            const Text('• MIS rows are not touched. The deletion is written to the SAP change log.'),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(key: const Key('sap-delete-ok'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC81E1E)), onPressed: () => Navigator.pop(ctx, true), child: const Text('Yes, delete this SAP number')),
          ],
        ),
      );
      if (ok != true) return;
      await repo.delete(code, confirm: true);
      ref.read(sapPageProvider.notifier).load(quiet: true);
      m.showSnackBar(SnackBar(content: Text('SAP number $code deleted')));
      if (router.canPop()) router.pop();
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _save() async {
    final values = {for (final k in sapKeys) k: k == 'ro' ? _ro : _c[k]!.text.trim()};
    final e = <String, String>{};
    if (!RegExp(r'^\d{6,12}$').hasMatch(values['sap_code']!)) e['sap_code'] = 'Enter a valid SAP code (6 to 12 digits).';
    if (values['outlet_name']!.isEmpty) e['outlet_name'] = 'Outlet name is required.';
    if (values['ro']!.isEmpty) e['ro'] = 'Choose the region.';
    if (values['district']!.isEmpty) e['district'] = 'District is required.';
    if (e.isNotEmpty) return setState(() => (_err = e, _formErr = 'Please fix the highlighted fields.'));
    setState(() => (_busy = true, _err = {}, _formErr = null));
    final orig = widget.row?.s('sap_code') ?? '';
    try {
      final r = await ref.read(sapRepositoryProvider).save(orig, values);
      if (!mounted) return;
      final code = r.obj('outlet').s('sap_code');
      final created = r.b('created');
      final p = ref.read(sapPageProvider.notifier);
      if (created || code != orig) {
        p.setFilters(SapFilters(q: code));   // show the saved SAP number
      } else {
        p.load(quiet: true);
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(created ? 'SAP number $code added' : (r['changed'] as List? ?? const []).isNotEmpty ? 'SAP number $code updated' : 'Nothing was changed')));
      if (GoRouter.of(context).canPop()) context.pop();
    } on ApiException catch (x) {
      setState(() => (_busy = false, _err = x.fields, _formErr = x.fields.isNotEmpty ? x.message : x.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = ref.watch(sapPageProvider).data;
    final edit = j?.canEdit ?? false;
    final adding = widget.row == null;
    final regs = _regions(j);
    final info = j?.region(_ro);
    Widget field(String k, String label, {bool req = false, int max = 100, String? hint, TextInputType? kb, bool wide = false}) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: TextField(
            key: Key('sp-$k'),
            controller: _c[k],
            readOnly: !edit,
            maxLength: max,
            keyboardType: kb,
            maxLines: wide ? 3 : 1,
            minLines: 1,
            decoration: InputDecoration(labelText: '$label${req && edit ? ' *' : ''}', errorText: _err[k], helperText: edit ? hint : null, helperMaxLines: 3, counterText: '', border: const OutlineInputBorder(), isDense: true),
          ),
        );
    final title = adding ? 'Add SAP number' : (edit ? 'Edit SAP number' : 'SAP number');
    final me = ref.watch(sessionProvider).value;
    final u = me is AuthSignedIn ? me.session.user : null;
    // orders.js canSapDelete: the Rohan Energy Super Admin only, and not an "Admin" account (cannot delete)
    final mayDelete = !adding && u != null && u.role == 'superadmin' && u.org != 'hpcl' && !u.nodelete;
    return Scaffold(
      appBar: AppBar(
        title: Text(adding ? title : '$title ${widget.row!.s('sap_code')}'),
        actions: [if (mayDelete) IconButton(key: const Key('sap-delete'), tooltip: 'Delete this SAP number', icon: const Icon(Icons.delete_outline), onPressed: _delete)],
      ),
      body: j == null
          ? const EmptyView(message: 'Open this from the SAP Numbers page.')
          : ListView(key: const Key('sap-form'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
              Text(
                  adding
                      ? 'The zone and state follow from the region you choose.'
                      : edit
                          ? 'Changes apply to new orders straight away. Orders already placed keep the details they were created with.'
                          : 'Only the Super Admin and Zone Officers can change these details.',
                  style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 13)),
              const SizedBox(height: 12),
              Text('Outlet', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              field('sap_code', 'SAP code', req: true, max: 12, kb: TextInputType.number,
                  hint: adding ? '6 to 12 digits.' : 'Changing the number does not change orders already placed. A draft order that uses the old number needs the new one.'),
              field('outlet_name', 'Outlet name', req: true, max: 150),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: DropdownButtonFormField<String>(
                  key: const Key('sp-ro'),
                  initialValue: _ro.isEmpty ? null : _ro,
                  isExpanded: true,
                  items: [for (final r in regs) DropdownMenuItem(value: r.ro, child: Text(roName(r.ro)))],
                  onChanged: edit ? (v) => setState(() => _ro = v ?? '') : null,
                  decoration: InputDecoration(labelText: 'Region${edit ? ' *' : ''}', errorText: _err['ro'], border: const OutlineInputBorder(), isDense: true),
                  hint: const Text('Select region…'),
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Text(info != null ? '${info.sheetZone} · ${info.zone} · ${info.state}' : 'Choose a region to see its zone and state.',
                    key: const Key('sp-zone'), style: TextStyle(fontSize: 13, color: info != null ? null : Theme.of(context).colorScheme.outline)),
              ),
              field('district', 'District', req: true),
              if (edit && (j.districts[_ro] ?? const []).isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Wrap(spacing: 6, runSpacing: 4, children: [
                    for (final d in j.districts[_ro]!.take(30)) ActionChip(label: Text(d, style: const TextStyle(fontSize: 12)), onPressed: () => setState(() => _c['district']!.text = d)),
                  ]),
                ),
              field('sales_area', 'Sales area'),
              field('address', 'Address', max: 400, wide: true),
              field('phone', 'Phone', max: 20, kb: TextInputType.phone),
              field('pincode', 'Pincode', max: 10, kb: TextInputType.number),
              field('gstin', 'GSTIN', max: 20),
              field('pan', 'PAN', max: 12),
              const SizedBox(height: 6),
              Text('Invoice-to — the HPCL office the Sales Order is billed to', style: Theme.of(context).textTheme.titleSmall),
              const SizedBox(height: 8),
              field('inv_name', 'Name', max: 150),
              field('inv_state', 'State', max: 50),
              field('inv_address', 'Address', max: 400, wide: true),
              field('inv_pincode', 'Pincode', max: 10, kb: TextInputType.number),
              field('inv_pan', 'PAN', max: 12),
              field('inv_gstin', 'GSTIN', max: 20),
              if (!adding) ...[
                const SizedBox(height: 6),
                Text('Recent changes', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 6),
                _History(widget.row!.s('sap_code')),
              ],
              if (_formErr != null) Padding(padding: const EdgeInsets.only(top: 10), child: FormError(_formErr!)),
              if (edit) ...[
                const SizedBox(height: 14),
                BusyButton(key: const Key('sp-save'), label: 'Save', busy: _busy, onPressed: _save),
              ],
            ]),
    );
  }
}

String _short(Object? s) {
  final t = '${s ?? ''}';
  return t.length > 60 ? '${t.substring(0, 57)}…' : t;
}

/// orders.js loadSapHistory
class _History extends ConsumerWidget {
  const _History(this.code);
  final String code;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(sapHistoryProvider(code));
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    return a.when(
      loading: () => Text('Loading…', style: sub),
      error: (e, _) => Text('Could not load the history: ${ErrorView.messageOf(e)}', style: sub),
      data: (h) => h.isEmpty
          ? Text('No changes recorded yet — these details are from the original outlet list.', style: sub)
          : Column(key: const Key('sap-history'), crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final e in h)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('${fmtDate(e.s('created_at'))} ${e.s('created_at').length > 15 ? e.s('created_at').substring(11, 16) : ''} · ${e.s('user_label')}', style: sub),
                    if (e.s('action') == 'added')
                      const Text('Added this SAP number')
                    else if (e.obj('changes').m.isEmpty)
                      const Text('Saved')
                    else ...[
                      for (final c in e.obj('changes').m.entries.take(6))
                        Text.rich(TextSpan(children: [
                          TextSpan(text: '${sapLabels[c.key] ?? c.key}: ', style: const TextStyle(fontWeight: FontWeight.w600)),
                          TextSpan(text: '${(c.value is List && (c.value as List).isNotEmpty && '${(c.value as List)[0] ?? ''}'.isNotEmpty) ? '${_short((c.value as List)[0])} → ' : ''}'
                              '${c.value is List && (c.value as List).length > 1 && '${(c.value as List)[1] ?? ''}'.isNotEmpty ? _short((c.value as List)[1]) : '(blank)'}'),
                        ])),
                      if (e.obj('changes').m.length > 6) Text('+ ${e.obj('changes').m.length - 6} more', style: sub),
                    ],
                  ]),
                ),
            ]),
    );
  }
}
