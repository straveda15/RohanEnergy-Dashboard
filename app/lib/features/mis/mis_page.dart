import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import '../../core/widgets/ui.dart';
import '../../core/widgets/common.dart';
import '../admin/admin_widgets.dart' show confirmDialog;
import '../dash/dash_exports.dart' show runDownload;
import '../shell/live_updates.dart';
import 'mis_data.dart';
import 'mis_upload.dart';

const _muted = Color(0xFF6B7280);
const _faint = Color(0xFF9CA3AF);
const _ordColor = Color(0xFF0E9F6E);

/// The MIS (every signed-in user): the data sheet and the three reports, live from mis.php. The Super Admin and Rohan Energy officers
/// press Edit, tap a row and a field, type, and it saves by itself; they can add and delete rows, tick rows (or all that match) and delete
/// them, and upload an Excel. HPCL officers read and download. Open pages notice anybody's change within ~20 s (the web's poll).
class MisPage extends ConsumerStatefulWidget {
  const MisPage({super.key});
  @override
  ConsumerState<MisPage> createState() => MisPageState();
}

class MisPageState extends ConsumerState<MisPage> {
  J? _d;
  Map<String, List<String>> _lists = const {};
  Object? _error;
  bool _busy = false, _again = false, _edit = false, _selAll = false, _live = true, _dl = false;
  String? _liveText;
  int? _rev;
  int _saving = 0;
  final _sel = <int>{};
  final _queue = <int, Future<void>>{};
  final _flash = <int>{};
  Timer? _poll, _after, _search;
  late final _q = TextEditingController(text: ref.read(misQueryProvider).q);

  MisQuery get q => ref.read(misQueryProvider);
  bool get canEdit => _d?.b('can_edit') ?? false;
  bool get editing => _edit && canEdit;
  List<Map<String, dynamic>> get rows => [for (final r in (_d?.m['rows'] as List? ?? const [])) (r as Map).cast<String, dynamic>()];

  @override
  void initState() {
    super.initState();
    _load();
    if (ref.read(pollIntervalProvider) != null) _poll = Timer.periodic(const Duration(seconds: 20), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _after?.cancel();
    _search?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  /// mis.js load: one request at a time; filters changed meanwhile -> once more at the end
  Future<void> _load({bool silent = false}) async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      final cur = q;
      final j = await ref.read(misRepositoryProvider).get(cur);
      if (!mounted) return;
      if (cur.sheet != q.sheet) {
        _again = true;   // an answer meant for another sheet: ask again for this one
        return;
      }
      setState(() {
        _d = j;
        _rev = j.i('rev');
        _error = null;
        if (j.has('lists')) _lists = {for (final e in (j.m['lists'] as Map).entries) '${e.key}': [for (final x in e.value as List) '$x']};
        _live = true;
        _liveText = null;
      });
      // a month / zone / state that no longer exists goes back to "All" (and the page is asked for again)
      if (cur.sheet == 1) {
        var n = cur;
        if (n.month.isNotEmpty && !j.list('months').any((m) => m.s('m') == n.month)) n = n.copyWith(month: '');
        if (n.zone.isNotEmpty && !j.strings('zones').contains(n.zone)) n = n.copyWith(zone: '');
        if (n.state.isNotEmpty && !j.strings('states').contains(n.state)) n = n.copyWith(state: '');
        if (!identical(n, cur)) {
          ref.read(misQueryProvider.notifier).set(n);
          _again = true;
        }
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.status == 401) {
        setState(() {
          _live = false;
          _liveText = 'Signed out';
        });
        return;
      }
      if (_d == null) setState(() => _error = e);
      if (!silent) _toast('Could not load the MIS: ${e.message}');
      setState(() => _live = false);
    } finally {
      _busy = false;
      if (_again && mounted) {
        _again = false;
        _load(silent: true);
      }
    }
  }

  /// every 20 s: has anybody changed the MIS? (not while a save is on its way)
  Future<void> _check() async {
    if (!mounted || _busy || _saving > 0 || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    try {
      final rev = await ref.read(misRepositoryProvider).ver();
      if (!mounted) return;
      if (!_live) {
        setState(() {
          _live = true;
          _liveText = null;
        });
      }
      if (_rev != null && rev != _rev) _load(silent: true);
    } catch (_) {
      if (mounted) setState(() => _live = false);
    }
  }

  void _setQ(MisQuery n, {bool clear = true}) {
    ref.read(misQueryProvider.notifier).set(n);
    if (clear) _clearSel();
    _load();
  }

  void _clearSel() {
    _sel.clear();
    _selAll = false;
  }

  void _setSheet(int id) {
    if (q.sheet == id) return;
    if (id != 1) {
      _edit = false;   // editing exists on the Data sheet only
      _clearSel();
    }
    setState(() => _d = _d == null ? null : J({..._d!.m, 'pivots': null, 'rows': const []}));
    _setQ(q.copyWith(sheet: id), clear: false);
  }

  /// once nothing is being saved: refresh the totals
  void _afterSave() {
    if (_saving > 0) return;
    _after?.cancel();
    _after = Timer(const Duration(milliseconds: 500), () {
      if (mounted && _saving == 0) _load(silent: true);
    });
  }

  /// One field of a row (mis.js finishCell): the web's checks, then save_row with the row's version. Returns the row as saved, or null.
  Future<Map<String, dynamic>?> saveField(Map<String, dynamic> r, String k, String input) async {
    final c = misCols.firstWhere((c) => c.$1 == k);
    Object? val;
    if (c.$3 == 'num') {
      if (input.trim().isEmpty) {
        val = null;
      } else {
        final n = num.tryParse(input.trim());
        if (n == null || !n.isFinite || n < 0) {
          _toast('Enter a number, 0 or more.');
          return null;
        }
        val = n;
      }
    } else if (c.$3 == 'date') {
      if (input.isEmpty) {
        _toast('The date cannot be empty.');
        return null;
      }
      val = input;
    } else {
      final t = input.trim();
      val = t.isEmpty ? null : t;
    }
    final old = r[k];
    final same = c.$3 == 'num'
        ? (val == null ? old == null : old != null && num.tryParse('$old') == val)
        : (val == null ? old == null || '$old'.trim().isEmpty : '${old ?? ''}'.trim() == val);
    if (same) return r;
    final id = (r['id'] as num).toInt();
    _saving++;
    final repo = ref.read(misRepositoryProvider);
    // saves of one row go one after the other, so every save carries the row's newest version
    Future<void> run() async {
      final j = await repo.saveRow(id: id, f: {k: val}, ver: (r['ver'] as num?)?.toInt());
      r.addAll(j.obj('row').m);
      _rev = j.i('rev');
      if (k == 's' && val != null) await _fillFromSap(r);
    }

    final job = (_queue[id] ?? Future<void>.value()).catchError((_) {}).then((_) => run());
    _queue[id] = job;
    try {
      await job;
      if (!mounted) return r;
      _replaceRow(r);
      setState(() => _flash.add(id));
      Timer(const Duration(milliseconds: 1200), () => mounted ? setState(() => _flash.remove(id)) : null);
      return r;
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
      if (e.status == 409 || e.status == 404) _load(silent: true);
      return null;
    } finally {
      _saving--;
      _afterSave();
    }
  }

  void _replaceRow(Map<String, dynamic> r) {
    final d = _d;
    if (d == null) return;
    final list = [for (final x in rows) x['id'] == r['id'] ? r : x];
    setState(() => _d = J({...d.m, 'rows': list}));
  }

  /// a typed SAP code fills the empty outlet fields of that row from the portal's outlet list
  Future<void> _fillFromSap(Map<String, dynamic> r) async {
    try {
      final repo = ref.read(misRepositoryProvider);
      final j = await repo.outlet('${r['s']}');
      if (!j.b('found')) return;
      final f = <String, Object?>{
        for (final e in j.obj('f').m.entries)
          if (e.value != null && e.value != '' && (r[e.key] == null || '${r[e.key]}'.trim().isEmpty)) e.key: e.value,
      };
      if (f.isEmpty) return;
      final u = await repo.saveRow(id: (r['id'] as num).toInt(), f: f, ver: (r['ver'] as num?)?.toInt());
      r.addAll(u.obj('row').m);
      _rev = u.i('rev');
      if (mounted) _toast('Filled from the outlet list');
    } catch (_) {}
  }

  Future<void> _addRow() async {
    if (!editing) return;
    try {
      final j = await ref.read(misRepositoryProvider).saveRow(f: {'d': _d!.s('today'), 't': 'HPCL Retail Outlet'});
      _rev = j.i('rev');
      _q.clear();
      ref.read(misQueryProvider.notifier).set(MisQuery(sheet: 1));
      _clearSel();
      await _load();
      if (!mounted) return;
      _toast('Row added — tap its fields to fill them in');
      final r = rows.where((x) => x['id'] == j.obj('row').m['id']).firstOrNull;
      if (r != null) _openRow(r);
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  Future<void> _deleteRow(Map<String, dynamic> r) async {
    final o = '${r['o'] ?? ''}'.isEmpty ? 'this outlet' : '${r['o']}';
    final ok = await confirmDialog(context, 'Delete row',
        'Delete the ${misDate('${r['d'] ?? ''}')} row of $o (${misFmt(r['e'])} EA)? It disappears from every sheet and from the next Excel download.', 'Delete', danger: true);
    if (!ok || !mounted) return;
    try {
      final j = await ref.read(misRepositoryProvider).deleteRow((r['id'] as num).toInt());
      _rev = j.i('rev');
      _toast('Row deleted');
      _load(silent: true);
    } on ApiException catch (e) {
      _toast(e.message);
      if (e.status == 404) _load(silent: true);
    }
  }

  int get _selCount => _selAll ? (_d?.i('total') ?? 0) : _sel.length;

  Future<void> _deleteSelected() async {
    final n = _selCount;
    if (n == 0 || !canEdit) return;
    final ok = await confirmDialog(
      context,
      'Delete ${misFmt(n)} row${n == 1 ? '' : 's'}',
      'Delete ${_selAll ? 'ALL ${misFmt(n)} rows that match the current filter' : '${misFmt(n)} selected row${n == 1 ? '' : 's'}'}? They disappear from every sheet, from the Dashboard and Raw Data, and from the next Excel download. This cannot be undone.',
      'Delete ${misFmt(n)}',
      danger: true,
    );
    if (!ok || !mounted) return;
    try {
      final repo = ref.read(misRepositoryProvider);
      final j = _selAll ? await repo.deleteRows(all: q.filter) : await repo.deleteRows(ids: [..._sel]);
      _rev = j.i('rev');
      final del = j.i('deleted');
      _toast('${misFmt(del)} row${del == 1 ? '' : 's'} deleted');
      _clearSel();
      ref.read(misQueryProvider.notifier).set(q.copyWith(page: 1));
      _load(silent: true);
    } on ApiException catch (e) {
      _toast(e.message);
    }
  }

  void _openRow(Map<String, dynamic> r) => showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        isScrollControlled: true,
        builder: (_) => MisRowSheet(row: r, editable: editing, lists: _lists, page: this),
      );

  Future<void> _download() async {
    if (_dl) return;
    setState(() => _dl = true);
    // wait for a save that is still on its way, so the file has the newest figures
    for (var i = 0; i < 40 && _saving > 0; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (!mounted) return;
    await runDownload(context, ref, () => ref.read(misRepositoryProvider).download(q), preparing: 'Preparing the Excel file…');
    if (mounted) setState(() => _dl = false);
  }

  Future<void> _upload() async {
    final done = await misUpload(context, ref, current: _d!.list('months').fold<int>(0, (t, m) => t + m.i('n')), admin: _d!.b('is_admin'));
    if (done && mounted) {
      _q.clear();
      _clearSel();
      ref.read(misQueryProvider.notifier).set(MisQuery(sheet: q.sheet));
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final d = _d;
    if (d == null) return _error != null ? ErrorView(message: 'Could not load the MIS: ${ErrorView.messageOf(_error!)}', onRetry: _load) : const LoadingView(label: 'Preparing the MIS…');
    final mq = ref.watch(misQueryProvider);
    final last = d.obj('last');
    return RefreshIndicator(
      onRefresh: () => _load(),
      child: ListView(key: const Key('mis'), padding: const EdgeInsets.fromLTRB(12, 10, 12, 32), children: [
        Text(d.s('title'), key: const Key('mis-title'), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        Text('Secondary sales · ${last.s('at').isNotEmpty ? 'last change ${misWhen(last.s('at'))}${last.s('by').isNotEmpty ? ' by ${last.s('by')}' : ''}' : 'workbook figures'}',
            style: const TextStyle(fontSize: 12, color: _muted)),
        const SizedBox(height: 8),
        Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.circle, size: 9, color: _live ? const Color(0xFF10B981) : const Color(0xFFF59E0B)),
            const SizedBox(width: 4),
            Text(_live ? 'Live' : (_liveText ?? 'Reconnecting…'), key: const Key('mis-live'), style: const TextStyle(fontSize: 12, color: _muted)),
          ]),
          Container(
            key: const Key('mis-role'),
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: canEdit ? const Color(0xFFDEF7EC) : const Color(0xFFF3F4F6), borderRadius: BorderRadius.circular(20)),
            child: Text(canEdit ? (_edit ? 'Editing' : 'You can edit') : 'View & download only', style: TextStyle(fontSize: 11.5, color: canEdit ? const Color(0xFF03543F) : _muted)),
          ),
        ]),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: FilledButton.icon(key: const Key('mis-download'), onPressed: _dl ? null : _download, icon: const Icon(Icons.download, size: 18), label: const Text('Download Excel', maxLines: 1, overflow: TextOverflow.ellipsis))),
          if (canEdit) ...[const SizedBox(width: 8), OutlinedButton.icon(key: const Key('mis-upload'), onPressed: _upload, icon: const Icon(Icons.upload_file, size: 18), label: const Text('Upload'))],
          const SizedBox(width: 8),
          OutlinedButton.icon(key: const Key('mis-log'), onPressed: () => context.push('/changelog/mis'), icon: const Icon(Icons.schedule, size: 18), label: const Text('Log')),
        ]),
        if (d.s('warn').isNotEmpty)
          Container(
            margin: const EdgeInsets.only(top: 10),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
            child: Text(d.s('warn'), style: const TextStyle(fontSize: 12.5, color: Color(0xFF92400E))),
          ),
        const SizedBox(height: 10),
        Wrap(key: const Key('mis-sheets'), spacing: 6, runSpacing: 6, children: [
          for (final s in misSheets)
            ChoiceChip(key: Key('mis-sheet-${s.$1}'), label: Text(s.$3), tooltip: s.$2, selected: mq.sheet == s.$1, showCheckmark: false, onSelected: (_) => _setSheet(s.$1)),
        ]),
        Padding(padding: const EdgeInsets.only(top: 4), child: Text(misSheets[mq.sheet - 1].$2, style: const TextStyle(fontSize: 11.5, color: _faint))),
        if (_busy) const Padding(padding: EdgeInsets.only(top: 4), child: LinearProgressIndicator(minHeight: 2)),
        if (mq.sheet == 1) ..._dataSheet(d, mq) else ..._pivots(d, mq.sheet),
      ]),
    );
  }

  List<Widget> _dataSheet(J d, MisQuery mq) {
    final ed = editing;
    final list = rows;
    Widget drop(String key, String value, List<(String, String)> items, void Function(String) on) => DropdownButtonFormField<String>(
          key: Key(key),
          initialValue: items.any((i) => i.$1 == value) ? value : '',
          isExpanded: true,
          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
          items: [for (final i in items) DropdownMenuItem(value: i.$1, child: Text(i.$2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13)))],
          onChanged: (v) => on(v ?? ''),
        );
    final pageAll = list.isNotEmpty && list.every((r) => _sel.contains(r['id']));
    final n = _selCount;
    return [
      FilterPanel(margin: const EdgeInsets.only(top: 10), active: [mq.month, mq.zone, mq.state].where((x) => x.isNotEmpty).length, children: [
        TextField(
          key: const Key('mis-search'),
          controller: _q,
          decoration: const InputDecoration(prefixIcon: Icon(Icons.search, size: 20), hintText: 'Search outlet, SAP code, sales area…', contentPadding: EdgeInsets.symmetric(vertical: 10)),
          onChanged: (x) {
            _search?.cancel();
            _search = Timer(const Duration(milliseconds: 350), () => _setQ(q.copyWith(q: x.trim(), page: 1)));
          },
        ),
        const SizedBox(height: 8),
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        drop('mis-f-month', mq.month, [('', 'All months'), for (final m in d.list('months')) (m.s('m'), '${misMonth(m.s('m'))}  (${m.i('n')} rows)')], (v) => _setQ(mq.copyWith(month: v, page: 1))),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(child: drop('mis-f-zone', mq.zone, [('', 'All zones'), for (final z in d.strings('zones')) (z, z)], (v) => _setQ(mq.copyWith(zone: v, page: 1)))),
          const SizedBox(width: 8),
          Expanded(child: drop('mis-f-state', mq.state, [('', 'All states'), for (final z in d.strings('states')) (z, z)], (v) => _setQ(mq.copyWith(state: v, page: 1)))),
        ]),
        ]),
      ]),
      const SizedBox(height: 8),
      Wrap(spacing: 8, runSpacing: 6, children: [
          OutlinedButton.icon(
              key: const Key('mis-sort'),
              onPressed: () => _setQ(mq.copyWith(sort: mq.sort == 'desc' ? 'asc' : 'desc', page: 1), clear: false),
              icon: Icon(mq.sort == 'desc' ? Icons.arrow_downward : Icons.arrow_upward, size: 16),
              label: Text(mq.sort == 'desc' ? 'Newest first' : 'Oldest first')),
          if (canEdit)
            (_edit ? FilledButton.tonalIcon : OutlinedButton.icon)(
              key: const Key('mis-edit'),
              onPressed: () => setState(() {
                _edit = !_edit;
                _clearSel();
              }),
              icon: Icon(_edit ? Icons.check : Icons.edit_outlined, size: 16),
              label: Text(_edit ? 'Done editing' : 'Edit'),
            ),
          if (ed) FilledButton.icon(key: const Key('mis-add'), onPressed: _addRow, icon: const Icon(Icons.add, size: 16), label: const Text('Add row')),
        ]),
      const SizedBox(height: 8),
      Text.rich(
        key: const Key('mis-sum'),
        TextSpan(children: [
          TextSpan(text: misFmt(d.n('total')), style: const TextStyle(fontWeight: FontWeight.w700)),
          const TextSpan(text: ' rows · '),
          TextSpan(text: misFmt(d.obj('sum').n('ea')), style: const TextStyle(fontWeight: FontWeight.w700)),
          const TextSpan(text: ' EA · '),
          TextSpan(text: misFmt(d.obj('sum').n('litres')), style: const TextStyle(fontWeight: FontWeight.w700)),
          const TextSpan(text: ' litres'),
          if (ed) const TextSpan(text: ' · tap a row, then a field, type — it saves by itself', style: TextStyle(color: _faint)),
        ]),
        style: const TextStyle(fontSize: 13),
      ),
      if (ed && n > 0)
        Container(
          key: const Key('mis-selbar'),
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFFDE8E8), borderRadius: BorderRadius.circular(8)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_selAll ? 'All ${misFmt(n)} rows that match the current filter are selected' : '${misFmt(n)} row${n == 1 ? '' : 's'} selected', style: const TextStyle(fontWeight: FontWeight.w600)),
            if (!_selAll && pageAll && d.i('total') > list.length)
              TextButton(key: const Key('mis-selall'), onPressed: () => setState(() => _selAll = true), child: Text('Select all ${misFmt(d.i('total'))} rows that match the filter')),
            Wrap(spacing: 8, children: [
              FilledButton(key: const Key('mis-delsel'), style: FilledButton.styleFrom(backgroundColor: const Color(0xFFC81E1E)), onPressed: _deleteSelected, child: Text('Delete ${_selAll ? 'all ${misFmt(n)}' : 'selected'}')),
              OutlinedButton(key: const Key('mis-selclear'), onPressed: () => setState(_clearSel), child: const Text('Clear')),
            ]),
          ]),
        ),
      if (ed && list.isNotEmpty)
        CheckboxListTile(
          key: const Key('mis-chk-all'),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          dense: true,
          tristate: true,
          title: const Text('Select all rows on this page'),
          value: _selAll || pageAll ? true : (list.any((r) => _sel.contains(r['id'])) ? null : false),
          onChanged: (v) => setState(() {
            final on = !(_selAll || pageAll);
            if (_selAll && !on) _selAll = false;   // un-ticking the page leaves the "everything" mode
            for (final r in list) {
              on ? _sel.add((r['id'] as num).toInt()) : _sel.remove(r['id']);
            }
          }),
        ),
      const SizedBox(height: 6),
      if (list.isEmpty) const Padding(padding: EdgeInsets.symmetric(vertical: 30), child: Center(child: Text('No rows match.', style: TextStyle(color: _faint)))),
      for (final r in list) _rowCard(r, ed),
      const SizedBox(height: 8),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        OutlinedButton(key: const Key('mis-prev'), onPressed: d.i('page') <= 1 ? null : () => _setQ(mq.copyWith(page: mq.page - 1), clear: false), child: const Text('‹ Previous')),
        Text('Page ${d.i('page')} of ${d.i('pages')}', key: const Key('mis-page')),
        OutlinedButton(key: const Key('mis-next'), onPressed: d.i('page') >= d.i('pages') ? null : () => _setQ(mq.copyWith(page: mq.page + 1), clear: false), child: const Text('Next ›')),
      ]),
      const SizedBox(height: 10),
      Text.rich(TextSpan(children: [
        const WidgetSpan(child: Icon(Icons.circle, size: 9, color: _ordColor)),
        TextSpan(
            text: ' marks a row that came from a completed order in the portal. ${ed ? 'Every change is saved at once and shows for everybody (including HPCL) within seconds, and is in the next Excel download.' : canEdit ? 'Press Edit to change the figures.' : 'The figures are kept by Rohan Energy; you can download them any time.'}'),
      ]), style: const TextStyle(fontSize: 12, color: _muted)),
    ];
  }

  Widget _rowCard(Map<String, dynamic> r, bool ed) {
    final id = (r['id'] as num).toInt();
    String t(String k) => misText(r[k]);
    final sub = const TextStyle(fontSize: 12, color: _muted);
    final picked = _selAll || _sel.contains(id);
    return Card(
      key: Key('mis-row-$id'),
      margin: const EdgeInsets.only(top: 8),
      color: _flash.contains(id) ? const Color(0xFFDEF7EC) : null,
      child: InkWell(
        onTap: () => _openRow(r),
        child: Padding(
          padding: EdgeInsets.fromLTRB(ed ? 0 : 12, 8, 4, 8),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            if (ed)
              Checkbox(
                key: Key('mis-chk-$id'),
                value: picked,
                onChanged: (v) => setState(() {
                  if (_selAll) {
                    _selAll = false;   // one row un-ticked: back to the rows of this page
                    for (final x in rows) {
                      _sel.add((x['id'] as num).toInt());
                    }
                  }
                  v == true ? _sel.add(id) : _sel.remove(id);
                }),
              ),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  Text(misDate(t('d')), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                  if (r['src'] == 'order') const Padding(padding: EdgeInsets.only(left: 5), child: Tooltip(message: 'From a completed order', child: Icon(Icons.circle, size: 8, color: _ordColor))),
                  const SizedBox(width: 8),
                  Expanded(child: Text(t('t'), maxLines: 1, overflow: TextOverflow.ellipsis, style: sub)),
                  Text('${misFmt(r['e'])} EA · ${misFmt(r['v'])} L', style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                ]),
                Text(t('o'), style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13.5)),
                Text([t('s'), t('l')].where((x) => x.isNotEmpty).join(' · '), style: sub),
                Text([t('di'), t('st'), t('sa')].where((x) => x.isNotEmpty).join(' · '), style: sub),
                Text([t('ro'), t('z')].where((x) => x.isNotEmpty).join(' · '), style: sub),
                Text(t('i'), style: const TextStyle(fontSize: 12.5)),
              ]),
            ),
            if (ed) IconButton(key: Key('mis-del-$id'), tooltip: 'Delete this row', icon: const Icon(Icons.close, color: Color(0xFFC81E1E)), onPressed: () => _deleteRow(r)),
          ]),
        ),
      ),
    );
  }

  List<Widget> _pivots(J d, int sheet) {
    final pv = d.obj('pivots');
    if (!d.has('pivots')) return const [Padding(padding: EdgeInsets.all(30), child: Center(child: Text('Loading…', style: TextStyle(color: _faint))))];
    final narrow = MediaQuery.sizeOf(context).width < 700;
    return [
      if (sheet == 2) ...MisPivot.build(pv.obj('3'), const ['Zone', 'Regional Office'], 2, 'Volume in Litres Total', key: 'a', narrow: narrow),
      if (sheet == 3) ...MisPivot.build(pv.obj('4'), const ['Sales Area Name'], 1, 'Sales Area wise', key: 'b', narrow: narrow),
      if (sheet == 4) ...[
        ...MisPivot.build(pv.obj('6'), const ['Zone', 'State'], 2, 'Volume in Litres Zone wise', key: 'c', narrow: narrow),
        ...MisPivot.build(pv.obj('5'), const ['Item', 'State'], 2, 'Sum of Volume in Litres', key: 'd', narrow: narrow),
      ],
      const SizedBox(height: 10),
      Text.rich(TextSpan(children: [
        const TextSpan(text: 'These figures are calculated from the data sheet in litres, so they follow every change made there'),
        if (canEdit) ...[
          const TextSpan(text: ' — press Edit on the '),
          WidgetSpan(alignment: PlaceholderAlignment.baseline, baseline: TextBaseline.alphabetic, child: InkWell(key: const Key('mis-to-data'), onTap: () => _setSheet(1), child: const Text('Data', style: TextStyle(fontSize: 12, color: Color(0xFF1A56DB), decoration: TextDecoration.underline)))),
          const TextSpan(text: ' tab, change a cell and this sheet updates for everybody'),
        ],
        const TextSpan(text: '.'),
      ]), style: const TextStyle(fontSize: 12, color: _muted)),
    ];
  }
}

/// A pivot report (sheets 2-4): label columns, one column per month, Grand Total; subtotal and grand total rows in bold.
class MisPivot {
  static List<Widget> _cards(List<J> rows, List<int> months, int nl, String title, String key) => [
        Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
        Column(key: Key('mis-pivot-$key'), children: [
          for (final o in rows)
            () {
              final k = o.s('k');
              final bold = k == 'grand' || k == 'sub';
              final labels = o.strings('l');
              final cells = o.obj('c');
              final name = k == 'grand' ? 'Grand Total' : misText(labels.elementAtOrNull(k == 'sub' ? 0 : nl - 1));
              final over = !bold && nl > 1 ? misText(labels.firstOrNull) : '';
              return Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                decoration: BoxDecoration(
                    color: k == 'grand' ? const Color(0xFFE1EFFE) : (k == 'sub' ? const Color(0xFFF3F4F6) : Colors.white),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFFE5E7EB))),
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  if (over.isNotEmpty) Text(over, style: const TextStyle(fontSize: 11, color: _faint)),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(child: Text(name, style: TextStyle(fontSize: 13, fontWeight: bold ? FontWeight.w700 : FontWeight.w600))),
                    const SizedBox(width: 8),
                    Text('${misFmt(o['t'])} L', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
                  ]),
                  const SizedBox(height: 8),
                  LayoutBuilder(builder: (_, box) {
                    final cols = box.maxWidth >= 520 ? 6 : 4;
                    final w = (box.maxWidth - (cols - 1) * 6) / cols;
                    return Wrap(spacing: 6, runSpacing: 6, children: [
                      for (final m in months)
                        Container(
                          width: w,
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                          decoration: BoxDecoration(color: bold ? Colors.white : const Color(0xFFF9FAFB), borderRadius: BorderRadius.circular(6)),
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            Text(misMon[m - 1], style: const TextStyle(fontSize: 10, color: _faint, fontWeight: FontWeight.w600)),
                            FittedBox(fit: BoxFit.scaleDown, child: Text(misFmt(cells['$m']).isEmpty ? '–' : misFmt(cells['$m']), maxLines: 1, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF374151)))),
                          ]),
                        ),
                    ]);
                  }),
                ]),
              );
            }(),
        ]),
      ];

  static List<Widget> build(J p, List<String> left, int nl, String title, {required String key, bool narrow = false}) {
    final rows = p.list('rows');
    final months = [for (final m in (p.m['months'] as List? ?? const [])) (m as num).toInt()];
    if (!p.has('rows') || rows.isEmpty || rows.length == 1 && months.isEmpty) {
      return [const Padding(padding: EdgeInsets.symmetric(vertical: 24), child: Center(child: Text('No data yet.', style: TextStyle(color: _faint))))];
    }
    // a phone shows each line as a card with its months underneath: nothing to swipe sideways for
    if (narrow) return _cards(rows, months, nl, title, key);
    const head = TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF374151));
    Widget c(String t, {bool right = false, TextStyle? style}) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          child: Text(t, textAlign: right ? TextAlign.right : TextAlign.left, style: style ?? const TextStyle(fontSize: 12)),
        );
    final widths = <int, TableColumnWidth>{
      for (var i = 0; i < nl; i++) i: FixedColumnWidth(nl == 1 ? 190 : (i == 0 ? 130 : 170)),
      for (var i = 0; i < months.length; i++) nl + i: const FixedColumnWidth(84),
      nl + months.length: const FixedColumnWidth(100),
    };
    return [
      Padding(padding: const EdgeInsets.only(top: 14, bottom: 6), child: Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600))),
      SingleChildScrollView(
        key: Key('mis-pivot-$key'),
        scrollDirection: Axis.horizontal,
        child: Table(
          columnWidths: widths,
          border: const TableBorder(horizontalInside: BorderSide(color: Color(0xFFF3F4F6))),
          children: [
            TableRow(decoration: const BoxDecoration(color: Color(0xFFF9FAFB)), children: [
              for (final l in left) c(l, style: head),
              for (final m in months) c(misMon[m - 1], right: true, style: head),
              c('Grand Total', right: true, style: head),
            ]),
            for (final o in rows)
              () {
                final k = o.s('k');
                final bold = k == 'grand' || k == 'sub';
                final st = TextStyle(fontSize: 12, fontWeight: bold ? FontWeight.w700 : FontWeight.w400);
                final labels = o.strings('l');
                final cells = o.obj('c');
                return TableRow(
                  decoration: BoxDecoration(color: k == 'grand' ? const Color(0xFFE1EFFE) : (k == 'sub' ? const Color(0xFFF3F4F6) : null)),
                  children: [
                    for (var i = 0; i < nl; i++)
                      c(k == 'grand' ? (i == 0 ? 'Grand Total' : '') : (k == 'sub' ? (i == 0 ? misText(labels.firstOrNull) : '') : misText(labels.elementAtOrNull(i))), style: st),
                    for (final m in months) c(misFmt(cells['$m']), right: true, style: st),
                    c(misFmt(o['t']), right: true, style: st.copyWith(fontWeight: FontWeight.w700)),
                  ],
                );
              }(),
          ],
        ),
      ),
    ];
  }
}

/// One data row: every field; in Edit mode a tap on a field changes it (saved at once, like a cell on the web).
class MisRowSheet extends StatefulWidget {
  const MisRowSheet({super.key, required this.row, required this.editable, required this.lists, required this.page});
  final Map<String, dynamic> row;
  final bool editable;
  final Map<String, List<String>> lists;
  final MisPageState page;
  @override
  State<MisRowSheet> createState() => _MisRowSheetState();
}

class _MisRowSheetState extends State<MisRowSheet> {
  late Map<String, dynamic> r = widget.row;
  String? _savingKey;

  String _shown(String k, String kind) {
    final v = r[k];
    if (kind == 'date') return misDate('${v ?? ''}');
    if (kind == 'num') return misFmt(v);
    return misText(v);
  }

  Future<void> _editField(String k, String label, String kind, String? list) async {
    String? input;
    if (kind == 'date') {
      final cur = DateTime.tryParse('${r['d'] ?? ''}') ?? DateTime.now();
      final d = await showDatePicker(context: context, initialDate: cur, firstDate: DateTime(2000), lastDate: DateTime(2100), helpText: label);
      if (d == null) return;
      input = '${d.year}-${'${d.month}'.padLeft(2, '0')}-${'${d.day}'.padLeft(2, '0')}';
    } else {
      input = await showDialog<String>(context: context, builder: (_) => _FieldDialog(label: label, kind: kind, value: r[k] == null ? '' : '${r[k]}', options: list == null ? const [] : widget.lists[list] ?? const []));
      if (input == null) return;
    }
    setState(() => _savingKey = k);
    final saved = await widget.page.saveField(r, k, input);
    if (!mounted) return;
    setState(() {
      _savingKey = null;
      if (saved != null) r = saved;
    });
  }

  @override
  Widget build(BuildContext context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .8,
        maxChildSize: .95,
        builder: (ctx, sc) => ListView(controller: sc, key: const Key('mis-row-sheet'), padding: const EdgeInsets.fromLTRB(16, 14, 16, 32), children: [
          Text(misText(r['o']).isEmpty ? 'Row' : misText(r['o']), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
          Text(widget.editable ? 'Tap a field to change it: it is saved at once.' : (r['src'] == 'order' ? 'From a completed order in the portal.' : 'MIS row'),
              style: const TextStyle(fontSize: 12, color: _muted)),
          const SizedBox(height: 8),
          for (final (k, label, kind, list) in misCols)
            ListTile(
              key: Key('mis-field-$k'),
              contentPadding: EdgeInsets.zero,
              dense: true,
              title: Text(label, style: const TextStyle(fontSize: 11.5, color: _muted)),
              subtitle: Text(_shown(k, kind).isEmpty ? '—' : _shown(k, kind), style: const TextStyle(fontSize: 14, color: Color(0xFF111827))),
              trailing: _savingKey == k ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)) : (widget.editable ? const Icon(Icons.edit_outlined, size: 18) : null),
              onTap: widget.editable && _savingKey == null ? () => _editField(k, label, kind, list) : null,
            ),
        ]),
      );
}

class _FieldDialog extends StatefulWidget {
  const _FieldDialog({required this.label, required this.kind, required this.value, required this.options});
  final String label, kind, value;
  final List<String> options;
  @override
  State<_FieldDialog> createState() => _FieldDialogState();
}

class _FieldDialogState extends State<_FieldDialog> {
  late final _c = TextEditingController(text: widget.value)..selection = TextSelection(baseOffset: 0, extentOffset: widget.value.length);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final num = widget.kind == 'num';
    final hits = widget.options.where((o) => _c.text.trim().isEmpty || (o.toLowerCase().contains(_c.text.trim().toLowerCase()) && o != _c.text)).take(30).toList();
    return AlertDialog(
      title: Text(widget.label, style: const TextStyle(fontSize: 15)),
      content: SizedBox(
        width: 360,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            key: const Key('mis-field-input'),
            controller: _c,
            autofocus: true,
            maxLength: num ? null : 200,
            keyboardType: num ? const TextInputType.numberWithOptions(decimal: true) : TextInputType.text,
            decoration: const InputDecoration(border: OutlineInputBorder(), isDense: true),
            onChanged: (_) => setState(() {}),
            onSubmitted: (v) => Navigator.pop(context, v),
          ),
          if (hits.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 200),
              child: ListView(shrinkWrap: true, children: [
                for (final o in hits) ListTile(dense: true, title: Text(misText(o)), onTap: () => Navigator.pop(context, o)),
              ]),
            ),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(key: const Key('mis-field-save'), onPressed: () => Navigator.pop(context, _c.text), child: const Text('Save')),
      ],
    );
  }
}
