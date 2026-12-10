import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import '../admin/admin_widgets.dart' show SectionCard, confirmDialog;
import '../entry/entry_data.dart';

const _muted = Color(0xFF6B7280);
const _faint = Color(0xFF9CA3AF);

/// index.html ROLE_HB: the colours of a role's badge
const _roleColors = {
  'superadmin': (Color(0xFFFDE8E8), Color(0xFFE02424)), 'cluster': (Color(0xFFEBF2FF), Color(0xFF1A56DB)), 'zone': (Color(0xFFE8F5F0), Color(0xFF0E9F6E)),
  'state': (Color(0xFFFEF3C7), Color(0xFF92400E)), 'ro': (Color(0xFFF3F0FF), Color(0xFF6D28D9)), 'entry': (Color(0xFFFCE7F3), Color(0xFFBE185D)),
};
const _orgs = [('', 'None (reports only)'), ('rohan', 'Rohan Energy officer'), ('hpcl', 'HPCL officer')];

/// "User account manager" of the Admin tab (buildPWGrid): add an account; for every account its role, access (zone / state / RO), order access
/// (Zone role), a new password, the column permissions, delete. The readable password shows to the Super Admin where the server allows it.
class AdminUsersCard extends ConsumerStatefulWidget {
  const AdminUsersCard({super.key, required this.form});

  /// entry_form (admin): roles, new_roles, scope (the access choices), cols
  final J form;
  @override
  ConsumerState<AdminUsersCard> createState() => AdminUsersCardState();
}

class AdminUsersCardState extends ConsumerState<AdminUsersCard> {
  List<(String, J)>? _users;
  String _err = '';
  int _gen = 0;   // a new list: the cards start again from the server's values
  final _label = TextEditingController(), _name = TextEditingController(), _pass = TextEditingController();
  String _role = 'entry', _filter = '', _org = '';
  bool _showPw = false;

  EntryRepository get _repo => ref.read(entryRepositoryProvider);

  @override
  void initState() {
    super.initState();
    reload();
  }

  @override
  void dispose() {
    for (final c in [_label, _name, _pass]) {
      c.dispose();
    }
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  Future<void> reload() async {
    try {
      final u = await _repo.users();
      if (mounted) {
        setState(() {
        _users = u;
        _err = '';
        _gen++;
      });
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _err = e.message);
    } catch (e) {
      if (mounted) setState(() => _err = 'Error loading users: $e');
    }
  }

  /// the access choices of a role (zone: the zones, state: the four states, ro: the regional offices); none for the other roles
  List<String> accessOf(String role) => const {'zone', 'state', 'ro'}.contains(role) ? widget.form.obj('scope').strings(role) : const [];

  static Map<String, String>? filterOf(String role, String v) => v.isEmpty ? null : switch (role) { 'zone' => {'zone': v}, 'state' => {'state': v}, 'ro' => {'ro': v}, _ => null };

  /// createNewUser
  Future<void> _create() async {
    final label = _label.text.trim(), username = _name.text.trim(), password = _pass.text.trim();
    if (label.isEmpty || username.isEmpty || password.isEmpty) return _toast('Fill in display name, username, and password');
    if (accessOf(_role).isNotEmpty && _filter.isEmpty) return _toast('Please select an access restriction for this role');
    final org = _role == 'zone' ? _org : '';
    if (org.isNotEmpty) return _toast('Rohan Energy / HPCL officers are created in Orders → Users & Zones, where their zone and regions are chosen');
    try {
      await _repo.addUser({'label': label, 'username': username, 'password': password, 'role': _role, 'filter': filterOf(_role, _filter), 'org': org, 'hidden_cols': <String>[]});
      if (!mounted) return;
      _toast('User "$username" created successfully');
      setState(() {
        for (final c in [_label, _name, _pass]) {
          c.clear();
        }
        _role = 'entry';
        _filter = '';
        _org = '';
      });
      reload();
    } on ApiException catch (e) {
      if (mounted) _toast('Error: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    const dec = InputDecoration(isDense: true, border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 10));
    final access = accessOf(_role);
    final u = _users;
    return SectionCard(title: 'User account manager', sub: 'Manage user access levels. Passwords are stored securely server-side.', children: [
      Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: const Color(0xFFF0FDF4), border: Border.all(color: const Color(0xFFBBF7D0)), borderRadius: BorderRadius.circular(8)),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('+ Add new user', style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: Color(0xFF065F46))),
          const SizedBox(height: 8),
          TextField(key: const Key('new-user-label'), controller: _label, decoration: dec.copyWith(labelText: 'Display Name', hintText: 'e.g. John Doe')),
          const SizedBox(height: 8),
          TextField(key: const Key('new-user-name'), controller: _name, autocorrect: false, decoration: dec.copyWith(labelText: 'Username', hintText: 'e.g. john_doe')),
          const SizedBox(height: 8),
          TextField(
            key: const Key('new-user-pass'),
            controller: _pass,
            obscureText: !_showPw,
            autocorrect: false,
            decoration: dec.copyWith(
              labelText: 'Password',
              hintText: 'Min 8 characters',
              suffixIcon: IconButton(
                tooltip: _showPw ? 'Hide password' : 'Show password',
                icon: Icon(_showPw ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 18),
                onPressed: () => setState(() => _showPw = !_showPw),
              ),
            ),
          ),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(
            key: const Key('new-user-role'),
            initialValue: _role,
            decoration: dec.copyWith(labelText: 'Role'),
            items: [for (final r in widget.form.list('new_roles')) DropdownMenuItem(value: r.s('value'), child: Text(r.s('label')))],
            onChanged: (v) => setState(() {
              _role = v ?? 'entry';
              _filter = '';   // onNewUserRoleChange: the access list starts at "Select..."
              if (_role != 'zone') _org = '';
            }),
          ),
          if (access.isNotEmpty) ...[
            const SizedBox(height: 8),
            KeyedSubtree(
              key: ValueKey('new-access-$_role'),
              child: DropdownButtonFormField<String>(
                key: const Key('new-user-filter'),
                initialValue: '',
                isExpanded: true,
                decoration: dec.copyWith(labelText: 'Access'),
                items: [const DropdownMenuItem(value: '', child: Text('Select...')), for (final a in access.toSet()) DropdownMenuItem(value: a, child: Text(a, overflow: TextOverflow.ellipsis))],
                onChanged: (v) => _filter = v ?? '',
              ),
            ),
          ],
          if (_role == 'zone') ...[
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              key: const Key('new-user-org'),
              initialValue: _org,
              decoration: dec.copyWith(labelText: 'Order access'),
              items: [for (final o in _orgs) DropdownMenuItem(value: o.$1, child: Text(o.$2))],
              onChanged: (v) => setState(() => _org = v ?? ''),
            ),
          ],
          const SizedBox(height: 10),
          Align(alignment: Alignment.centerLeft, child: FilledButton(key: const Key('new-user-add'), onPressed: _create, child: const Text('Add User'))),
        ]),
      ),
      const SizedBox(height: 10),
      if (_err.isNotEmpty)
        Text(_err, style: const TextStyle(color: Color(0xFFE02424)))
      else if (u == null)
        const Center(child: Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator()))
      else
        for (final (name, d) in u) _UserCard(key: ValueKey('user-$name-$_gen'), name: name, d: d, page: this),
    ]);
  }
}

class _UserCard extends ConsumerStatefulWidget {
  const _UserCard({super.key, required this.name, required this.d, required this.page});
  final String name;
  final J d;
  final AdminUsersCardState page;
  @override
  ConsumerState<_UserCard> createState() => _UserCardState();
}

class _UserCardState extends ConsumerState<_UserCard> {
  late String _role = widget.d.s('role');
  late String _filter = _fVal();
  late String _org = widget.d.s('org');
  final _pw = TextEditingController();
  bool _show = false;
  late List<String> _hidden = widget.d.strings('hidden_cols');

  String get u => widget.name;
  J get d => widget.d;
  EntryRepository get _repo => ref.read(entryRepositoryProvider);

  /// the account's current access value, when the role's list offers it (else "Select...")
  String _fVal() {
    final f = d.obj('filter');
    final v = f.s('zone').isNotEmpty ? f.s('zone') : (f.s('state').isNotEmpty ? f.s('state') : f.s('ro'));
    return widget.page.accessOf(d.s('role')).contains(v) ? v : '';
  }

  @override
  void dispose() {
    _pw.dispose();
    super.dispose();
  }

  void _toast(String m) => ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(m)));

  /// saveUserAccess
  Future<void> _save() async {
    final access = widget.page.accessOf(_role);
    final pw = _pw.text.trim();
    if (access.isNotEmpty && _filter.isEmpty) return _toast('Please select an access restriction for this role');
    try {
      await _repo.updateAccess({'username': u, 'role': _role, 'filter': AdminUsersCardState.filterOf(_role, _filter), 'org': _role == 'zone' ? _org : ''});
    } on ApiException catch (e) {
      if (mounted) _toast('Error: ${e.message}');
      return;
    }
    if (pw.isNotEmpty) {
      try {
        await _repo.setPassword(u, pw);
      } on ApiException catch (e) {
        if (mounted) _toast('Access updated but password error: ${e.message}');
        return;
      }
    }
    if (!mounted) return;
    _toast('User "$u" updated successfully');
    widget.page.reload();
  }

  Future<void> _delete() async {
    final ok = await confirmDialog(context, 'Delete user', 'Permanently delete user "$u"? They will no longer be able to log in.', 'Delete User', danger: true);
    if (!ok || !mounted) return;
    try {
      await _repo.deleteUser(u);
      if (!mounted) return;
      _toast('User "$u" deleted');
      widget.page.reload();
    } on ApiException catch (e) {
      if (mounted) _toast('Error: ${e.message}');
    }
  }

  /// openColPermsModal / saveColPerms: the columns this account sees (role, filter and name are sent as they are stored)
  Future<void> _cols() async {
    final cols = widget.page.widget.form.list('cols');
    final hidden = await showDialog<List<String>>(context: context, builder: (_) => _ColPermsDialog(label: '${d.s('label')} (@$u)', cols: cols, hidden: _hidden));
    if (hidden == null || !mounted) return;
    try {
      await _repo.updateAccess({'username': u, 'role': d.s('role'), 'filter': d.m['filter'], 'label': d.s('label'), 'hidden_cols': hidden});
      if (!mounted) return;
      setState(() => _hidden = hidden);
      _toast('Column permissions saved for @$u (${hidden.length} hidden)');
    } on ApiException catch (e) {
      if (mounted) _toast('Error: ${e.message}');
    }
  }

  @override
  Widget build(BuildContext context) {
    const dec = InputDecoration(isDense: true, border: OutlineInputBorder(), contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8));
    final roles = widget.page.widget.form.list('roles');
    final roleLbl = {for (final r in roles) r.s('value'): r.s('label')};
    final access = widget.page.accessOf(_role);
    final (bg, fg) = _roleColors[d.s('role')] ?? (const Color(0xFFF3F4F6), _muted);
    final org = d.s('org');
    return Container(
      key: Key('user-card-$u'),
      margin: const EdgeInsets.only(top: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE5E7EB)), borderRadius: BorderRadius.circular(10)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(child: Text(d.s('label'), style: const TextStyle(fontWeight: FontWeight.w600))),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(10)),
            child: Text('${roleLbl[d.s('role')] ?? d.s('role')}${org.isNotEmpty ? ' · ${org == 'rohan' ? 'Rohan' : 'HPCL'}' : ''}', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
          ),
        ]),
        Text('@$u', style: const TextStyle(fontSize: 11, color: _faint)),
        if (d.b('can_see_pw'))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Wrap(crossAxisAlignment: WrapCrossAlignment.center, spacing: 6, children: [
              const Text('Current password:', style: TextStyle(fontSize: 11.5)),
              if (d.s('password').isEmpty)
                const Text('not recorded — set a new one', style: TextStyle(fontSize: 11.5, color: _faint))
              else ...[
                Text(_show ? d.s('password') : '••••••••', key: Key('user-pw-$u'), style: const TextStyle(fontFamily: 'monospace', fontWeight: FontWeight.w700, fontSize: 12)),
                TextButton(key: Key('user-pw-show-$u'), style: TextButton.styleFrom(visualDensity: VisualDensity.compact), onPressed: () => setState(() => _show = !_show), child: Text(_show ? 'Hide' : 'Show')),
                if (d.s('pass_by').isNotEmpty) Text(d.s('pass_by') == u ? 'changed by the user' : 'set by ${d.s('pass_by')}', style: const TextStyle(fontSize: 11, color: _faint)),
              ],
            ]),
          ),
        const SizedBox(height: 8),
        DropdownButtonFormField<String>(
          key: Key('user-role-$u'),
          initialValue: roleLbl.containsKey(_role) ? _role : null,
          decoration: dec.copyWith(labelText: 'Role'),
          items: [for (final r in roles) DropdownMenuItem(value: r.s('value'), child: Text(r.s('label')))],
          onChanged: (v) => setState(() {
            _role = v ?? _role;
            _filter = '';   // onRoleChange: the access list starts again at "Select..."
            if (_role != 'zone') _org = '';
          }),
        ),
        if (access.isNotEmpty) ...[
          const SizedBox(height: 6),
          KeyedSubtree(
            key: ValueKey('access-$u-$_role'),
            child: DropdownButtonFormField<String>(
              key: Key('user-filter-$u'),
              initialValue: access.contains(_filter) ? _filter : '',
              isExpanded: true,
              decoration: dec.copyWith(labelText: 'Access'),
              items: [const DropdownMenuItem(value: '', child: Text('Select...')), for (final a in access.toSet()) DropdownMenuItem(value: a, child: Text(a, overflow: TextOverflow.ellipsis))],
              onChanged: (v) => _filter = v ?? '',
            ),
          ),
        ],
        if (_role == 'zone') ...[
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
            key: Key('user-org-$u'),
            initialValue: _orgs.any((o) => o.$1 == _org) ? _org : '',
            decoration: dec.copyWith(labelText: 'Orders'),
            items: [for (final o in _orgs) DropdownMenuItem(value: o.$1, child: Text(o.$2))],
            onChanged: (v) => _org = v ?? '',
          ),
        ],
        const SizedBox(height: 6),
        TextField(key: Key('user-pass-$u'), controller: _pw, autocorrect: false, decoration: dec.copyWith(labelText: 'Pass', hintText: 'New password')),
        const SizedBox(height: 8),
        Wrap(spacing: 6, runSpacing: 6, children: [
          FilledButton(key: Key('user-save-$u'), onPressed: _save, child: const Text('Save Changes')),
          OutlinedButton.icon(
            key: Key('user-cols-$u'),
            onPressed: _cols,
            icon: const Icon(Icons.grid_view, size: 16),
            label: Text('Column Permissions${_hidden.isNotEmpty ? ' (${_hidden.length} hidden)' : ''}'),
          ),
          OutlinedButton(
            key: Key('user-delete-$u'),
            style: OutlinedButton.styleFrom(foregroundColor: const Color(0xFFE02424)),
            onPressed: _delete,
            child: const Text('Delete'),
          ),
        ]),
      ]),
    );
  }
}

class _ColPermsDialog extends StatefulWidget {
  const _ColPermsDialog({required this.label, required this.cols, required this.hidden});
  final String label;
  final List<J> cols;
  final List<String> hidden;
  @override
  State<_ColPermsDialog> createState() => _ColPermsDialogState();
}

class _ColPermsDialogState extends State<_ColPermsDialog> {
  late final _on = {for (final c in widget.cols) c.s('key'): !widget.hidden.contains(c.s('key'))};

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Column Permissions'),
          Text(widget.label, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w400)),
        ]),
        content: SizedBox(
          width: 380,
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Checked columns are visible to this user. Unchecked columns are completely hidden.', style: TextStyle(fontSize: 11, color: _faint)),
            const SizedBox(height: 6),
            Row(children: [
              TextButton(key: const Key('cols-all'), onPressed: () => setState(() => _on.updateAll((_, _) => true)), child: const Text('Select All')),
              TextButton(key: const Key('cols-none'), onPressed: () => setState(() => _on.updateAll((_, _) => false)), child: const Text('Deselect All')),
            ]),
            Flexible(
              child: ListView(shrinkWrap: true, children: [
                for (final c in widget.cols)
                  CheckboxListTile(
                    key: Key('col-${c.s('key')}'),
                    dense: true,
                    value: _on[c.s('key')],
                    title: Text(c.s('label'), style: const TextStyle(fontSize: 13)),
                    secondary: Text(_on[c.s('key')]! ? 'Visible' : 'Hidden', style: TextStyle(fontSize: 10, color: _on[c.s('key')]! ? const Color(0xFF059669) : const Color(0xFFDC2626))),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (v) => setState(() => _on[c.s('key')] = v ?? false),
                  ),
              ]),
            ),
          ]),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
          FilledButton(
            key: const Key('cols-save'),
            onPressed: () => Navigator.pop(context, [for (final c in widget.cols) if (_on[c.s('key')] == false) c.s('key')]),
            child: const Text('Save Permissions'),
          ),
        ],
      );
}
