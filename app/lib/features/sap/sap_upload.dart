import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../files/file_source.dart';
import 'sap_data.dart';
import 'sap_page.dart';

/// One upload: the server's preview of the file, what the user chose to apply, the rows the server read (sent back to apply, like the web).
class SapUpload {
  SapUpload(this.file, this.j) : rows = (j['rows'] as List?) ?? const [];
  final String file;
  final J j;
  final List<Object?> rows;
  bool add = true, update = true, remove = false;
  J get s => j.obj('summary');
  ({int add, int upd, int rem}) counts(bool admin) =>
      (add: add ? s.i('new') : 0, upd: update ? s.i('changed') : 0, rem: admin && remove ? s.i('missing') : 0);
}

/// orders.js openSapUpload + sapuFile + sapuApply(auto): choose the outlet sheet; the server reads it and compares it with the list; the changes are
/// saved straight away. The only question: outlets that are not in the sheet are removed (Super Admin). Declined or failed: the review screen.
Future<void> startSapUpload(BuildContext context, WidgetRef ref, {required bool admin}) async {
  final picked = await showModalBottomSheet<bool>(
    context: context,
    useSafeArea: true,
    isScrollControlled: true,
    builder: (ctx) => Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('Update SAP numbers from Excel', style: Theme.of(ctx).textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('Upload the outlet sheet. The SAP list is overwritten with the sheet straight away — new outlets are added, changed ones updated'
            '${admin ? ', and outlets that are not in the sheet are removed' : ''}.'),
        const SizedBox(height: 8),
        Text('Columns used: SAP_CODE, NAME, REGIONAL_OFFICE_NAME, SALES_AREA_NAME, STATE_NAME, DISTRICT_NM, ADD_LN_1 … ADD_LN_5 (joined into the address), TELE_NUM, PINCODE, '
            'GST_NUMBER and PAN_NUM. An outlet is matched by its SAP code. The Invoice-to details are not in this sheet and stay as they are. A GSTIN, PAN, pincode or phone '
            'number in a wrong format is not taken over. ${admin ? '' : 'Only the outlets of your own regions are checked. '}Every change is saved in the SAP log with your name.',
            style: TextStyle(fontSize: 12.5, color: Theme.of(ctx).colorScheme.outline)),
        const SizedBox(height: 14),
        SizedBox(width: double.infinity, child: FilledButton.icon(key: const Key('sapu-choose'), onPressed: () => Navigator.pop(ctx, true), icon: const Icon(Icons.description), label: const Text('Choose the Excel file'))),
      ]),
    ),
  );
  if (picked != true || !context.mounted) return;
  final f = await ref.read(fileSourceProvider).document(['xlsx', 'xls', 'csv']);
  if (f == null || !context.mounted) return;
  final nav = Navigator.of(context);
  final progress = ValueNotifier<double>(0);
  showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => PopScope(
      canPop: false,
      child: AlertDialog(
        key: const Key('sapu-reading'),
        title: const Text('Reading and saving…'),
        content: ValueListenableBuilder<double>(valueListenable: progress, builder: (_, v, _) => LinearProgressIndicator(value: v > 0 && v < 1 ? v : null)),
      ),
    ),
  );
  J? j;
  String? err;
  try {
    j = await ref.read(sapRepositoryProvider).importFile(f.name, f.bytes, onProgress: (a, b) => progress.value = b > 0 ? a / b : 0);
  } on ApiException catch (e) {
    err = e.message;
  } finally {
    nav.pop();
    progress.dispose();
  }
  if (!context.mounted) return;
  if (err != null || j == null) {
    await _info(context, 'This file cannot be used', err ?? 'Something went wrong.', key: const Key('sapu-error'));
    return;
  }
  final u = SapUpload(f.name, j)..remove = admin;
  await applySapUpload(context, ref, u, admin: admin, auto: true);
}

Future<void> _info(BuildContext context, String title, String msg, {Key? key}) => showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(key: key, title: Text(title), content: Text(msg), actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))]),
    );

Future<bool> _ask(BuildContext context, String title, String msg, String yes, {Key? key}) async =>
    await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(key: key, title: Text(title), content: Text(msg), actions: [
        TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
        FilledButton(key: const Key('sapu-confirm'), onPressed: () => Navigator.pop(ctx, true), child: Text(yes)),
      ]),
    ) ==
    true;

/// orders.js sapuApply. [auto]: straight after the upload (only removals are asked about); otherwise from the review screen (everything is confirmed).
Future<void> applySapUpload(BuildContext context, WidgetRef ref, SapUpload u, {required bool admin, required bool auto, ValueSetter<String>? onError}) async {
  final c = u.counts(admin);
  if (c.add == 0 && c.upd == 0 && c.rem == 0) {
    if (auto) {
      await _info(context, 'SAP numbers', '${fmtN(u.s.i('read'))} outlets read. The SAP list already matches this sheet, so nothing was changed.', key: const Key('sapu-nothing'));
    }
    return;
  }
  if (auto) {
    if (c.rem > 0 &&
        !await _ask(context, 'Replace the SAP list?',
            'The SAP list will be replaced by this sheet.\n\n${fmtN(c.rem)} outlet${c.rem == 1 ? '' : 's'} that ${c.rem == 1 ? 'is' : 'are'} not in the sheet will be REMOVED.\n\nContinue?', 'Continue',
            key: const Key('sapu-remove-ask'))) {
      if (context.mounted) await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SapReviewScreen(u: u, admin: admin)));
      return;
    }
  } else if (!await _ask(
      context,
      'Save these changes?',
      'Save these changes to the SAP list?\n\n${c.rem > 0 ? '${c.rem} outlet${c.rem == 1 ? '' : 's'} REMOVED (they are not in the sheet)\n' : ''}'
          '${c.add > 0 ? '${c.add} new outlet${c.add == 1 ? '' : 's'} added\n' : ''}${c.upd > 0 ? '${c.upd} outlet${c.upd == 1 ? '' : 's'} updated\n' : ''}'
          '\nEvery change is recorded in the SAP log. New orders use the new details straight away.',
      'Save')) {
    return;
  }
  if (!context.mounted) return;
  final codes = <String>{if (c.add > 0) for (final a in u.j.list('added')) a.s('sap'), if (c.upd > 0) for (final x in u.j.list('changed')) x.s('sap')};
  final nav = Navigator.of(context);
  showDialog<void>(context: context, barrierDismissible: false, builder: (_) => const PopScope(canPop: false, child: AlertDialog(title: Text('Saving…'), content: LinearProgressIndicator())));
  J? r;
  String? err;
  try {
    r = await ref.read(sapRepositoryProvider).importApply(
          rows: c.rem > 0 ? u.rows : [for (final x in u.rows) if (codes.contains('${(x as Map)['sap'] ?? ''}'.trim())) x],
          add: c.add > 0,
          update: c.upd > 0,
          remove: c.rem,
        );
  } on ApiException catch (e) {
    err = e.message;
  } finally {
    nav.pop();
  }
  ref.read(sapPageProvider.notifier).load(quiet: true);
  if (!context.mounted) return;
  if (err != null || r == null) {
    if (onError != null) {
      onError(err ?? 'Something went wrong.');
    } else {
      await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => SapReviewScreen(u: u, admin: admin, error: err)));
    }
    return;
  }
  await showDialog<void>(
    context: context,
    builder: (ctx) => AlertDialog(
      key: const Key('sapu-done'),
      title: const Text('SAP numbers updated'),
      content: Text('${fmtN(r!.i('added'))} added · ${fmtN(r.i('updated'))} updated${r.i('removed') > 0 ? ' · ${fmtN(r.i('removed'))} removed' : ''}\n\n'
          'Saved. Every change is in the SAP log (the Log button), and new orders use the new details straight away.'),
      actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Close'))],
    ),
  );
  if (!auto && context.mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
}

/// orders.js sapuRender: every difference, before anything is saved.
class SapReviewScreen extends ConsumerStatefulWidget {
  const SapReviewScreen({super.key, required this.u, required this.admin, this.error});
  final SapUpload u;
  final bool admin;
  final String? error;

  @override
  ConsumerState<SapReviewScreen> createState() => _SapReviewScreenState();
}

class _SapReviewScreenState extends ConsumerState<SapReviewScreen> {
  late String _tab = widget.u.s.i('changed') > 0 ? 'changed' : (widget.u.s.i('new') > 0 ? 'new' : (widget.u.s.i('problems') > 0 ? 'problems' : 'missing'));
  String _q = '', _field = '';
  late String? _err = widget.error;

  bool _hit(J x, List<String> keys) => _q.isEmpty || keys.any((k) => x.s(k).toLowerCase().contains(_q.toLowerCase()));

  List<J> _rows() {
    final j = widget.u.j;
    return switch (_tab) {
      'changed' => j.list('changed').where((c) => _hit(c, ['sap', 'name', 'ro', 'sales_area', 'district']) && (_field.isEmpty || c.list('diff').isNotEmpty && (c['diff'] as List).any((d) => (d as List)[0] == _field))).toList(),
      'new' => j.list('added').where((x) => _hit(x, ['sap', 'name', 'ro', 'sales_area', 'district'])).toList(),
      'problems' => j.list('problems').where((x) => _hit(x, ['sap', 'name', 'error'])).toList(),
      _ => j.list('missing').where((x) => _hit(x, ['sap', 'name', 'ro', 'sales_area', 'district'])).toList(),
    };
  }

  String _label(String k) => widget.u.j.obj('labels').s(k).isEmpty ? (sapLabels[k] ?? k) : widget.u.j.obj('labels').s(k);

  @override
  Widget build(BuildContext context) {
    final u = widget.u, s = u.s, admin = widget.admin;
    final none = s.i('new') == 0 && s.i('changed') == 0 && !(admin && s.i('missing') > 0);
    final c = u.counts(admin);
    final n = c.add + c.upd + c.rem;
    final rows = _rows();
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    Widget stat(String v, String l, {bool bad = false}) => Padding(
          padding: const EdgeInsets.only(right: 14),
          child: Column(children: [
            Text(v, style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700, color: bad ? const Color(0xFFC81E1E) : null)),
            Text(l, style: const TextStyle(fontSize: 11.5)),
          ]),
        );
    final capped = (_tab == 'problems' && u.j.i('problems_n') > u.j.list('problems').length) || (_tab == 'missing' && u.j.i('missing_n') > u.j.list('missing').length);
    return Scaffold(
      appBar: AppBar(title: const Text('Excel upload review')),
      body: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text('${u.file} · ${fmtN(s.i('read'))} outlet${s.i('read') == 1 ? '' : 's'} read. Nothing has been changed yet.', style: sub),
            const SizedBox(height: 8),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(children: [
                stat(fmtN(s.i('new')), 'new'),
                stat(fmtN(s.i('changed')), 'with changes'),
                stat(fmtN(s.i('unchanged')), 'identical'),
                stat(fmtN(s.i('missing')), 'not in the sheet'),
                stat(fmtN(s.i('problems')), 'problems', bad: s.i('problems') > 0),
              ]),
            ),
            if (s.i('outside') > 0) Text('${fmtN(s.i('outside'))} row${s.i('outside') == 1 ? '' : 's'} of other regions than yours ${s.i('outside') == 1 ? 'was' : 'were'} left out.', style: sub),
            if (none) const Text('No differences: the SAP list already matches this sheet. There is nothing to apply.', style: TextStyle(color: Color(0xFF047857))),
            SizedBox(
              height: 48,
              child: ListView(scrollDirection: Axis.horizontal, children: [
                for (final t in [('changed', 'Changed', s.i('changed')), ('new', 'New', s.i('new')), ('problems', 'Problems', s.i('problems')), ('missing', 'Not in sheet', s.i('missing'))])
                  Padding(
                    padding: const EdgeInsets.only(right: 6, top: 6),
                    child: ChoiceChip(key: Key('sapu-tab-${t.$1}'), label: Text('${t.$2} ${fmtN(t.$3)}'), selected: _tab == t.$1, onSelected: (_) => setState(() => _tab = t.$1)),
                  ),
              ]),
            ),
            TextField(
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search SAP, outlet, region…', isDense: true, border: OutlineInputBorder()),
              onChanged: (v) => setState(() => _q = v),
            ),
            if (_tab == 'changed' && u.j.obj('fields').m.isNotEmpty)
              DropdownButton<String>(
                value: _field,
                isExpanded: true,
                items: [
                  const DropdownMenuItem(value: '', child: Text('All fields')),
                  for (final e in u.j.obj('fields').m.entries) DropdownMenuItem(value: e.key, child: Text('${_label(e.key)} (${fmtN(e.value as num)})')),
                ],
                onChanged: (v) => setState(() => _field = v ?? ''),
              ),
          ]),
        ),
        Expanded(
          child: rows.isEmpty
              ? const EmptyView(message: 'Nothing to show here.')
              : ListView.separated(
                  key: const Key('sapu-rows'),
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  itemCount: rows.length + (capped ? 1 : 0),
                  separatorBuilder: (_, _) => const Divider(height: 14),
                  itemBuilder: (_, i) {
                    if (i == rows.length) {
                      return Text('The first ${fmtN(rows.length)} of ${fmtN(_tab == 'problems' ? u.j.i('problems_n') : u.j.i('missing_n'))} are listed.', style: sub);
                    }
                    final x = rows[i];
                    if (_tab == 'problems') {
                      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text('Row ${x.s('row')} · ${x.s('sap')} · ${x.s('name')}', style: const TextStyle(fontWeight: FontWeight.w600)),
                        Text(x.s('error'), style: const TextStyle(color: Color(0xFFC81E1E))),
                      ]);
                    }
                    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      Text('${x.s('sap')} · ${x.s('name')}', style: const TextStyle(fontWeight: FontWeight.w600)),
                      Text([roName(x.s('ro')).isEmpty ? x.s('ro') : roName(x.s('ro')), if (_tab != 'changed') x.s('sales_area').isEmpty ? '—' : x.s('sales_area'), if (_tab == 'new') x.s('district').isEmpty ? '—' : x.s('district'), if (_tab == 'changed') 'row ${x.s('row')}'].join(' · '), style: sub),
                      if (_tab == 'changed')
                        for (final d in (x['diff'] as List? ?? const []))
                          Text('${_label('${(d as List)[0]}')}: ${'${d[1] ?? ''}'.isEmpty ? '—' : d[1]} → ${'${d[2] ?? ''}'.isEmpty ? '—' : d[2]}', style: const TextStyle(fontSize: 13)),
                      for (final w in x.strings('warn')) Text('⚠ $w', style: const TextStyle(fontSize: 12.5, color: Color(0xFFB45309))),
                    ]);
                  },
                ),
        ),
        if (_err != null) Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: FormError(_err)),
        SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: Column(children: [
              if (s.i('new') > 0) CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: u.add, onChanged: (v) => setState(() => u.add = v ?? false), title: Text('Add ${fmtN(s.i('new'))} new')),
              if (s.i('changed') > 0) CheckboxListTile(dense: true, contentPadding: EdgeInsets.zero, value: u.update, onChanged: (v) => setState(() => u.update = v ?? false), title: Text('Update ${fmtN(s.i('changed'))} changed')),
              if (admin && s.i('missing') > 0)
                CheckboxListTile(
                  key: const Key('sapu-remove'),
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  value: u.remove,
                  onChanged: (v) => setState(() => u.remove = v ?? false),
                  title: Text('Overwrite: remove ${fmtN(s.i('missing'))} not in the sheet'),
                  subtitle: const Text('The SAP list becomes exactly this sheet. Orders already placed keep their details.'),
                ),
              SizedBox(
                width: double.infinity,
                child: FilledButton(
                  key: const Key('sapu-apply'),
                  onPressed: none || n == 0 ? null : () => applySapUpload(context, ref, u, admin: admin, auto: false, onError: (e) => setState(() => _err = e)),
                  child: Text(n > 0 ? 'Apply ${fmtN(n)} change${n == 1 ? '' : 's'}' : 'Apply'),
                ),
              ),
            ]),
          ),
        ),
      ]),
    );
  }
}
