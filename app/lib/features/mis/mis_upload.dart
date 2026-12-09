import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import '../admin/admin_widgets.dart' show confirmDialog;
import '../files/file_source.dart';
import 'mis_data.dart';

/// MIS "Upload Excel" (mis.js startUpload / runUpload). The file is read on the server exactly as the web's browser reads it (read_upload:
/// nothing is saved), the window shows what was found, and only "Import" saves it (import: replace = Super Admin only, or append).
/// Returns true when rows were imported.
Future<bool> misUpload(BuildContext context, WidgetRef ref, {required int current, required bool admin}) async {
  final m = ScaffoldMessenger.of(context);
  final f = await ref.read(fileSourceProvider).document(['xlsx', 'xls', 'csv']);
  if (f == null || !context.mounted) return false;
  final nav = Navigator.of(context);
  final progress = ValueNotifier<double>(0);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        key: const Key('mis-reading'),
        title: Text('Reading ${f.name}…'),
        content: ValueListenableBuilder<double>(valueListenable: progress, builder: (_, v, _) => LinearProgressIndicator(value: v > 0 && v < 1 ? v : null)),
      ),
    ),
  );
  J? u;
  try {
    u = await ref.read(misRepositoryProvider).readUpload(f.name, f.bytes, onProgress: (a, b) => progress.value = b > 0 ? a / b : 0);
  } on ApiException catch (e) {
    m.showSnackBar(SnackBar(content: Text(e.message)));
  } finally {
    nav.pop();
    progress.dispose();
  }
  if (u == null || !context.mounted) return false;
  final done = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    isDismissible: false,
    builder: (_) => _UploadSheet(u: u!),
  );
  return done == true;
}

class _UploadSheet extends ConsumerStatefulWidget {
  const _UploadSheet({required this.u});
  final J u;
  @override
  ConsumerState<_UploadSheet> createState() => _UploadSheetState();
}

class _UploadSheetState extends ConsumerState<_UploadSheet> {
  late final J v = widget.u.obj('view');
  late String _mode = v.list('modes').where((m) => m.b('checked')).firstOrNull?.s('value') ?? 'append';
  bool _busy = false;

  Future<void> _import() async {
    final m = ScaffoldMessenger.of(context);
    if (_mode == 'replace' && !await confirmDialog(context, 'Replace all MIS data', v.s('replace_confirm'), 'Replace data', danger: true)) return;
    setState(() => _busy = true);
    try {
      final j = await ref.read(misRepositoryProvider).import(widget.u.m['rows'] as List? ?? const [], _mode, widget.u.s('file'));
      final sk = j.i('skipped');
      m.showSnackBar(SnackBar(content: Text('${misFmt(j.i('imported'))} rows imported${sk > 0 ? ' (${misFmt(sk)} left out)' : ''}')));
      if (mounted) Navigator.pop(context, true);
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text(e.message)));
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget warn(String t) => Container(
          margin: const EdgeInsets.only(top: 8),
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
          child: Text(t, style: const TextStyle(fontSize: 12.5, color: Color(0xFF92400E))),
        );
    const sub = TextStyle(fontSize: 12.5, color: Color(0xFF6B7280));
    final head = v.strings('preview_head');
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .9,
      maxChildSize: .95,
      builder: (ctx, sc) => Column(children: [
        Expanded(
          child: ListView(controller: sc, key: const Key('mis-upload-sheet'), padding: const EdgeInsets.fromLTRB(16, 14, 16, 16), children: [
            Row(children: [
              const Text('Upload Excel', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              const SizedBox(width: 8),
              Expanded(child: Text(widget.u.s('file'), maxLines: 1, overflow: TextOverflow.ellipsis, style: sub)),
              IconButton(tooltip: 'Close', onPressed: _busy ? null : () => Navigator.pop(context, false), icon: const Icon(Icons.close)),
            ]),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final s in v.list('summary'))
                Container(
                  width: 150,
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(color: const Color(0xFFF9FAFB), border: Border.all(color: const Color(0xFFE5E7EB)), borderRadius: BorderRadius.circular(8)),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(s.s('value'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
                    Text(s.s('label'), style: sub),
                  ]),
                ),
            ]),
            const SizedBox(height: 8),
            Text(v.s('info'), key: const Key('mis-up-info'), style: sub),
            if (v.has('skipped_note')) warn(v.s('skipped_note')),
            if (v.has('missing_note')) warn(v.s('missing_note')),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: DataTable(
                headingRowHeight: 32,
                dataRowMinHeight: 28,
                dataRowMaxHeight: 40,
                columnSpacing: 14,
                columns: [for (final (i, h) in head.indexed) DataColumn(label: Text(h, style: const TextStyle(fontSize: 12)), numeric: i >= 4)],
                rows: [
                  for (final r in (v.m['preview'] as List? ?? const []))
                    DataRow(cells: [for (final c in r as List) DataCell(Text('${c ?? ''}', style: const TextStyle(fontSize: 12)))]),
                ],
              ),
            ),
            const SizedBox(height: 8),
            RadioGroup<String>(
              groupValue: _mode,
              onChanged: (x) => _busy ? null : setState(() => _mode = x ?? _mode),
              child: Column(children: [
                for (final md in v.list('modes'))
                  RadioListTile<String>(
                    key: Key('mis-up-${md.s('value')}'),
                    contentPadding: EdgeInsets.zero,
                    value: md.s('value'),
                    title: Text.rich(TextSpan(children: [TextSpan(text: md.s('title'), style: const TextStyle(fontWeight: FontWeight.w700)), TextSpan(text: ' — ${md.s('text')}')]), style: const TextStyle(fontSize: 13)),
                  ),
              ]),
            ),
            Text(v.s('note'), style: sub),
          ]),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 10),
            child: Row(mainAxisAlignment: MainAxisAlignment.end, children: [
              TextButton(onPressed: _busy ? null : () => Navigator.pop(context, false), child: const Text('Cancel')),
              const SizedBox(width: 8),
              FilledButton(key: const Key('mis-up-go'), onPressed: _busy ? null : _import, child: Text(_busy ? 'Importing…' : v.s('button'))),
            ]),
          ),
        ),
      ]),
    );
  }
}
