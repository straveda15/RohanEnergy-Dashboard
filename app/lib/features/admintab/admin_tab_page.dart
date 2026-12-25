import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../admin/admin_widgets.dart' show SectionCard, confirmDialog;
import '../dash/dash_data.dart';
import '../dash/dash_page.dart' show DashFilterBar;
import '../dash/dash_widgets.dart' show RecordBody, StateBadge, rawColWidth;
import '../entry/entry_data.dart';
import '../entry/entry_form.dart';
import '../shell/live_updates.dart' show pollIntervalProvider;
import 'admin_tab_misc.dart';
import 'admin_tab_users.dart';

const _muted = Color(0xFF6B7280);
const _faint = Color(0xFF9CA3AF);
const _red = Color(0xFFE02424);
const _blue = Color(0xFF1A56DB);

/// The Admin tab (the Rohan Energy Super Admin), as index.html's: "Add single entry" with its queue (each entry becomes an MIS row),
/// "All entries" under the shared filters (edit, delete, note, tick rows and set their order / payment status), the user account manager
/// with column permissions, the monthly targets and the activity log. (The web hides its "Working month", "Upload Excel data" and
/// "Pending approvals" boxes since 16 Nov 2026; so does the app.)
class AdminTabPage extends ConsumerStatefulWidget {
  const AdminTabPage({super.key});
  @override
  ConsumerState<AdminTabPage> createState() => _AdminTabPageState();
}

class _AdminTabPageState extends ConsumerState<AdminTabPage> {
  J? _form, _view;
  Object? _error;
  EntryFormController? _c;
  final _queue = <Entry>[];
  final _sel = <Object>{};
  int _limit = 300;
  bool _busy = false, _again = false, _adding = false;
  Timer? _poll;
  final _users = GlobalKey<AdminUsersCardState>();
  final _audit = GlobalKey<AuditCardState>();

  EntryRepository get _repo => ref.read(entryRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _loadForm();
    _loadView();
    // the web redraws the table when the sales rows change (its 60 s check)
    if (ref.read(pollIntervalProvider) != null) _poll = Timer.periodic(const Duration(seconds: 60), (_) => _check());
  }

  @override
  void dispose() {
    _poll?.cancel();
    _c?.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> _loadForm() async {
    try {
      final f = await _repo.form('admin');
      if (!mounted) return;
      setState(() {
        _form = f;
        if (_c == null) {
          _c = EntryFormController(admin: true, form: f);
        } else {
          _c!.setForm(f);
        }
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _loadView() async {
    if (_busy) {
      _again = true;
      return;
    }
    _busy = true;
    try {
      final v = await _repo.adminView(ref.read(dashFiltersProvider), limit: _limit);
      if (!mounted) return;
      setState(() {
        _view = v;
        _error = null;
        final ids = {for (final x in (v.m['ids'] as List? ?? const [])) x};
        _sel.removeWhere((id) => !ids.contains(id));
      });
    } catch (e) {
      if (mounted && _view == null) setState(() => _error = e);
      if (mounted && _view != null) _toast('Could not load the entries: ${ErrorView.messageOf(e)}');
    } finally {
      _busy = false;
      if (_again && mounted) {
        _again = false;
        _loadView();
      }
    }
  }

  Future<void> _check() async {
    final cur = _view?.s('sig');
    if (!mounted || cur == null || !(ModalRoute.of(context)?.isCurrent ?? true)) return;
    try {
      final s = await ref.read(dashRepositoryProvider).sig(ref.read(dashFiltersProvider));
      if (mounted && s.isNotEmpty && s != cur) {
        _loadView();
        _loadForm();
      }
    } catch (_) {}
  }

  // ── Add single entry ──
  void _addToQueue() {
    final (row, err) = _c!.read();
    if (row == null) return _toast(err!);
    setState(() => _queue.add(row));
    _c!.clear();
    _toast('Added to queue (${_queue.length} entries)');
  }

  /// submitAdminQueue: each entry becomes an MIS row; an entry that could not be saved stays in the queue
  Future<void> _submitQueue() async {
    if (_queue.isEmpty) return _toast('Queue is empty');
    if (_adding) return;
    setState(() => _adding = true);
    var ok = 0, fail = 0;
    var why = '';
    final left = <Entry>[];
    for (final row in _queue) {
      try {
        await _repo.add(row);
        ok++;
      } on ApiException catch (e) {
        fail++;
        left.add(row);
        why = e.message;
      } catch (_) {
        fail++;
        left.add(row);
      }
    }
    if (!mounted) return;
    setState(() {
      _queue
        ..clear()
        ..addAll(left);
      _adding = false;
    });
    if (ok > 0) {
      _loadView();
      _loadForm();
    }
    _toast('$ok entr${ok == 1 ? 'y' : 'ies'} added to the MIS${fail > 0 ? ' ($fail failed${why.isNotEmpty ? ': $why' : ''})' : ''}');
  }

  // ── All entries ──
  List<J> get _rows => _view?.list('rows') ?? const [];
  List<Object> get _ids => [for (final x in (_view?.m['ids'] as List? ?? const [])) if (x != null) x as Object];

  Future<void> _note(J r) async {
    final v = await textDialog(context,
        title: 'Note — ${r.s('outlet')}', body: 'Add an internal note for this entry (${r.obj('row').s('date')}).', placeholder: 'Type your note here...',
        button: 'Save Note', initial: r.s('notes'), multiline: true);
    if (v == null || !mounted) return;
    try {
      if (r.m['id'] != null) await _repo.saveNote(r.m['id'] as Object, v);
      if (!mounted) return;
      _toast(v.isNotEmpty ? 'Note saved' : 'Note cleared');
      _loadView();
    } catch (_) {
      if (mounted) _toast('Error saving note');
    }
  }

  /// startEdit / saveEdit: the visible columns can be changed
  Future<void> _edit(J r) async {
    final e = _form!.obj('edit');
    final d = r.obj('row');
    final cols = _view!.list('cols').map((c) => c.s('key')).toSet();
    String s(String k) => d.m[k] == null ? '' : '${d.m[k]}';
    String dash(String k) => s(k).isEmpty ? '---' : s(k);
    final all = <EditField>[
      EditField('date', 'Date', s('date'), date: true),
      EditField('outlet', 'Outlet', s('outlet')),
      EditField('roCode', 'RO Code', s('roCode')),
      EditField('district', 'District', s('district')),
      EditField('state', 'State', s('state'), options: withCur(e.strings('states'), d.m['state'])),
      EditField('salesArea', 'Sales Area', s('salesArea')),
      EditField('ro', 'Regional Office', s('ro'), options: withCur(e.strings('ros'), d.m['ro'])),
      EditField('zone', 'Zone', s('zone'), options: withCur(e.strings('zones'), d.m['zone'])),
      EditField('item', 'Item', s('item'), options: withCur(e.strings('items'), d.m['item'])),
      EditField('ea', 'EA', s('ea'), number: true),
      EditField('vol', 'Vol (L)', s('vol'), number: true),
      EditField('orderStatus', 'Order Status', dash('orderStatus'), options: e.strings('order_status')),
      EditField('invoiceNo', 'Invoice No.', dash('invoiceNo')),
      EditField('invoiceAmount', 'Invoice Amt', dash('invoiceAmount')),
      EditField('submittedHpcl', 'Sub. to HPCL', dash('submittedHpcl')),
      EditField('emailDate', 'Email Date', dash('emailDate')),
      EditField('vssDate', 'VSS Date', dash('vssDate')),
      EditField('paymentStatus', 'Payment Status', dash('paymentStatus'), options: e.strings('payment_status')),
      EditField('tataPayDate', 'TATA Pay Date', dash('tataPayDate')),
    ];
    final v = await editSheet(context, title: 'Edit entry — ${r.s('outlet')}', fields: [for (final f in all) if (cols.contains(f.key)) f]);
    if (v == null || !mounted) return;
    String? g(String k) => v[k]?.trim();
    num? gn(String k) => v.containsKey(k) ? orZero(jsParseInt(v[k])) : null;
    final date = (g('date') ?? '').isNotEmpty ? g('date')! : s('date');
    final outlet = (g('outlet') ?? '').isNotEmpty ? g('outlet')! : s('outlet');
    final vol = gn('vol') ?? (d.m['vol'] as num?) ?? 0;
    if (date.isEmpty || outlet.isEmpty || vol == 0) return _toast('Date, outlet and volume are required');
    final row = <String, Object?>{
      ...d.m,
      for (final k in entryKeys) if (v.containsKey(k)) k: k == 'ea' || k == 'vol' ? gn(k) : g(k),
      'date': date, 'outlet': outlet, 'vol': vol,
      'month': date.length >= 7 ? date.substring(0, 7) : date, 'day': orZero(jsParseInt(date.split('-').elementAtOrNull(2))),
    };
    try {
      if (r.m['id'] != null) await _repo.update(r.m['id'] as Object, row);
      if (!mounted) return;
      _toast('Entry updated');
    } on ApiException catch (e) {
      if (mounted) _toast('DB error: ${e.message}');
    }
    _loadView();
  }

  Future<void> _delete(J r) async {
    final ok = await confirmDialog(context, 'Delete entry', 'This entry will be permanently removed from the database.', 'Delete', danger: true);
    if (!ok || !mounted) return;
    try {
      if (r.m['id'] != null) await _repo.delete(r.m['id'] as Object);
      if (!mounted) return;
      _sel.remove(r.m['id']);
      _toast('Entry deleted');
    } on ApiException catch (e) {
      if (mounted) _toast('DB error: ${e.message}');
    }
    _loadView();
  }

  /// applyBulkUpdate: the field set on every ticked row (each row is saved with all its values)
  Future<void> _bulk(String field, String value) async {
    if (_sel.isEmpty) return;
    var rows = {for (final r in _rows) r.m['id']: r};
    if (_sel.any((id) => !rows.containsKey(id))) {
      // some ticked rows are not on the screen yet: their values first
      try {
        final all = await _repo.adminView(ref.read(dashFiltersProvider), limit: 1000000000);
        rows = {for (final r in all.list('rows')) r.m['id']: r};
      } catch (e) {
        if (mounted) _toast(ErrorView.messageOf(e));
        return;
      }
    }
    var ok = 0, fail = 0;
    for (final id in [..._sel]) {
      final r = rows[id];
      if (r == null) continue;
      try {
        await _repo.update(id, {...r.obj('row').m, field: value});
        ok++;
      } catch (_) {
        fail++;
      }
    }
    if (!mounted) return;
    setState(_sel.clear);
    _toast('$ok rows updated${fail > 0 ? ' ($fail failed)' : ''}');
    _loadView();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<DashFilters>(dashFiltersProvider, (a, b) {
      if (a != b) {
        _limit = 300;
        _loadView();
      }
    });
    final c = _c, v = _view;
    if (c == null || v == null) {
      return _error != null
          ? ErrorView(message: ErrorView.messageOf(_error!), onRetry: () {
              _loadForm();
              _loadView();
            })
          : const LoadingView();
    }
    return RefreshIndicator(
      onRefresh: () async {
        await Future.wait([_loadForm(), _loadView()]);
        _users.currentState?.reload();
        _audit.currentState?.reload();
      },
      child: ListView(key: const Key('admin'), padding: const EdgeInsets.fromLTRB(12, 0, 12, 32), children: [
        SectionCard(title: 'Add single entry', children: [
          const SizedBox(height: 6),
          EntryFields(c: c, repo: _repo, prefix: 'a'),
          const SizedBox(height: 12),
          Align(alignment: Alignment.centerLeft, child: FilledButton(key: const Key('admin-add-queue'), onPressed: _addToQueue, child: const Text('+ Add to Queue'))),
        ]),
        if (_queue.isNotEmpty)
          SectionCard(title: 'Queued entries (${_queue.length})', children: [
            QueueList(rows: _queue, prefix: 'admin', onRemove: (i) => setState(() => _queue.removeAt(i))),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              FilledButton(key: const Key('admin-queue-submit'), onPressed: _adding ? null : _submitQueue, child: const Text('✓ Add All Entries')),
              OutlinedButton(key: const Key('admin-queue-clear'), onPressed: () => setState(_queue.clear), child: const Text('Clear All')),
            ]),
          ]),
        _entries(v),
        AdminUsersCard(key: _users, form: _form!),
        TargetsCard(form: _form!),
        AuditCard(key: _audit),
      ]),
    );
  }

  Widget _entries(J v) {
    final cols = v.list('cols');
    final rows = _rows;
    final ids = _ids;
    final allOn = ids.isNotEmpty && _sel.length == ids.length;
    final width = cols.fold<double>(0, (t, c) => t + rawColWidth(c.s('key')) + 12) + 36 + 120;
    final more = v.sn('more_text');
    Widget cell(J r, int i, String k) {
      final t = r.strings('cells').elementAtOrNull(i) ?? '';
      final right = k == 'ea' || k == 'vol' || k == 'invoiceAmount';
      final Widget child = switch (k) {
        'state' => Align(alignment: Alignment.centerLeft, child: StateBadge(t, r.s('state_class'))),
        'vol' => Text(t, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
        'roCode' || 'zone' => Text(t, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: _faint)),
        _ => Text(t, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)),
      };
      return Container(width: rawColWidth(k), margin: const EdgeInsets.only(right: 12), alignment: right ? Alignment.centerRight : Alignment.centerLeft, child: child);
    }

    Widget line(int i) {
      if (i == rows.length) {
        return Container(
          key: const Key('admin-more'),
          color: const Color(0xFFF9FAFB),
          padding: const EdgeInsets.all(10),
          child: Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
            Text(more!, style: const TextStyle(color: _muted, fontSize: 12)),
            OutlinedButton(key: const Key('admin-more-500'), onPressed: () {
              _limit += 500;
              _loadView();
            }, child: const Text('Show 500 more')),
            OutlinedButton(key: const Key('admin-more-all'), onPressed: () {
              _limit = 1000000000;
              _loadView();
            }, child: const Text('Show all')),
          ]),
        );
      }
      final r = rows[i];
      final id = r.m['id'];
      return Container(
        key: Key('admin-row-$i'),
        padding: const EdgeInsets.symmetric(vertical: 2),
        decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF3F4F6)))),
        child: Row(children: [
          SizedBox(
            width: 36,
            child: Checkbox(
              key: Key('admin-tick-$i'),
              value: _sel.contains(id),
              visualDensity: VisualDensity.compact,
              onChanged: id == null ? null : (on) => setState(() => on == true ? _sel.add(id as Object) : _sel.remove(id)),
            ),
          ),
          for (final (ci, c) in cols.indexed) cell(r, ci, c.s('key')),
          IconButton(
            key: Key('admin-note-$i'),
            tooltip: r.s('notes').isNotEmpty ? r.s('notes') : 'Add note',
            visualDensity: VisualDensity.compact,
            icon: Icon(Icons.description_outlined, size: 18, color: r.s('notes').isNotEmpty ? _blue : const Color(0xFFD1D5DB)),
            onPressed: () => _note(r),
          ),
          IconButton(key: Key('admin-edit-$i'), tooltip: 'Edit', visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 18), onPressed: () => _edit(r)),
          IconButton(key: Key('admin-delete-$i'), tooltip: 'Delete', visualDensity: VisualDensity.compact, icon: const Icon(Icons.close, size: 18, color: _red), onPressed: () => _delete(r)),
        ]),
      );
    }

    final n = rows.length + (more == null ? 0 : 1);
    // a phone shows each entry as a card with its actions underneath; a wide screen keeps the web's table
    final narrow = MediaQuery.sizeOf(context).width < 700;
    Widget entryCard(int i) {
      if (i == rows.length) return line(i);
      final r = rows[i];
      final id = r.m['id'];
      return Container(
        key: Key('admin-row-$i'),
        margin: const EdgeInsets.only(bottom: 8),
        decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFE5E7EB))),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Checkbox(
            key: Key('admin-tick-$i'),
            value: _sel.contains(id),
            visualDensity: VisualDensity.compact,
            onChanged: id == null ? null : (on) => setState(() => on == true ? _sel.add(id as Object) : _sel.remove(id)),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(0, 9, 10, 2),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                RecordBody(cols: cols, cells: r.strings('cells'), stateClass: r.s('state_class')),
                Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                  IconButton(
                    key: Key('admin-note-$i'),
                    tooltip: r.s('notes').isNotEmpty ? r.s('notes') : 'Add note',
                    visualDensity: VisualDensity.compact,
                    icon: Icon(Icons.description_outlined, size: 19, color: r.s('notes').isNotEmpty ? _blue : _faint),
                    onPressed: () => _note(r),
                  ),
                  IconButton(key: Key('admin-edit-$i'), tooltip: 'Edit', visualDensity: VisualDensity.compact, icon: const Icon(Icons.edit_outlined, size: 19), onPressed: () => _edit(r)),
                  IconButton(key: Key('admin-delete-$i'), tooltip: 'Delete', visualDensity: VisualDensity.compact, icon: const Icon(Icons.delete_outline, size: 19, color: _red), onPressed: () => _delete(r)),
                ]),
              ]),
            ),
          ),
        ]),
      );
    }

    final cards = Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        Checkbox(
          key: const Key('admin-tick-all'),
          value: allOn,
          visualDensity: VisualDensity.compact,
          onChanged: (on) => setState(() {
            _sel.clear();
            if (on == true) _sel.addAll(ids);
          }),
        ),
        const Text('Select all', style: TextStyle(fontSize: 12.5, color: _muted)),
      ]),
      SizedBox(
        height: rows.isEmpty ? 90 : 520,
        child: rows.isEmpty
            ? const Center(child: Text('No records for this selection', style: TextStyle(color: _faint)))
            : ListView.builder(key: const Key('admin-list'), itemCount: n, itemBuilder: (_, i) => entryCard(i)),
      ),
    ]);
    final table = SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: SizedBox(
        width: math.max(width, MediaQuery.sizeOf(context).width - 50),
        height: rows.isEmpty ? 90 : 460,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            color: const Color(0xFFF9FAFB),
            height: 38,
            child: Row(children: [
              SizedBox(
                width: 36,
                child: Checkbox(
                  key: const Key('admin-tick-all'),
                  value: allOn,
                  visualDensity: VisualDensity.compact,
                  onChanged: (on) => setState(() {
                    _sel.clear();
                    if (on == true) _sel.addAll(ids);
                  }),
                ),
              ),
              for (final c in cols)
                Container(
                  width: rawColWidth(c.s('key')),
                  margin: const EdgeInsets.only(right: 12),
                  alignment: Alignment.centerLeft,
                  child: Text(c.s('label'), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _muted)),
                ),
              const Text('Actions', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: _muted)),
            ]),
          ),
          Expanded(
            child: rows.isEmpty
                ? const Center(child: Text('No records for this selection', style: TextStyle(color: _faint)))
                : ListView.builder(key: const Key('admin-list'), itemCount: n, itemBuilder: (_, i) => line(i)),
          ),
        ]),
      ),
    );
    return SectionCard(
      title: 'All entries ${v.s('month_label')}',
      trailing: Text(v.s('count_text'), key: const Key('admin-count'), style: const TextStyle(fontSize: 11, color: _faint)),
      sub: 'Tap ✎ to edit any row',
      children: [
        DashFilterBar(filters: v.obj('filters')),
        if (_busy) const LinearProgressIndicator(minHeight: 2),
        if (_sel.isNotEmpty) BulkBar(count: _sel.length, bulk: _form!.obj('bulk'), onApply: _bulk, onClear: () => setState(_sel.clear)),
        const SizedBox(height: 6),
        narrow ? cards : table,
      ],
    );
  }
}
