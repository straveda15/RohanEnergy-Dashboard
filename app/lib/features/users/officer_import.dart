import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import '../admin/admin_widgets.dart';
import '../auth/application/session_controller.dart';
import '../files/file_actions.dart';
import '../files/file_source.dart';
import 'users_data.dart';

/// Import officers from the client's Excel (orders.js impFile / impCheck / impCreate / impDownload). The server reads the file the way the web
/// does (officer_read), checks it (officer_import dry run: the table) and creates the accounts; the logins come back as an Excel workbook.
class OfficerImportScreen extends ConsumerStatefulWidget {
  const OfficerImportScreen({super.key});
  @override
  ConsumerState<OfficerImportScreen> createState() => _OfficerImportScreenState();
}

class _OfficerImportScreenState extends ConsumerState<OfficerImportScreen> {
  String? fileName, error;
  List<Map<String, dynamic>> sheets = [];
  List<J> levels = [];
  String org = 'hpcl', by = 'sales_area';
  J? prev, done;
  bool busy = false, changed = false;
  int _seq = 0;

  bool get _hsuper {
    final s = ref.read(sessionProvider).value;
    return s is AuthSignedIn && s.session.user.role == 'superadmin' && s.session.user.org == 'hpcl';
  }

  void _reset() => setState(() {
    fileName = null;
    error = null;
    sheets = [];
    prev = null;
    done = null;
  });

  Future<void> _choose() async {
    final f = await ref.read(fileSourceProvider).document(['xlsx', 'xls', 'csv']);
    if (f == null) return;
    setState(() {
      _reset();
      fileName = f.name;
      busy = true;
    });
    try {
      final j = await ref.read(usersRepositoryProvider).officerRead(f.name, f.bytes);
      if (!mounted) return;
      setState(() {
        busy = false;
        error = j.s('error').isEmpty ? null : j.s('error');
        sheets = [for (final s in (j['sheets'] as List? ?? const [])) Map<String, dynamic>.from(s as Map)];
        levels = j.list('levels');
      });
      if (sheets.isNotEmpty) await _check();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.message;
        });
      }
    }
  }

  /// impCheck: the dry run for the sheets and choices as they are now. Only the newest answer is shown.
  Future<void> _check() async {
    final seq = ++_seq;
    setState(() {
      busy = true;
      error = null;
      prev = null;
    });
    try {
      final j = await ref.read(usersRepositoryProvider).officerImport(dryRun: true, org: org, areasBy: by, sheets: sheets);
      if (seq != _seq || !mounted) return;
      setState(() {
        busy = false;
        prev = j;
      });
    } on ApiException catch (e) {
      if (seq != _seq || !mounted) return;
      setState(() {
        busy = false;
        error = e.message;
      });
    }
  }

  Future<void> _create() async {
    final p = prev;
    if (p == null || p.obj('result').obj('counts').i('created') == 0) return;
    if (!await confirmDialog(context, 'Create the accounts', p.s('confirm'), 'Create accounts')) return;
    if (!mounted) return;
    final m = ScaffoldMessenger.of(context);
    setState(() => busy = true);
    try {
      final j = await ref.read(usersRepositoryProvider).officerImport(dryRun: false, org: org, areasBy: by, sheets: sheets);
      final n = j.obj('result').obj('counts').i('created');
      m.showSnackBar(SnackBar(content: Text('$n account${n == 1 ? '' : 's'} created')));
      if (mounted) {
        setState(() {
          busy = false;
          done = j;
          prev = null;
          changed = true;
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

  Future<void> _download() async {
    final d = done;
    if (d == null) return;
    try {
      final f = await ref.read(usersRepositoryProvider).officerLogins(d['result'], d['sent']);
      if (mounted) await showFileReady(context, ref, f);
    } on ApiException catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    }
  }

  Widget _table(J res) => Column(
    children: [
      for (final t in res.list('table'))
        Card(
          margin: const EdgeInsets.only(top: 8),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: Text(t.s('name'), style: const TextStyle(fontWeight: FontWeight.w700))),
                    Text(
                      t.s('status_label'),
                      style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: t.s('status') == 'error' ? kRed : (t.s('status') == 'exists' ? const Color(0xFF6B7280) : kGreen)),
                    ),
                  ],
                ),
                if (t.s('email').isNotEmpty) Hint(t.s('email')),
                KV('Role', t.s('role')),
                KV('Region', t.s('region')),
                if (t.s('role') == 'Regional Officer') ...[
                  KV('Works under', t.s('parent')),
                  KV('Sales areas (SA)', '${t.s('sales_areas')}${t.s('sales_area').isEmpty ? '' : '\n${t.s('sales_area')}'}'),
                ],
                KV('Username', t.s('username')),
                if (done != null) KV('Password', t.s('password'), bold: true),
                if (t.s('note').isNotEmpty) Hint(t.s('note'), color: t.s('status') == 'error' ? kRed : null),
              ],
            ),
          ),
        ),
    ],
  );

  @override
  Widget build(BuildContext context) {
    final p = prev, d = done;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) Navigator.of(context).pop(changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Import officers from Excel')),
        body: ListView(
          key: const Key('imp-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const Hint(
              'Upload the sheet the client sent. A sheet of managers (RM) becomes Zone Officers — one per region —, a sheet of zonal coordinators or fulfilment managers becomes Zone Officers for whole zones, and a sheet of sales officers (SO) becomes Regional Officers under the manager of their region. Usernames come from the e-mail address and every person gets the password Rohan@123. Nothing is created until you press the button; people who already have an account (same name and e-mail) are left alone, so you can import the same sheet again safely.',
            ),
            if (d != null) ...[
              Note(d.s('note'), color: d.b('warn') ? kWarn : kInfo),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  FilledButton.icon(key: const Key('imp-dl'), onPressed: _download, icon: const Icon(Icons.download), label: const Text('Download logins (Excel)')),
                  OutlinedButton(key: const Key('imp-reset'), onPressed: _reset, child: const Text('Import another file')),
                ],
              ),
              _table(d),
            ] else ...[
              const SizedBox(height: 10),
              if (sheets.isEmpty)
                FilledButton.icon(key: const Key('imp-choose'), onPressed: busy ? null : _choose, icon: const Icon(Icons.description), label: const Text('Choose the Excel file')),
              if (fileName != null) Hint(fileName!),
              for (final (i, s) in sheets.indexed)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: DropdownButtonFormField<String>(
                    key: Key('imp-sheet-$i'),
                    initialValue: '${s['level']}',
                    isExpanded: true,
                    decoration: InputDecoration(labelText: '${s['label']}', border: const OutlineInputBorder(), isDense: true),
                    items: [for (final l in levels) DropdownMenuItem(value: l.s('value'), child: Text(l.s('label')))],
                    onChanged: (v) {
                      s['level'] = v;
                      _check();
                    },
                  ),
                ),
              if (sheets.isNotEmpty) ...[
                if (!_hsuper)
                  Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: DropdownButtonFormField<String>(
                      key: const Key('imp-org'),
                      initialValue: org,
                      decoration: const InputDecoration(labelText: 'Organization', border: OutlineInputBorder(), isDense: true),
                      items: const [DropdownMenuItem(value: 'hpcl', child: Text('HPCL')), DropdownMenuItem(value: 'rohan', child: Text('Rohan Energy'))],
                      onChanged: (v) {
                        org = v ?? 'hpcl';
                        _check();
                      },
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: DropdownButtonFormField<String>(
                    key: const Key('imp-by'),
                    initialValue: by,
                    isExpanded: true,
                    decoration: const InputDecoration(labelText: 'Regional Officer sales areas', border: OutlineInputBorder(), isDense: true),
                    items: const [
                      DropdownMenuItem(value: 'sales_area', child: Text('By the sales area in the sheet')),
                      DropdownMenuItem(value: 'region', child: Text('Every sales area of the region')),
                    ],
                    onChanged: (v) {
                      by = v ?? 'sales_area';
                      _check();
                    },
                  ),
                ),
              ],
              if (error != null) ErrText(error!),
              if (busy) const Padding(padding: EdgeInsets.all(16), child: Center(child: Text('Working…'))),
              if (!busy && p != null && p['result'] != null) ...[
                Note(p.s('note'), color: p.b('warn') ? kWarn : kInfo),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    FilledButton(key: const Key('imp-create'), onPressed: p.obj('result').obj('counts').i('created') == 0 ? null : _create, child: Text(p.s('button'))),
                    OutlinedButton(key: const Key('imp-reset'), onPressed: _reset, child: const Text('Choose another file')),
                  ],
                ),
                _table(p),
              ],
              if (sheets.isNotEmpty && !busy && (p == null || p['result'] == null)) OutlinedButton(key: const Key('imp-reset'), onPressed: _reset, child: const Text('Choose another file')),
            ],
          ],
        ),
      ),
    );
  }
}
