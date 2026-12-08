import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../admin/admin_widgets.dart';
import '../files/file_actions.dart';
import '../files/file_source.dart';
import '../users/users_data.dart';

/// Outlet profiles from the client's outlet Excel (orders.js outFile / drawOutImp / outUpload). The server reads the sheet (outlet_read: the
/// rows, the summary, an example and the password endings); the rows go back to it in slices of 150 (outlet_import) and the counts are added up.
class OutletImportScreen extends ConsumerStatefulWidget {
  const OutletImportScreen({super.key});
  @override
  ConsumerState<OutletImportScreen> createState() => _OutletImportScreenState();
}

class _OutletImportScreenState extends ConsumerState<OutletImportScreen> {
  String? fileName, error;
  J? read;
  bool reset = false, busy = false, reading = false, changed = false;
  int sent = 0;
  OutletTotals? done;

  List<Object?> get _rows => (read?['rows'] as List?) ?? const [];

  Future<void> _choose() async {
    final f = await ref.read(fileSourceProvider).document(['xlsx', 'xls', 'xlsm']);
    if (f == null) return;
    setState(() {
      fileName = f.name;
      error = null;
      read = null;
      done = null;
      reading = true;
    });
    try {
      final j = await ref.read(usersRepositoryProvider).outletRead(f.name, f.bytes);
      if (mounted) {
        setState(() {
          read = j;
          reading = false;
        });
      }
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          error = e.message;
          reading = false;
        });
      }
    }
  }

  Future<void> _upload() async {
    final rows = _rows;
    if (rows.isEmpty || busy) return;
    final repo = ref.read(usersRepositoryProvider), m = ScaffoldMessenger.of(context);
    final tot = OutletTotals();
    setState(() {
      busy = true;
      done = null;
      sent = 0;
    });
    for (var i = 0; i < rows.length; i += outletSlice) {
      if (!mounted) return;
      setState(() => sent = i);
      final slice = rows.sublist(i, (i + outletSlice).clamp(0, rows.length));
      try {
        tot.add(await repo.outletImport(slice, reset: reset));
      } on ApiException catch (e) {
        tot.failed += slice.length;
        tot.error = e.message;
        if (e.status == 401 || e.code != null) break;   // signed out: the rest would fail the same way
      }
    }
    m.showSnackBar(SnackBar(content: Text('${fmtN(tot.created)} outlet profiles created')));
    if (mounted) {
      setState(() {
        busy = false;
        done = tot;
        changed = true;
      });
    }
  }

  Future<void> _loginSheet() async {
    final m = ScaffoldMessenger.of(context);
    m.showSnackBar(const SnackBar(content: Text('Preparing the login sheet…')));
    try {
      final f = await ref.read(usersRepositoryProvider).outletLogins();
      if (mounted) await showFileReady(context, ref, f);
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    }
  }

  /// drawOutImp's result line.
  String _doneText(OutletTotals d) {
    final b = StringBuffer('${fmtN(d.created)} profiles created');
    if (d.updated > 0) b.write(' · ${fmtN(d.updated)} reset');
    if (d.kept > 0) b.write(' · ${fmtN(d.kept)} already had one (kept)');
    if (d.outside > 0) b.write(' · ${fmtN(d.outside)} outside your regions (skipped)');
    return '$b.';
  }

  @override
  Widget build(BuildContext context) {
    final j = read, d = done, n = _rows.length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !busy) Navigator.of(context).pop(changed);
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Outlet profiles from Excel')),
        body: ListView(
          key: const Key('oi-list'),
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
            const Hint(
              'Upload the outlet sheet (the Retail Outlet Details format with the NAME and SAP_CODE columns). Every row becomes a profile: username = SAP code, name = outlet name, password = outletname_123 (outlet name in small letters without spaces or signs, then an underscore and 3 digits). The 3 digits change after every 1,000 rows: _123 for rows 1–1000, _321 for 1001–2000, _456 for 2001–3000, then _654, _789, _987 … Outlets that already have a profile are left as they are. The profiles are HPCL logins: each one goes under the HPCL Zone Officer of its region, places orders like an HPCL officer (the Super Admin approves them) and sees its own outlet only.',
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                OutlinedButton.icon(key: const Key('oi-choose'), onPressed: busy || reading ? null : _choose, icon: const Icon(Icons.description), label: const Text('Choose Excel file…')),
                const SizedBox(width: 8),
                if (fileName != null) Expanded(child: Text(fileName!, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13))),
              ],
            ),
            if (reading) const Padding(padding: EdgeInsets.all(16), child: Center(child: Text('Reading the sheet…'))),
            if (error != null) ErrText(error!),
            if (j != null) ...[
              const SizedBox(height: 10),
              Note('', child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(j.s('summary'), key: const Key('oi-summary'), style: const TextStyle(fontWeight: FontWeight.w600)),
                  Text(j.s('example')),
                  Text(j.s('blocks')),
                ],
              )),
              CheckboxListTile(
                key: const Key('oi-reset'),
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                value: reset,
                onChanged: busy || d != null ? null : (v) => setState(() => reset = v == true),
                title: const Text('Also reset the name and password of outlets that already have a profile to this rule', style: TextStyle(fontSize: 13.5)),
              ),
              FilledButton(
                key: const Key('oi-create'),
                onPressed: busy || d != null ? null : _upload,
                child: Text(busy ? 'Creating…' : (d != null ? 'Done' : j.s('button'))),
              ),
              if (busy) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(value: n == 0 ? null : sent / n),
                Text('Creating profiles… ${fmtN(sent)} of ${fmtN(n)}', key: const Key('oi-prog'), style: const TextStyle(fontSize: 13)),
              ],
              if (d != null) ...[
                const SizedBox(height: 12),
                Text(_doneText(d), key: const Key('oi-done'), style: const TextStyle(color: kGreen, fontWeight: FontWeight.w600)),
                if (d.missingN > 0)
                  ErrText('${fmtN(d.missingN)} SAP codes are not in the SAP Numbers list${d.missing.isEmpty ? '' : ': ${d.missing.take(8).join(', ')}${d.missingN > 8 ? ' …' : ''}'}'),
                if (d.failed > 0) ErrText('${fmtN(d.failed)} rows could not be saved: ${d.error}'),
                const SizedBox(height: 8),
                FilledButton.tonalIcon(key: const Key('oi-xlsx'), onPressed: _loginSheet, icon: const Icon(Icons.download), label: const Text('Login sheet (Excel)')),
              ],
            ],
          ],
        ),
      ),
    );
  }
}
