import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../admin/admin_widgets.dart' show SectionCard, confirmDialog;
import '../files/file_source.dart';
import 'entry_data.dart';
import 'entry_form.dart';
import 'entry_notice.dart';

const _muted = Color(0xFF6B7280);
const _faint = Color(0xFF9CA3AF);
const _red = Color(0xFFE02424);
const _blue = Color(0xFF1A56DB);

/// A status pill of My submissions (index.html .status-pill)
class StatusPill extends StatelessWidget {
  const StatusPill(this.status, {super.key});
  final String status;
  @override
  Widget build(BuildContext context) {
    final (bg, fg) = switch (status) {
      'approved' => (const Color(0xFFE8F5F0), const Color(0xFF065F46)),
      'rejected' => (const Color(0xFFFDE8E8), const Color(0xFFE02424)),
      _ => (const Color(0xFFFEF3C7), const Color(0xFF92400E)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Text(status.toUpperCase(), style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}

/// The Data Entry tab (Data Entry operators): a new sales entry goes into a queue, the queue (or the rows of an uploaded Excel / CSV file) is
/// submitted for the admin's approval, and "My submissions" lists what was sent with its status: pending entries can be changed or deleted,
/// rejected ones fixed (sent again) or deleted. Templates keep an outlet's details. As index.html's Data Entry tab.
class DataEntryPage extends ConsumerStatefulWidget {
  const DataEntryPage({super.key});
  @override
  ConsumerState<DataEntryPage> createState() => _DataEntryPageState();
}

class _DataEntryPageState extends ConsumerState<DataEntryPage> {
  J? _form;
  Object? _error;
  EntryFormController? _c;
  final _queue = <Entry>[];
  List<Entry> _upload = [];
  List<bool> _dup = [];
  List<J>? _mine;
  List<Map<String, Object?>> _tpls = [];
  int? _tpl;
  bool _sending = false;

  EntryRepository get _repo => ref.read(entryRepositoryProvider);

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _c?.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m), duration: const Duration(seconds: 3)));

  Future<void> _load() async {
    try {
      final f = await _repo.form('entry');
      final t = await ref.read(entryTemplatesProvider).load();
      if (!mounted) return;
      setState(() {
        _form = f;
        _error = null;
        _tpls = t;
        if (_c == null) {
          _c = EntryFormController(admin: false, form: f);
        } else {
          _c!.setForm(f);
        }
      });
      _loadMine();
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// loadMyPending: the list, and a message when some were rejected
  Future<void> _loadMine() async {
    try {
      final rows = await _repo.myPending();
      if (!mounted) return;
      setState(() => _mine = rows);
      final rej = rows.where((d) => d.s('status') == 'rejected').toList();
      if (rej.isNotEmpty) {
        final reasons = [for (final d in rej) if (d.s('rejection_reason').isNotEmpty) d.s('rejection_reason')];
        final title = rej.length == 1 ? 'Submission rejected' : '${rej.length} submissions rejected';
        final body = reasons.isNotEmpty
            ? 'Reason: ${reasons.first}${reasons.length > 1 ? '\nand ${reasons.length - 1} more — see table below' : ''}'
            : 'Check your submissions below for details.';
        EntryNotice.show(context, '$title\n$body', red: true);   // the web's notif-popup, apart from the toasts
      }
    } on ApiException catch (e) {
      if (mounted) _toast('Error loading submissions: ${e.message}');
    }
  }

  // ── the form and the queue ──
  Future<void> _addToQueue() async {
    final (row, err) = _c!.read();
    if (row == null) return _toast(err!);
    var dup = false;
    try {
      dup = (await _repo.dup([row])).first;
    } catch (_) {}
    if (!mounted) return;
    setState(() => _queue.add(row));
    _c!.clear();
    _toast('Added to queue (${_queue.length} entries)${dup ? ' ⚠ duplicate warning' : ''}');
  }

  Future<void> _editQueued(int i) async {
    final d = _queue[i], qe = _form!.obj('queue_edit');
    String s(String k) => '${d[k] ?? ''}';
    final v = await editSheet(context, title: 'Edit queued entry', fields: [
      EditField('date', 'Date', s('date'), date: true),
      EditField('outlet', 'Outlet', s('outlet')),
      EditField('district', 'District', s('district')),
      EditField('state', 'State', s('state'), options: qe.strings('states')),
      EditField('ro', 'RO', s('ro'), options: qe.strings('ros')),
      EditField('zone', 'Zone', s('zone'), options: qe.strings('zones')),
      EditField('item', 'Item', s('item'), options: qe.strings('items')),
      EditField('ea', 'EA', s('ea'), number: true),
      EditField('vol', 'Vol (L)', s('vol'), number: true),
    ]);
    if (v == null || !mounted) return;
    // saveQueueEdit
    final date = v['date']!.trim();
    setState(() => _queue[i] = {
          ...d,
          'date': date, 'outlet': v['outlet']!.trim(), 'district': v['district']!.trim(), 'state': v['state'], 'ro': v['ro'], 'zone': v['zone'], 'item': v['item'],
          'ea': orZero(jsParseInt(v['ea'])), 'vol': orZero(jsParseInt(v['vol'])),
          'month': date.length >= 7 ? date.substring(0, 7) : date, 'day': orZero(jsParseInt(date.split('-').elementAtOrNull(2))),
        });
    _toast('Entry updated');
  }

  /// submitEntryQueue / submitEntryUpload: each entry to add_pending; the list is emptied, My submissions reloaded
  Future<void> _submit(List<Entry> rows, void Function() empty) async {
    if (_sending) return;
    setState(() => _sending = true);
    var ok = 0, fail = 0;
    for (final r in rows) {
      try {
        await _repo.addPending(r);
        ok++;
      } catch (_) {
        fail++;
      }
    }
    if (!mounted) return;
    setState(() {
      empty();
      _sending = false;
    });
    _loadMine();
    _toast('$ok entries submitted for approval${fail > 0 ? ' ($fail failed)' : ''}');
  }

  Future<void> _submitQueue() async {
    if (_queue.isEmpty) return _toast('Queue is empty');
    await _submit([..._queue], _queue.clear);
  }

  // ── templates ──
  Future<void> _saveTpl() async {
    final t = _c!.template();
    if (t == null) return _toast('Fill in at least the outlet name to save a template');
    final all = [..._tpls, t];
    await ref.read(entryTemplatesProvider).save(all);
    if (!mounted) return;
    setState(() {
      _tpls = all;
      _tpl = null;
    });
    _toast('Template "${t['name']}" saved');
  }

  void _loadTpl(int? i) {
    setState(() => _tpl = i);
    if (i == null || i >= _tpls.length) return;
    _c!.loadTemplate(_tpls[i]);
    _toast('Template loaded — just fill date & volume');
  }

  Future<void> _deleteTpl() async {
    final i = _tpl;
    if (i == null || i >= _tpls.length) return;
    final name = '${_tpls[i]['name'] ?? ''}';
    final all = [..._tpls]..removeAt(i);
    await ref.read(entryTemplatesProvider).save(all);
    if (!mounted) return;
    setState(() {
      _tpls = all;
      _tpl = null;
    });
    _toast('Template "$name" deleted');
  }

  // ── upload ──
  Future<void> _pickFile() async {
    final f = await ref.read(fileSourceProvider).document(['xlsx', 'xls', 'csv']);
    if (f == null || !mounted) return;
    try {
      final j = await _repo.readUpload(f.name, f.bytes);
      if (!mounted) return;
      if (j.has('error')) return _toast(j.s('error'));
      setState(() {
        _upload = [for (final r in j.list('rows')) Map<String, Object?>.of(r.m)];
        _dup = [for (final x in (j.m['dup'] as List? ?? const [])) x == true];
      });
      _toast(j.s('message'));
    } on ApiException catch (e) {
      if (mounted) _toast(e.message);
    }
  }

  Future<void> _editUploadRow(int i) async {
    final d = _upload[i];
    String s(String k) => '${d[k] ?? ''}';
    const labels = {'date': 'Date', 'outlet': 'Outlet', 'roCode': 'RO Code', 'district': 'District', 'state': 'State', 'salesArea': 'Sales Area', 'ro': 'RO', 'zone': 'Zone',
      'item': 'Item', 'ea': 'EA', 'vol': 'Vol (L)', 'orderStatus': 'Order Status', 'invoiceNo': 'Invoice No.', 'invoiceAmount': 'Invoice Amt', 'submittedHpcl': 'Sub. HPCL',
      'emailDate': 'Email Date', 'vssDate': 'VSS Date', 'paymentStatus': 'Pay Status', 'tataPayDate': 'TATA Pay'};
    final v = await editSheet(context, title: 'Edit row', fields: [
      // (the status / invoice / date boxes show --- when empty, as the web's editor)
      for (final k in entryKeys) EditField(k, labels[k]!, entryKeys.indexOf(k) > 10 && s(k).isEmpty ? '---' : s(k), number: k == 'ea' || k == 'vol'),
    ]);
    if (v == null || !mounted) return;
    // saveUploadEdit
    final date = v['date']!.trim();
    final row = <String, Object?>{
      ...d,
      for (final k in entryKeys) k: k == 'ea' || k == 'vol' ? orZero(jsParseInt(v[k])) : v[k]!.trim(),
      'month': date.length >= 7 ? date.substring(0, 7) : date,
      'day': orZero(jsParseInt(date.split('-').elementAtOrNull(2))),
    };
    setState(() => _upload[i] = row);
    _toast('Entry updated');
    try {
      final dup = (await _repo.dup([row])).first;
      if (mounted && i < _dup.length && identical(_upload.elementAtOrNull(i), row)) setState(() => _dup[i] = dup);
    } catch (_) {}
  }

  Future<void> _submitUpload() async {
    if (_upload.isEmpty) return _toast('No data to submit');
    final ok = await confirmDialog(context, 'Submit ${_upload.length} entries', 'These entries will be sent to the admin for approval.', 'Submit All');
    if (!ok || !mounted) return;
    await _submit([..._upload], () {
      _upload = [];
      _dup = [];
    });
  }

  // ── My submissions ──
  Future<void> _editMine(J d) async {
    final items = _form!.obj('queue_edit').strings('items');
    final v = await editSheet(context, title: d.s('status') == 'rejected' ? 'Edit & resubmit' : 'Edit submission', button: 'Save', fields: [
      EditField('date', 'Date', d.s('date'), date: true),
      EditField('outlet', 'Outlet', d.s('outlet')),
      EditField('district', 'District', d.s('district')),
      EditField('state', 'State', d.s('state')),
      EditField('ro', 'RO', d.s('ro')),
      EditField('zone', 'Zone', d.s('zone')),
      EditField('item', 'Item', d.s('item'), options: items),
      EditField('ea', 'EA', '${d.m['ea'] ?? ''}', number: true),
      EditField('vol', 'Vol (L)', '${d.m['vol'] ?? ''}', number: true),
    ]);
    if (v == null || !mounted) return;
    try {
      // savePendingEdit: these fields (code and sales area empty, as the web sends them)
      await _repo.editPending(d.i('id'), {
        'date': v['date'], 'outlet': v['outlet'], 'district': v['district'], 'state': v['state'], 'ro': v['ro'], 'zone': v['zone'], 'item': v['item'],
        'ea': orZero(jsParseInt(v['ea'])), 'vol': orZero(jsParseInt(v['vol'])), 'roCode': '', 'salesArea': '',
      });
      if (!mounted) return;
      _toast(d.s('status') == 'rejected' ? 'Entry corrected & resubmitted for approval' : 'Entry updated');
      _loadMine();
    } on ApiException catch (e) {
      if (mounted) _toast('Error: ${e.message}');
    }
  }

  Future<void> _deleteMine(J d) async {
    final ok = await confirmDialog(context, 'Delete submission', 'This submission will be permanently removed.', 'Delete', danger: true);
    if (!ok || !mounted) return;
    try {
      await _repo.deletePending(d.i('id'));
      if (!mounted) return;
      _toast('Submission deleted');
      _loadMine();
    } on ApiException catch (e) {
      if (mounted) _toast('Error: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = _c;
    if (c == null) return _error != null ? ErrorView(message: 'Could not load the form: ${ErrorView.messageOf(_error!)}', onRetry: _load) : const LoadingView();
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(key: const Key('entry'), padding: const EdgeInsets.fromLTRB(12, 0, 12, 32), children: [
        SectionCard(title: 'Submit new entry', sub: 'Entries are submitted for admin approval before being added to the database.', children: [
          const SizedBox(height: 8),
          EntryFields(c: c, repo: _repo, prefix: 'e'),
          const SizedBox(height: 12),
          Wrap(spacing: 8, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: [
            FilledButton(key: const Key('entry-add-queue'), onPressed: _addToQueue, child: const Text('+ Add to Queue')),
            OutlinedButton.icon(key: const Key('entry-tpl-save'), onPressed: _saveTpl, icon: const Icon(Icons.save_outlined, size: 18), label: const Text('Save as Template')),
          ]),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(
              child: DropdownButtonFormField<int?>(
                key: ValueKey('entry-tpl-${_tpls.length}-$_tpl'),
                initialValue: _tpl,
                isExpanded: true,
                decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
                items: [
                  DropdownMenuItem<int?>(value: null, child: Text('Load template... (${_tpls.length})', style: const TextStyle(fontSize: 13, color: _muted))),
                  for (final (i, t) in _tpls.indexed) DropdownMenuItem<int?>(value: i, child: Text('${t['name'] ?? ''}', overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
                ],
                onChanged: _loadTpl,
              ),
            ),
            IconButton(key: const Key('entry-tpl-delete'), tooltip: 'Delete selected template', icon: const Icon(Icons.close, color: _red), onPressed: _deleteTpl),
          ]),
        ]),
        SectionCard(title: 'Upload Excel / CSV', sub: 'Upload a file to preview and submit entries for admin approval.', children: [
          const SizedBox(height: 8),
          OutlinedButton.icon(key: const Key('entry-upload'), onPressed: _pickFile, icon: const Icon(Icons.upload_file), label: const Text('Choose a file')),
          const Padding(padding: EdgeInsets.only(top: 4), child: Text('.xlsx, .xls, or .csv', style: TextStyle(fontSize: 11, color: _faint))),
        ]),
        if (_upload.isNotEmpty) _uploadCard(),
        if (_queue.isNotEmpty)
          SectionCard(title: 'Queued entries (${_queue.length})', children: [
            QueueList(rows: _queue, prefix: 'entry', onRemove: (i) => setState(() => _queue.removeAt(i)), onEdit: _editQueued),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              FilledButton(key: const Key('entry-queue-submit'), onPressed: _sending ? null : _submitQueue, child: const Text('✓ Submit All for Approval')),
              OutlinedButton(key: const Key('entry-queue-clear'), onPressed: () => setState(_queue.clear), child: const Text('Clear All')),
            ]),
          ]),
        _mineCard(),
      ]),
    );
  }

  Widget _uploadCard() => SectionCard(title: 'File preview (${_upload.length} rows)', children: [
        for (final (i, d) in _upload.indexed)
          Container(
            key: Key('entry-upload-row-$i'),
            color: _dup.elementAtOrNull(i) == true ? const Color(0xFFFEF3C7) : null,
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Row(children: [
                    Text('${d['date']}', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                    if (_dup.elementAtOrNull(i) == true)
                      const Padding(padding: EdgeInsets.only(left: 6), child: Text('DUP', key: Key('entry-dup'), style: TextStyle(fontSize: 10, color: Color(0xFF92400E)))),
                    const SizedBox(width: 8),
                    Expanded(child: Text('${d['outlet']}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))),
                  ]),
                  Text([d['roCode'], d['district'], d['state'], d['salesArea'], d['ro'], d['zone']].where((x) => '${x ?? ''}'.isNotEmpty).join(' · '),
                      style: const TextStyle(fontSize: 11, color: _muted)),
                  Text('${d['item'] == 'TATA MOTORS HP GENUINE DEF 20L' ? 'TM DEF 20L' : d['item']} · ${d['ea']} EA · ${fmtIN(d['vol'] as num? ?? 0)} L', style: const TextStyle(fontSize: 11, color: _muted)),
                  Text('Order ${d['orderStatus']} · Inv ${d['invoiceNo']} · ${d['invoiceAmount']} · HPCL ${d['submittedHpcl']} · Email ${d['emailDate']} · VSS ${d['vssDate']} · Pay ${d['paymentStatus']} · TATA ${d['tataPayDate']}',
                      style: const TextStyle(fontSize: 10.5, color: _faint)),
                ]),
              ),
              IconButton(key: Key('entry-upload-edit-$i'), tooltip: 'Edit', icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => _editUploadRow(i)),
              IconButton(
                key: Key('entry-upload-remove-$i'),
                tooltip: 'Remove',
                icon: const Icon(Icons.close, size: 20, color: _red),
                onPressed: () => setState(() {
                  _upload.removeAt(i);
                  if (i < _dup.length) _dup.removeAt(i);
                }),
              ),
            ]),
          ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          FilledButton(key: const Key('entry-upload-submit'), onPressed: _sending ? null : _submitUpload, child: const Text('✓ Submit All for Approval')),
          OutlinedButton(
            key: const Key('entry-upload-cancel'),
            onPressed: () => setState(() {
              _upload = [];
              _dup = [];
            }),
            child: const Text('Cancel'),
          ),
        ]),
      ]);

  Widget _mineCard() {
    final rows = _mine;
    return SectionCard(
      title: 'My submissions',
      trailing: rows == null ? null : Text('${rows.length} submissions', key: const Key('my-pending-count'), style: const TextStyle(fontSize: 11, color: _faint)),
      children: [
        if (rows == null)
          const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator()))
        else if (rows.isEmpty)
          const Padding(padding: EdgeInsets.all(18), child: Center(child: Text('No submissions yet.', style: TextStyle(color: _faint))))
        else
          for (final d in rows)
            Container(
              key: Key('mine-${d.i('id')}'),
              color: d.s('status') == 'rejected' ? const Color(0xFFFEF2F2) : null,
              padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
              child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Row(children: [
                      Text(d.s('date'), style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600)),
                      const SizedBox(width: 8),
                      Expanded(child: Text(d.s('outlet'), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5))),
                    ]),
                    Text('${d.s('district')} · ${d.s('state')} · ${d.s('ro')} · ${d.s('zone')}', style: const TextStyle(fontSize: 11, color: _muted)),
                    Text('${d.s('item')} · ${d.m['ea']} EA · ${fmtIN(d.n('vol'))} L', style: const TextStyle(fontSize: 11, color: _muted)),
                    const SizedBox(height: 3),
                    Row(children: [StatusPill(d.s('status')), const SizedBox(width: 8), Text(d.s('submitted_at'), style: const TextStyle(fontSize: 11, color: _faint))]),
                    if (d.s('status') == 'rejected' && d.s('rejection_reason').isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 3), child: Text('Reason: ${d.s('rejection_reason')}', style: const TextStyle(fontSize: 11, color: _red))),
                    if (d.s('review_comment').isNotEmpty)
                      Padding(padding: const EdgeInsets.only(top: 3), child: Text('Comment: ${d.s('review_comment')}', style: const TextStyle(fontSize: 11, color: _blue))),
                  ]),
                ),
                if (d.s('status') == 'pending' || d.s('status') == 'rejected') ...[
                  d.s('status') == 'rejected'
                      ? TextButton.icon(key: Key('mine-edit-${d.i('id')}'), onPressed: () => _editMine(d), icon: const Icon(Icons.edit_outlined, size: 18), label: const Text('Fix'))
                      : IconButton(key: Key('mine-edit-${d.i('id')}'), tooltip: 'Edit', icon: const Icon(Icons.edit_outlined, size: 20), onPressed: () => _editMine(d)),
                  IconButton(key: Key('mine-delete-${d.i('id')}'), tooltip: 'Delete', icon: const Icon(Icons.close, size: 20, color: _red), onPressed: () => _deleteMine(d)),
                ] else
                  const Padding(padding: EdgeInsets.all(12), child: Text('—', style: TextStyle(color: _faint))),
              ]),
            ),
      ],
    );
  }
}

/// pollMyPending (every 60 s while a Data Entry operator is signed in): says when an entry was rejected or approved since the last check.
class MyPendingWatch {
  Set<int>? _rejected, _approved;

  /// the message to show for the newest answer, or null; [rows] = my_pending
  String? check(List<J> rows) {
    final rej = {for (final d in rows) if (d.s('status') == 'rejected') d.i('id')};
    final app = {for (final d in rows) if (d.s('status') == 'approved') d.i('id')};
    final before = (_rejected, _approved);
    _rejected = rej;
    _approved = app;
    if (before.$1 == null) return null;   // the first look only seeds the lists
    final newRej = rows.where((d) => d.s('status') == 'rejected' && !before.$1!.contains(d.i('id'))).toList();
    final newApp = rows.where((d) => d.s('status') == 'approved' && !before.$2!.contains(d.i('id'))).toList();
    if (newRej.isNotEmpty) {
      final reasons = [for (final d in newRej) if (d.s('rejection_reason').isNotEmpty) d.s('rejection_reason')];
      return '${newRej.length == 1 ? 'Submission rejected' : '${newRej.length} submissions rejected'}\n${reasons.isNotEmpty ? 'Reason: ${reasons.first}' : 'Check your submissions for details.'}';
    }
    if (newApp.isNotEmpty) return '${newApp.length == 1 ? 'Submission approved' : '${newApp.length} submissions approved'}\nYour entry has been added to the database.';
    return null;
  }
}
