import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../files/file_actions.dart';
import '../files/file_source.dart';
import '../orders/application/order_list_controller.dart';
import 'admin_data.dart';
import 'admin_widgets.dart';

final focPageProvider = FutureProvider.autoDispose<List<J>>((ref) => ref.watch(adminRepositoryProvider).focPage());

/// One SKU's list as it is on screen (orders.js OM.focDraft): the texts of the boxes; the figures come from the server (foc_view).
class FocDraft {
  FocDraft(J c)
    : mrpType = c.obj('draft').s('mrp_type'),
      mrp = c.obj('draft').s('mrp'),
      gst = c.obj('draft').s('gst'),
      dlp = c.obj('draft').s('dlp'),
      rows = [for (final r in c.list('rows')) (p: r.s('p'), f: r.s('f'))],
      view = c;
  String mrpType, mrp, gst, dlp;
  List<({String p, String f})> rows;
  J view; // the server's card for these texts
  bool edit = false, dirty = false;
  Set<int> sel = {};
  Map<String, String> err = {}; // p<i> / f<i> -> message (after Save)
  String? error;
  int gen = 0; // bumps when the rows are replaced (the boxes are made again)
  Map<String, Object?> toJson(int pid) => {
    'pid': pid,
    'mrp_type': mrpType,
    'mrp': mrp,
    'gst': gst,
    'dlp': dlp,
    'rows': [
      for (final r in rows) {'p': r.p, 'f': r.f},
    ],
  };
}

/// orders.js drawFoc / focSkuCard (Rohan Energy Super Admin): the "buy P EA, get F EA free" list of every SKU (not the 1X5L), laid out like the scheme chart.
class FocPage extends ConsumerStatefulWidget {
  const FocPage({super.key});
  @override
  ConsumerState<FocPage> createState() => _FocPageState();
}

class _FocPageState extends ConsumerState<FocPage> {
  Map<int, FocDraft>? drafts;
  int? pid;
  Timer? _t;
  int _seq = 0;
  bool busy = false;
  AdminRepository get _repo => ref.read(adminRepositoryProvider);

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  void _from(List<J> cards, {int? only}) {
    final d = drafts ?? {};
    for (final c in cards) {
      if (only == null || c.i('pid') == only) d[c.i('pid')] = FocDraft(c);
    }
    drafts = d;
    if (pid == null || !d.containsKey(pid)) pid = cards.isEmpty ? null : cards.first.i('pid');
  }

  /// the figures for what is on screen now (a slower, older answer is dropped)
  void _figures(FocDraft d, int pid, {bool now = false}) {
    _t?.cancel();
    _t = Timer(now ? Duration.zero : const Duration(milliseconds: 250), () async {
      final seq = ++_seq;
      try {
        final v = await _repo.focView(d.toJson(pid));
        if (mounted && seq == _seq) setState(() => d.view = v);
      } catch (_) {}
    });
  }

  void _changed(FocDraft d, int pid, void Function() f, {bool now = false}) {
    setState(() {
      f();
      d.dirty = true;
      d.err = {};
      d.error = null;
    });
    _figures(d, pid, now: now);
  }

  Future<void> _reload({int? only, String? toast}) async {
    final cards = await _repo.focPage();
    ref.invalidate(ordersMetaProvider);
    if (!mounted) return;
    setState(() => _from(cards, only: only));
    if (toast != null) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(toast)));
  }

  Future<void> _save(FocDraft d, int pid) async {
    final m = ScaffoldMessenger.of(context);
    setState(() => busy = true);
    try {
      final v = await _repo.focView(d.toJson(pid));
      if (!v.has('save')) {
        // the page's own checks: empty rows go, the cells to fix are marked
        setState(() {
          busy = false;
          d.view = v;
          d.rows = [for (final r in v.list('save_rows')) (p: r.s('p'), f: r.s('f'))];
          d.err = v.obj('errors').m.map((k, x) => MapEntry(k, '$x'));
          d.error = v.s('error');
          d.sel = {};
          d.gen++;
        });
        _figures(d, pid, now: true);
        return;
      }
      await _repo.saveFoc(v.obj('save').m);
      setState(() => busy = false);
      await _reload(only: pid, toast: 'FOC list saved');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.fields.isNotEmpty) {
        setState(() {
          busy = false;
          d.err = {
            for (final en in e.fields.entries)
              if (RegExp(r'^(purchase|free)_\d+$').hasMatch(en.key)) '${en.key.startsWith('purchase') ? 'p' : 'f'}${en.key.split('_')[1]}': en.value,
          };
          d.error = [
            e.message,
            for (final k in ['mrp', 'dlp', 'gst'])
              if (e.fields[k] != null) e.fields[k]!,
          ].join(' · ');
        });
      } else {
        setState(() => busy = false);
        m.showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
      }
    }
  }

  Future<void> _upload(FocDraft d, int pid) async {
    final m = ScaffoldMessenger.of(context);
    final f = await ref.read(fileSourceProvider).document(['xlsx', 'xls', 'csv']);
    if (f == null || !mounted) return;
    try {
      final j = await _repo.focRead(f.name, f.bytes);
      _changed(d, pid, () {
        d.rows = [for (final r in j.list('rows')) (p: r.s('p'), f: r.s('f'))];
        d.edit = true;
        d.sel = {};
        d.gen++;
      }, now: true);
      m.showSnackBar(SnackBar(content: Text(j.s('message'))));
    } on ApiException catch (e) {
      setState(() => d.error = e.message);
      m.showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _template(FocDraft d, int pid) async {
    final m = ScaffoldMessenger.of(context);
    try {
      final file = await _repo.focTemplate(pid, d.dlp, [
        for (final r in d.rows) {'p': r.p, 'f': r.f},
      ]);
      if (mounted) await showFileReady(context, ref, file);
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text('Could not create the sheet: ${e.message}')));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(focPageProvider);
    if (drafts == null && a.value != null) _from(a.value!);
    if (drafts == null) return a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(focPageProvider)) : const LoadingView();
    final cards = drafts!;
    final d = pid == null ? null : cards[pid];
    // the web: View only unless the server says this user may change the FOC list (orders.php meta foc_edit)
    final mayEdit = ref.watch(ordersMetaProvider).value?.focEdit ?? false;
    return ListView(
      key: const Key('foc-list'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
      children: [
        Row(
          children: [
            Expanded(child: Text('FOC (free of cost)', style: Theme.of(context).textTheme.titleMedium)),
            if (mayEdit) TextButton.icon(key: const Key('foc-log'), onPressed: () => context.push('/changelog/foc'), icon: const Icon(Icons.history, size: 18), label: const Text('Change log')) else Text('View only', key: const Key('foc-view-only'), style: TextStyle(color: Theme.of(context).colorScheme.outline)),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: ChipWrap(children: [
            for (final e in cards.entries)
              ChoiceChip(
                key: Key('foc-tab-${e.key}'),
                label: Text('${e.value.view.s('name')}${e.value.dirty ? ' •' : ''}'),
                selected: e.key == pid,
                onSelected: (_) => setState(() => pid = e.key),
              ),
          ]),
        ),
        if (d == null) const EmptyView(message: 'No SKU yet.') else _card(d, pid!, mayEdit),
      ],
    );
  }

  Widget _card(FocDraft d, int pid, bool mayEdit) {
    final v = d.view;
    final ed = d.edit && mayEdit;
    final t = Theme.of(context).textTheme;
    final cols = ['FOC %', 'DLP after FOC (Rs/EA, incl. GST)', 'DLP after FOC (Rs/Ltr, incl. GST)', 'Total Price (Rs)', 'Units EA'];
    final rows = v.list('rows');
    return Card(
      key: Key('foc-card-$pid'),
      margin: const EdgeInsets.only(top: 10),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(child: Text(v.s('name'), style: t.titleMedium)),
                Chip(label: Text(ed ? 'Editing' : 'View'), visualDensity: VisualDensity.compact),
              ],
            ),
            Hint('${v.s('brand')}${d.dirty ? ' · Unsaved changes' : ''}', color: d.dirty ? const Color(0xFFB45309) : null),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: ed
                  ? [
                      OutlinedButton(
                        key: const Key('foc-reset'),
                        onPressed: busy
                            ? null
                            : () async {
                                await _reload(only: pid);
                                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Changes discarded')));
                              },
                        child: const Text('Discard changes'),
                      ),
                      FilledButton(key: const Key('foc-save'), onPressed: busy ? null : () => _save(d, pid), child: const Text('✓ Save')),
                    ]
                  : [
                      if (mayEdit) OutlinedButton.icon(key: const Key('foc-template'), onPressed: () => _template(d, pid), icon: const Icon(Icons.download, size: 18), label: const Text('Sheet format')),
                      if (mayEdit) OutlinedButton.icon(key: const Key('foc-upload'), onPressed: () => _upload(d, pid), icon: const Icon(Icons.upload_file, size: 18), label: const Text('Upload Excel')),
                      if (mayEdit) FilledButton.icon(
                        key: const Key('foc-edit'),
                        onPressed: () => setState(() {
                          d.edit = true;
                          d.sel = {};
                        }),
                        icon: const Icon(Icons.edit, size: 18),
                        label: const Text('Edit'),
                      ),
                    ],
            ),
            const SizedBox(height: 10),
            if (ed) ...[
              DropdownButtonFormField<String>(
                key: const Key('foc-mrp-type'),
                initialValue: d.mrpType == 'Non-MRP' ? 'Non-MRP' : 'MRP',
                decoration: const InputDecoration(labelText: 'MRP / Non-MRP', border: OutlineInputBorder(), isDense: true),
                items: const [
                  DropdownMenuItem(value: 'MRP', child: Text('MRP')),
                  DropdownMenuItem(value: 'Non-MRP', child: Text('Non-MRP')),
                ],
                onChanged: (x) => _changed(d, pid, () => d.mrpType = x ?? 'MRP', now: true),
              ),
              const SizedBox(height: 8),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: SyncField(
                      key: const Key('foc-mrp'),
                      label: 'MRP (Rs/EA)',
                      hint: 'e.g. 1790',
                      helper: 'Reference only',
                      value: d.mrp,
                      decimal: true,
                      onChanged: (x) => _changed(d, pid, () => d.mrp = x.trim()),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 90,
                    child: SyncField(key: const Key('foc-gst'), label: 'GST %', hint: '18', value: d.gst, decimal: true, onChanged: (x) => _changed(d, pid, () => d.gst = x.trim())),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              SyncField(
                key: const Key('foc-dlp'),
                label: 'DLP (Rs/EA, incl. GST)',
                hint: 'e.g. 1652',
                helper: 'The price orders use',
                value: d.dlp,
                decimal: true,
                onChanged: (x) => _changed(d, pid, () => d.dlp = x.trim()),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton(
                    key: const Key('foc-row-add'),
                    onPressed: () => _changed(d, pid, () {
                      d.rows = [...d.rows, (p: '', f: '')];
                    }, now: true),
                    child: const Text('+ Add row'),
                  ),
                  OutlinedButton(onPressed: () => _upload(d, pid), child: const Text('Upload Excel')),
                  OutlinedButton(onPressed: () => _template(d, pid), child: const Text('Sheet format')),
                ],
              ),
              const Hint('Change the figures, tick rows to delete several at once, then press Save.'),
              if (d.sel.isNotEmpty)
                Note(
                  '',
                  color: kWarn,
                  child: Row(
                    children: [
                      Expanded(child: Text('${fmtN(d.sel.length)} row${d.sel.length == 1 ? '' : 's'} selected')),
                      TextButton(
                        key: const Key('foc-del-sel'),
                        style: TextButton.styleFrom(foregroundColor: kRed),
                        onPressed: () async {
                          final n = d.sel.length;
                          if (!await confirmDialog(
                            context,
                            'Delete ${fmtN(n)} row${n == 1 ? '' : 's'}',
                            '${fmtN(n)} selected row${n == 1 ? '' : 's'} will be removed from this list. The list changes for orders only after you press Save.',
                            'Delete ${fmtN(n)}',
                            danger: true,
                          )) {
                            return;
                          }
                          _changed(d, pid, () {
                            d.rows = [
                              for (var i = 0; i < d.rows.length; i++)
                                if (!d.sel.contains(i)) d.rows[i],
                            ];
                            d.sel = {};
                            d.gen++;
                          }, now: true);
                        },
                        child: const Text('Delete selected'),
                      ),
                      TextButton(onPressed: () => setState(() => d.sel = {}), child: const Text('Clear')),
                    ],
                  ),
                ),
            ] else
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  for (final (k, x) in [('MRP / Non-MRP', d.mrpType), ('MRP (Rs/EA)', v.s('mrp')), ('GST %', v.s('gst')), ('DLP (Rs/EA, incl. GST)', v.s('dlp'))])
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(k, style: const TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                        Text(x, style: const TextStyle(fontWeight: FontWeight.w700)),
                      ],
                    ),
                ],
              ),
            if (ed && d.rows.isNotEmpty)
              CheckboxListTile(
                key: const Key('foc-chk-all'),
                dense: true,
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: d.sel.length == d.rows.length,
                onChanged: (on) => setState(() => d.sel = on == true ? {for (var i = 0; i < d.rows.length; i++) i} : {}),
                title: const Text('Select all rows'),
              ),
            const SizedBox(height: 6),
            if (d.rows.isEmpty) Hint(ed ? 'No rows yet - add a row or upload the Excel sheet.' : 'No rows yet - press Edit to add rows.'),
            for (var i = 0; i < d.rows.length; i++)
              Container(
                key: Key('foc-row-$i'),
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  border: Border.all(color: d.sel.contains(i) ? kRed : const Color(0xFFE5E7EB)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (ed) Checkbox(value: d.sel.contains(i), onChanged: (on) => setState(() => on == true ? d.sel.add(i) : d.sel.remove(i))),
                        Expanded(
                          child: ed
                              ? SyncField(
                                  key: Key('foc-p-$i-${d.gen}'),
                                  label: 'Purchase Quantity in EA',
                                  value: d.rows[i].p,
                                  digits: true,
                                  error: d.err['p$i'],
                                  onChanged: (x) => _changed(d, pid, () => d.rows[i] = (p: x, f: d.rows[i].f)),
                                )
                              : Text('Buy ${d.rows[i].p} EA', style: const TextStyle(fontWeight: FontWeight.w600)),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: ed
                              ? SyncField(
                                  key: Key('foc-f-$i-${d.gen}'),
                                  label: 'Free Quantity (in EA)',
                                  value: d.rows[i].f,
                                  digits: true,
                                  error: d.err['f$i'],
                                  onChanged: (x) => _changed(d, pid, () => d.rows[i] = (p: d.rows[i].p, f: x)),
                                )
                              : Text(
                                  '${d.rows[i].f} EA free',
                                  style: const TextStyle(fontWeight: FontWeight.w600, color: kGreen),
                                ),
                        ),
                        if (ed)
                          IconButton(
                            key: Key('foc-row-del-$i'),
                            tooltip: 'Remove this row',
                            icon: const Icon(Icons.close, color: kRed),
                            onPressed: () => _changed(d, pid, () {
                              d.rows = [...d.rows]..removeAt(i);
                              d.sel = {};
                              d.gen++;
                            }, now: true),
                          ),
                      ],
                    ),
                    if (i < rows.length && rows[i].s('p') == d.rows[i].p && rows[i].s('f') == d.rows[i].f)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Wrap(
                          spacing: 14,
                          runSpacing: 4,
                          children: [
                            for (var k = 0; k < cols.length; k++)
                              Text(
                                '${cols[k]}: ${rows[i].strings('cells')[k]}',
                                key: k == 0 ? Key('foc-pct-$i') : null,
                                style: const TextStyle(fontSize: 12.5, color: Color(0xFF374151)),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            if (d.error != null) Note(d.error!, color: kErr, key: const Key('foc-error')),
          ],
        ),
      ),
    );
  }
}
