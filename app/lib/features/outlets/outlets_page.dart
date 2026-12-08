import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../admin/admin_widgets.dart';
import '../files/file_actions.dart';
import '../users/users_data.dart';
import '../users/users_widgets.dart';

/// Outlet Profiles (Super Admins and HPCL Zone Officers): one login per SAP number, signed in on the SAP No. tab. orders.js renderOutlets /
/// drawOutlets / addOutlet / openOutletEdit / deleteOutlets. The list, its title, filters and pager come from the server (outlet_view); the
/// profiles are made, changed and deleted with the web's own actions (outlet_add, outlet_update, outlet_delete).
class OutletsPage extends ConsumerStatefulWidget {
  const OutletsPage({super.key});
  @override
  ConsumerState<OutletsPage> createState() => _OutletsPageState();
}

class _OutletsPageState extends ConsumerState<OutletsPage> {
  // the list
  String q = '', ro = '', zo = '';
  int page = 1;
  J? data;
  String? loadError;
  bool loading = false;
  final sel = <String>{};
  int _seq = 0;
  Timer? _qt;
  final _q = TextEditingController();

  // the add form
  final _sap = TextEditingController(), _name = TextEditingController(), _pass = TextEditingController();
  bool touchedName = false, touchedPass = false, adding = false;
  String hint = '', addError = '';
  bool? hintOk;
  int _look = 0;
  Timer? _st;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _qt?.cancel();
    _st?.cancel();
    for (final c in [_q, _sap, _name, _pass]) {
      c.dispose();
    }
    super.dispose();
  }

  UsersRepository get _repo => ref.read(usersRepositoryProvider);

  /// loadOutlets: only the newest answer is drawn.
  Future<void> _load() async {
    final seq = ++_seq;
    setState(() => loading = true);
    try {
      final j = await _repo.outletView(q: q, ro: ro, zo: zo, page: page);
      if (seq != _seq || !mounted) return;
      setState(() {
        data = j;
        page = j.i('page');
        loading = false;
        loadError = null;
      });
    } on ApiException catch (e) {
      if (seq != _seq || !mounted) return;
      setState(() {
        loading = false;
        loadError = e.message;
      });
    }
  }

  void _filter(void Function() change) {
    setState(() {
      change();
      page = 1;
      sel.clear();
    });
    _load();
  }

  // ── add ──
  void _sapChanged(String v) {
    _st?.cancel();
    ++_look;
    setState(() {
      hint = '';
      hintOk = null;
    });
    if (v.length >= 6) _st = Timer(const Duration(milliseconds: 350), () => _lookup(false));
  }

  /// lookupOutlet: the outlet's name, region and Zone Officer, and the suggested password (fills the boxes not typed in yet).
  Future<void> _lookup(bool explicit) async {
    final code = _sap.text.trim(), seq = ++_look;
    if (!RegExp(r'^\d{6,12}$').hasMatch(code)) {
      if (explicit) {
        setState(() {
          hint = 'Enter a valid SAP number (digits only).';
          hintOk = false;
        });
      }
      return;
    }
    setState(() {
      hint = 'Looking up outlet…';
      hintOk = null;
    });
    try {
      final j = await _repo.outletHint(code);
      if (seq != _look || !mounted) return;
      setState(() {
        hint = j.s('text');
        hintOk = j.b('ok_hint');
        if (j.b('ok_hint')) {
          if (!touchedName) _name.text = j.s('name');
          if (!touchedPass) _pass.text = j.s('password');
        }
      });
    } on ApiException catch (e) {
      if (seq != _look || !mounted) return;
      setState(() {
        hint = e.message;
        hintOk = false;
      });
    }
  }

  Future<void> _add() async {
    final sap = _sap.text.trim(), label = _name.text.trim(), password = _pass.text.trim();
    setState(() => addError = '');
    if (!RegExp(r'^\d{6,12}$').hasMatch(sap)) return setState(() => addError = 'Enter the SAP number (digits only).');
    if (password.isNotEmpty && password.length < 8) return setState(() => addError = passwordShort);
    final m = ScaffoldMessenger.of(context);
    setState(() => adding = true);
    try {
      await _repo.act('outlet_add', {'sap_code': sap, 'label': label, 'password': password});
      m.showSnackBar(SnackBar(content: Text('Outlet profile $sap created')));
      if (!mounted) return;
      _st?.cancel();
      ++_look;
      setState(() {
        adding = false;
        touchedName = touchedPass = false;
        _sap.clear();
        _name.clear();
        _pass.clear();
        hint = '';
        hintOk = null;
        q = sap;
        _q.text = sap;
        ro = '';
        page = 1;
        sel.clear();
      });
      _load();
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          adding = false;
          addError = e.message;
        });
      }
    }
  }

  // ── list actions ──
  Future<void> _edit(J r) async {
    if (await showDialog<bool>(context: context, builder: (_) => _OutletEditDialog(r)) == true) _load();
  }

  /// deleteOutlets: [list] null = every profile the filters show.
  Future<void> _delete(List<String>? list) async {
    final j = data;
    if (j == null) return;
    final all = list == null, n = all ? j.i('total') : list.length;
    if (n == 0) return;
    final ok = await confirmDialog(
      context,
      'Delete outlet profiles',
      '${fmtN(n)} outlet profile${n == 1 ? '' : 's'} will lose access immediately and cannot be recovered (the orders they placed stay on record). You can create them again from the Excel.',
      'Delete',
      danger: true,
    );
    if (!ok || !mounted) return;
    final m = ScaffoldMessenger.of(context);
    try {
      final r = await _repo.act('outlet_delete', all ? {'all': true, 'q': q, 'ro': ro, 'zo': zo} : {'sap_codes': list});
      final d = r.i('deleted');
      m.showSnackBar(SnackBar(content: Text('${fmtN(d)} outlet profile${d == 1 ? '' : 's'} deleted')));
      sel.clear();
      page = 1;
      _load();
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    }
  }

  Future<void> _loginSheet() async {
    final m = ScaffoldMessenger.of(context);
    m.showSnackBar(const SnackBar(content: Text('Preparing the login sheet…')));
    try {
      final f = await _repo.outletLogins(q: q, ro: ro, zo: zo);
      if (mounted) await showFileReady(context, ref, f);
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text('Error: ${e.message}')));
    }
  }

  Future<void> _import() async {
    if (await context.push<bool>('/outlets/import') == true) {
      page = 1;
      _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final j = data;
    if (j == null) return loadError != null ? ErrorView(message: loadError!, onRetry: _load) : const LoadingView();
    final outline = Theme.of(context).colorScheme.outline;
    final rows = j.list('rows');
    final total = j.i('total');
    final pageSel = rows.isNotEmpty && rows.every((r) => sel.contains(r.s('sap_code')));
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        key: const Key('outlets-list'),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
        children: [
          SectionCard(
            title: 'Add an outlet profile',
            sub:
                "An outlet profile belongs to one SAP number. It is an HPCL login and goes under the HPCL Zone Officer of the outlet's region. The outlet signs in on the SAP No. tab of the sign-in page with the SAP number as username, and can only place and follow the orders of that outlet. Type the SAP number: the outlet name and a password fill in (you can change both).",
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextField(
                  key: const Key('ou-sap'),
                  controller: _sap,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.search,
                  maxLength: 12,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: const InputDecoration(labelText: 'SAP number (username)', hintText: 'e.g. 41057011', border: OutlineInputBorder(), isDense: true, counterText: ''),
                  onChanged: _sapChanged,
                  onSubmitted: (_) {
                    _st?.cancel();
                    _lookup(true);
                  },
                ),
              ),
              if (hint.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    hint,
                    key: const Key('ou-hint'),
                    style: TextStyle(fontSize: 12.5, color: hintOk == true ? kGreen : (hintOk == false ? kRed : outline), fontWeight: hintOk == null ? null : FontWeight.w600),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: TextField(
                  key: const Key('ou-name'),
                  controller: _name,
                  maxLength: 150,
                  decoration: const InputDecoration(labelText: 'Outlet name', hintText: 'Filled from the SAP number', border: OutlineInputBorder(), isDense: true, counterText: ''),
                  onChanged: (_) => touchedName = true,
                ),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: _OutPw(key: const Key('ou-pass'), c: _pass, label: 'Password', hint: 'Min 8 characters', onChanged: () => touchedPass = true),
              ),
              if (addError.isNotEmpty) ErrText(addError),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: FilledButton.icon(key: const Key('ou-add'), onPressed: adding ? null : _add, icon: const Icon(Icons.add), label: const Text('Create outlet profile')),
              ),
            ],
          ),
          SectionCard(
            title: 'Create profiles from the outlet Excel',
            sub:
                'Upload the outlet sheet (the Retail Outlet Details format with the NAME and SAP_CODE columns). Every row becomes a profile: username = SAP code, name = outlet name, password = outletname_123. Outlets that already have a profile are left as they are. Only outlets that are in the SAP Numbers list${j.s('import_note')} get a profile.',
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: OutlinedButton.icon(key: const Key('ou-imp-open'), onPressed: _import, icon: const Icon(Icons.upload_file), label: const Text('Choose Excel file…')),
              ),
            ],
          ),
          // filters
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: TextField(
              key: const Key('ou-q'),
              controller: _q,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'SAP number or outlet name…', border: OutlineInputBorder(), isDense: true),
              onChanged: (v) {
                _qt?.cancel();
                _qt = Timer(const Duration(milliseconds: 300), () => _filter(() => q = v));
              },
            ),
          ),
          Row(
            children: [
              if (j['zos'] != null) ...[
                Expanded(
                  child: FormSelect(
                    label: 'HPCL Zone Officer',
                    value: zo,
                    options: [for (final o in j.list('zos')) (o.s('value'), o.s('label'))],
                    onChanged: (v) => _filter(() => zo = v),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: FormSelect(
                  label: 'Region',
                  value: ro,
                  options: [for (final o in j.list('regions')) (o.s('value'), o.s('label'))],
                  onChanged: (v) => _filter(() => ro = v),
                ),
              ),
            ],
          ),
          if (q.isNotEmpty || ro.isNotEmpty || zo.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                key: const Key('ou-reset'),
                onPressed: () {
                  _q.clear();
                  _filter(() => q = ro = zo = '');
                },
                child: const Text('Reset'),
              ),
            ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text(j.s('title'), key: const Key('ou-title'), style: Theme.of(context).textTheme.titleSmall)),
              if (total > 0) TextButton.icon(key: const Key('ou-xlsx'), onPressed: _loginSheet, icon: const Icon(Icons.download, size: 18), label: const Text('Login sheet')),
            ],
          ),
          if (loading) const LinearProgressIndicator(),
          if (loadError != null) ErrText('Could not load the outlet profiles: $loadError'),
          if (sel.isNotEmpty)
            Note(
              '',
              color: kErr,
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  Text('${fmtN(sel.length)} selected', key: const Key('ou-sel-n')),
                  TextButton(key: const Key('ou-del-sel'), onPressed: () => _delete(sel.toList()), child: const Text('Delete selected')),
                  if (pageSel && total > rows.length) TextButton(key: const Key('ou-del-all'), onPressed: () => _delete(null), child: Text(j.s('delete_all'))),
                ],
              ),
            ),
          if (rows.isEmpty)
            Padding(padding: const EdgeInsets.symmetric(vertical: 32), child: EmptyView(message: j.s('empty')))
          else ...[
            CheckboxListTile(
              key: const Key('ou-sel-all'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              value: pageSel,
              title: const Text('Select this page'),
              onChanged: (v) => setState(() {
                for (final r in rows) {
                  v == true ? sel.add(r.s('sap_code')) : sel.remove(r.s('sap_code'));
                }
              }),
            ),
            for (final r in rows)
              _OutletCard(
                r,
                selected: sel.contains(r.s('sap_code')),
                onSelect: (v) => setState(() => v ? sel.add(r.s('sap_code')) : sel.remove(r.s('sap_code'))),
                onEdit: () => _edit(r),
                onDelete: () => _delete([r.s('sap_code')]),
              ),
          ],
          if (j.i('pages') > 1)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Row(
                children: [
                  Expanded(child: Text(j.s('pager'), key: const Key('ou-pager'), style: const TextStyle(fontSize: 13))),
                  OutlinedButton(
                    key: const Key('ou-prev'),
                    onPressed: page < 2 || loading
                        ? null
                        : () {
                            page--;
                            _load();
                          },
                    child: const Text('‹ Prev'),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    key: const Key('ou-next'),
                    onPressed: page >= j.i('pages') || loading
                        ? null
                        : () {
                            page++;
                            _load();
                          },
                    child: const Text('Next ›'),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// One profile: SAP number, name, region / sales area, the HPCL Zone Officer it goes under, the password.
class _OutletCard extends StatelessWidget {
  const _OutletCard(this.r, {required this.selected, required this.onSelect, required this.onEdit, required this.onDelete});
  final J r;
  final bool selected;
  final ValueChanged<bool> onSelect;
  final VoidCallback onEdit, onDelete;

  @override
  Widget build(BuildContext context) {
    final sap = r.s('sap_code');
    final outline = Theme.of(context).colorScheme.outline;
    final sub = TextStyle(fontSize: 12.5, color: outline);
    const rej = TextStyle(fontSize: 12.5, color: kRed);
    return Card(
      key: Key('ou-$sap'),
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 4, 4, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Checkbox(key: Key('ou-sel-$sap'), value: selected, onChanged: (v) => onSelect(v == true)),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.s('label'), style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text('Username $sap', style: sub),
                    const SizedBox(height: 4),
                    r.s('region').isEmpty ? const Text('Not in the SAP list', style: rej) : Text(r.s('region'), style: const TextStyle(fontSize: 13)),
                    if (r.s('sales_area').isNotEmpty) Text(r.s('sales_area'), style: sub),
                    const SizedBox(height: 2),
                    r.s('under').isEmpty
                        ? const Text('No HPCL Zone Officer yet', style: rej)
                        : Tooltip(
                            message: r.s('under_all'),
                            child: Text.rich(
                              TextSpan(
                                children: [
                                  TextSpan(text: 'Goes under ', style: sub),
                                  TextSpan(text: r.s('under'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                  TextSpan(text: ' · HPCL Zone Officer', style: sub),
                                ],
                              ),
                            ),
                          ),
                    const SizedBox(height: 2),
                    r['password'] == null ? Text('Password not recorded', style: sub) : PasswordLine(r.obj('password'), id: sap),
                  ],
                ),
              ),
            ),
            PopupMenuButton<String>(
              key: Key('ou-acts-$sap'),
              onSelected: (v) => v == 'edit' ? onEdit() : onDelete(),
              itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'del', child: Text('Delete'))],
            ),
          ],
        ),
      ),
    );
  }
}

/// openOutletEdit / saveOutletEdit: the name and a new password (empty keeps the current one).
class _OutletEditDialog extends ConsumerStatefulWidget {
  const _OutletEditDialog(this.r);
  final J r;
  @override
  ConsumerState<_OutletEditDialog> createState() => _OutletEditDialogState();
}

class _OutletEditDialogState extends ConsumerState<_OutletEditDialog> {
  late final _name = TextEditingController(text: widget.r.s('label'));
  final _pass = TextEditingController();
  String error = '';
  bool busy = false;

  @override
  void dispose() {
    _name.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final label = _name.text.trim(), password = _pass.text.trim();
    if (label.isEmpty) return setState(() => error = 'The outlet name cannot be empty.');
    if (password.isNotEmpty && password.length < 8) return setState(() => error = passwordShort);
    final m = ScaffoldMessenger.of(context), nav = Navigator.of(context);
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await ref.read(usersRepositoryProvider).act('outlet_update', {'sap_code': widget.r.s('sap_code'), 'label': label, 'password': password});
      m.showSnackBar(const SnackBar(content: Text('Outlet profile saved')));
      nav.pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          busy = false;
          error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('Edit outlet profile — ${widget.r.s('sap_code')}'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            key: const Key('oe-name'),
            controller: _name,
            maxLength: 150,
            decoration: const InputDecoration(labelText: 'Outlet name', border: OutlineInputBorder(), isDense: true, counterText: ''),
          ),
          const SizedBox(height: 10),
          _OutPw(key: const Key('oe-pass'), c: _pass, label: 'New password', hint: 'Leave empty to keep the current one'),
          const SizedBox(height: 8),
          const Hint('The username is the SAP number and cannot be changed. The region follows the SAP Numbers list.'),
          if (error.isNotEmpty) ErrText(error),
        ],
      ),
    ),
    actions: [
      TextButton(onPressed: busy ? null : () => Navigator.of(context).pop(false), child: const Text('Cancel')),
      FilledButton(key: const Key('oe-save'), onPressed: busy ? null : _save, child: const Text('Save')),
    ],
  );
}

/// A password box with the show / hide eye.
class _OutPw extends StatefulWidget {
  const _OutPw({super.key, required this.c, required this.label, this.hint, this.onChanged});
  final TextEditingController c;
  final String label;
  final String? hint;
  final VoidCallback? onChanged;
  @override
  State<_OutPw> createState() => _OutPwState();
}

class _OutPwState extends State<_OutPw> {
  bool hide = true;
  @override
  Widget build(BuildContext context) => TextField(
    controller: widget.c,
    obscureText: hide,
    autocorrect: false,
    enableSuggestions: false,
    onChanged: (_) => widget.onChanged?.call(),
    decoration: InputDecoration(
      labelText: widget.label,
      hintText: widget.hint,
      border: const OutlineInputBorder(),
      isDense: true,
      suffixIcon: IconButton(icon: Icon(hide ? Icons.visibility_outlined : Icons.visibility_off_outlined), onPressed: () => setState(() => hide = !hide)),
    ),
  );
}
