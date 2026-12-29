import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../admin/admin_widgets.dart';
import '../auth/application/session_controller.dart';
import 'users_data.dart';
import 'users_widgets.dart';

/// The add / edit forms of the user pages (orders.js addUser / openUserEdit, addRegional / addRegionalAdmin / openRegionalEdit, addSuperAdmin /
/// openSaEdit). The server's form (user_form) says what to offer; Save sends what the web's Save sends, and the server checks it again.

typedef FormKey = ({String kind, String username, String parent});

final userFormProvider = FutureProvider.autoDispose.family<J, FormKey>((ref, k) => ref.watch(usersRepositoryProvider).form(k.kind, username: k.username, parent: k.parent));

const _orgLabel = {'rohan': 'Rohan Energy', 'hpcl': 'HPCL'};

/// The frame of a form: loads it, shows the error under it and a Save button that is busy while saving.
class _FormFrame extends ConsumerWidget {
  const _FormFrame({required this.title, required this.k, required this.body, required this.save, required this.busy, required this.error, required this.button});
  final String title, button;
  final FormKey k;
  final Widget Function(J form) body;
  final VoidCallback save;
  final bool busy;
  final String? error;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(userFormProvider(k));
    final f = a.value;
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: f == null
          ? (a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(userFormProvider(k))) : const LoadingView())
          : ListView(
              key: const Key('form-list'),
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 32),
              children: [
                Card(child: Padding(padding: const EdgeInsets.fromLTRB(14, 12, 14, 14), child: body(f))),
                FormError(error),
                const SizedBox(height: 16),
                BusyButton(key: const Key('form-save'), label: button, busy: busy, onPressed: save),
              ],
            ),
    );
  }
}

// ── Zone Officer ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

class ZoneOfficerForm extends ConsumerStatefulWidget {
  const ZoneOfficerForm({super.key, this.username = ''});
  final String username;
  @override
  ConsumerState<ZoneOfficerForm> createState() => _ZoneOfficerFormState();
}

class _ZoneOfficerFormState extends ConsumerState<ZoneOfficerForm> {
  final name = TextEditingController(), user = TextEditingController(), pass = TextEditingController(), email = TextEditingController(), mobile = TextEditingController();
  String org = '';
  List<PickZone>? zones;
  List<PageBox>? pages;
  bool busy = false;
  String? error;
  bool get edit => widget.username.isNotEmpty;
  FormKey get k => (kind: 'zo', username: widget.username, parent: '');

  @override
  void dispose() {
    for (final c in [name, user, pass, email, mobile]) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(J f) {
    if (zones != null) return;
    zones = PickZone.of(f.list('zones'));
    pages = PageBox.of(f);
    final u = f.obj('user');
    org = edit ? u.s('org') : (f.list('orgs').isEmpty ? '' : f.list('orgs').first.s('value'));
    if (edit) {
      name.text = u.s('label');
      user.text = u.s('username');
      email.text = u.s('email');
      mobile.text = u.s('mobile');
    }
  }

  Future<void> _save() async {
    final f = ref.read(userFormProvider(k)).value;
    if (f == null) return;
    final label = name.text.trim(), un = user.text.trim(), pw = pass.text.trim();
    setState(() => error = null);
    final zb = zoneBody(zones!, f.s('send_ros'));
    Map<String, Object?> body;
    if (!edit) {
      if (label.isEmpty || un.isEmpty || pw.isEmpty) return setState(() => error = fillIn);
      if (pw.length < 8) return setState(() => error = passwordShort);
      if (zb == null) return setState(() => error = 'Tick at least one zone (or region).');
      body = {'username': un, 'password': pw, 'label': label, 'role': 'zone', 'org': org, ...zb};
    } else {
      final u = f.obj('user');
      if (label.isEmpty) return setState(() => error = 'Enter a name.');
      if (zb == null) return setState(() => error = 'Tick at least one zone (or region).');
      if (!usernameRe.hasMatch(un)) return setState(() => error = usernameError);
      if (u.s('org') != org && f.i('kids') > 0) {
        final c = f.obj('org_confirm');
        final text = c.s('text').replaceAll('%label%', u.s('label')).replaceAll('%from%', _orgLabel[u.s('org')] ?? u.s('org')).replaceAll('%to%', _orgLabel[org] ?? org);
        if (!await confirmDialog(context, c.s('title'), text, 'Change')) return;
      }
      body = {'username': widget.username, 'role': 'zone', 'label': label, 'org': org, 'email': email.text.trim(), 'mobile': mobile.text.trim(), ...zb};
      if (pages != null) {
        final pg = pagesPicked(pages!);
        if (pg.error != null) return setState(() => error = pg.error);
        body['hidden_pages'] = pg.hidden;
      }
      if (un != widget.username) body['new_username'] = un;
    }
    if (!mounted) return;
    setState(() => busy = true);
    final m = ScaffoldMessenger.of(context), nav = GoRouter.of(context);
    try {
      await ref.read(usersRepositoryProvider).act(edit ? 'update_user_access' : 'add_user', body);
      m.showSnackBar(SnackBar(content: Text(edit ? 'Zone Officer updated' : 'Zone Officer $un created')));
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
  Widget build(BuildContext context) => _FormFrame(
    title: edit ? 'Edit Zone Officer — ${widget.username}' : 'Add Zone Officer',
    k: k,
    busy: busy,
    error: error,
    button: edit ? 'Save changes' : '+ Create Zone Officer',
    save: _save,
    body: (f) {
      _init(f);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!edit)
            const Hint(
              'A Zone Officer handles a whole zone for Rohan Energy or HPCL, and can then create the Regional Officers (one region + its sales areas) under them. Share the credentials with the user yourself. They can change their own password later; you will see the new one in the list and can replace it at any time.',
            ),
          FormBox(name, 'Full name', hint: 'e.g. Rahul Verma', maxLength: 60),
          FormBox(user, 'Username', hint: 'letters, numbers, _', maxLength: 40),
          if (!edit) FormBox(pass, 'Password', hint: 'Min 8 characters', password: true),
          if (edit) ...[
            FormBox(email, 'E-mail', keyboard: TextInputType.emailAddress, maxLength: 80),
            FormBox(mobile, 'Mobile', keyboard: TextInputType.phone, maxLength: 20),
            const Hint('Changing the username keeps all their orders and Regional Officers; they sign in with the new username and the same password. Use Reset password in the list to change the password.'),
          ],
          FormSelect(label: 'Organization', value: org, options: [for (final o in f.list('orgs')) (o.s('value'), o.s('label'))], onChanged: (v) => setState(() => org = v)),
          Hint(f.s('org_hint')),
          const SizedBox(height: 14),
          Text(edit ? 'Zones & regions' : 'Zones & regions *', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          ZonePicker(zones: zones!, onChanged: () => setState(() {})),
          Hint(f.s('zones_hint')),
          if (pages != null) PageAccess(pages: pages!, onChanged: () => setState(() {})),
        ],
      );
    },
  );
}

// ── Regional Officer ─────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

class RegionalOfficerForm extends ConsumerStatefulWidget {
  const RegionalOfficerForm({super.key, this.username = '', this.parent = ''});
  final String username, parent;
  @override
  ConsumerState<RegionalOfficerForm> createState() => _RegionalOfficerFormState();
}

class _RegionalOfficerFormState extends ConsumerState<RegionalOfficerForm> {
  final name = TextEditingController(), user = TextEditingController(), pass = TextEditingController(), email = TextEditingController(), mobile = TextEditingController();
  bool ready = false;
  String org = '', parent = '', region = '', initialParent = '';
  final on = <String>{};
  List<PageBox>? pages;
  bool busy = false;
  String? error;
  bool get edit => widget.username.isNotEmpty;
  FormKey get k => (kind: 'ro', username: widget.username, parent: widget.parent);

  @override
  void dispose() {
    for (final c in [name, user, pass, email, mobile]) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(J f) {
    if (ready) return;
    ready = true;
    pages = PageBox.of(f);
    parent = f.s('parent');
    if (edit) {
      final u = f.obj('user');
      name.text = u.s('label');
      user.text = u.s('username');
      email.text = u.s('email');
      mobile.text = u.s('mobile');
      org = u.s('org');
      region = u.s('region');
      on.addAll(u.strings('sales_areas'));
      if (f['parents'] is Map && !_parentsOf(f).any((p) => p.s('username') == parent)) parent = '';
    }
    initialParent = parent;
  }

  /// The Zone Officers to choose from: every one (add, Super Admin), or those of the chosen organization (edit, Super Admin).
  List<J> _parentsOf(J f) => f['parents'] is List ? f.list('parents') : (f['parents'] is Map ? f.obj('parents').list(org) : const []);

  /// The regions offered: the Zone Officer's own (no parents), else the regions of the Zone Officer chosen (edit: as the server gave them until
  /// another Zone Officer is chosen).
  List<J> _regionsOf(J f) {
    if (f['parents'] == null) return f.list('regions');
    final p = _parentsOf(f).where((x) => x.s('username') == parent).firstOrNull;
    if (p != null) return p.list('regions');
    return edit && f['regions'] != null && parent == initialParent ? f.list('regions') : const [];
  }

  /// orders.js reRegion: another Zone Officer keeps the region (and its ticks) only if it is one of theirs.
  void _setParent(J f, String v) => setState(() {
    parent = v;
    if (!_regionsOf(f).any((r) => r.s('value') == region)) {
      region = '';
      on.clear();
    }
  });

  Future<void> _save() async {
    final f = ref.read(userFormProvider(k)).value;
    if (f == null) return;
    final label = name.text.trim(), un = user.text.trim(), pw = pass.text.trim();
    final regions = _regionsOf(f);
    final ro = regions.any((r) => r.s('value') == region) ? region : '';
    final rname = regions.where((r) => r.s('value') == ro).firstOrNull?.s('name') ?? '';
    final sas = salesAreasPicked(f.obj('sales_areas').strings(ro), on);
    final sup = f['parents'] != null;
    setState(() => error = null);
    Map<String, Object?> body;
    if (!edit) {
      if (sup && parent.isEmpty) return setState(() => error = 'Choose the Zone Officer.');
      if (label.isEmpty || un.isEmpty || pw.isEmpty) return setState(() => error = fillIn);
      if (pw.length < 8) return setState(() => error = passwordShort);
      if (ro.isEmpty) return setState(() => error = 'Choose the region.');
      if (sas.isEmpty) return setState(() => error = 'Tick at least one sales area of $rname.');
      body = {if (sup) 'parent': parent, 'username': un, 'password': pw, 'label': label, 'ro': ro, 'sales_areas': sas};
    } else {
      if (label.isEmpty) return setState(() => error = 'Enter a name.');
      if (sup && parent.isEmpty) return setState(() => error = 'Choose the Zone Officer this officer works under.');
      if (ro.isEmpty) return setState(() => error = 'Choose the region.');
      if (sas.isEmpty) return setState(() => error = 'Tick at least one sales area of $rname.');
      if (!usernameRe.hasMatch(un)) return setState(() => error = usernameError);
      body = {'username': widget.username, 'label': label, 'ro': ro, 'sales_areas': sas, 'email': email.text.trim(), 'mobile': mobile.text.trim()};
      if (pages != null) {
        final pg = pagesPicked(pages!);
        if (pg.error != null) return setState(() => error = pg.error);
        body['hidden_pages'] = pg.hidden;
      }
      if (un != widget.username) body['new_username'] = un;
      if (sup) body['parent'] = parent;
    }
    setState(() => busy = true);
    final m = ScaffoldMessenger.of(context), nav = GoRouter.of(context);
    try {
      await ref.read(usersRepositoryProvider).act(edit ? 'update_regional_officer' : 'add_regional_officer', body);
      m.showSnackBar(SnackBar(content: Text(edit ? 'Regional Officer updated' : 'Regional Officer $un created')));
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
  Widget build(BuildContext context) => _FormFrame(
    title: edit ? 'Edit Regional Officer — ${widget.username}' : 'Add Regional Officer',
    k: k,
    busy: busy,
    error: error,
    button: edit ? 'Save changes' : '+ Create Regional Officer',
    save: _save,
    body: (f) {
      _init(f);
      final regions = _regionsOf(f);
      final parents = _parentsOf(f);
      final sup = f['parents'] != null;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!edit && sup)
            const Hint(
              'Create a Regional Officer under any Zone Officer. They get that officer\'s organisation and zone, one region of it and the sales areas (SA) you tick. They appear in the Zone Officer\'s own “Regional Officers” list too.',
            ),
          if (edit && sup) ...[
            FormSelect(
              label: 'Organization',
              value: org,
              options: [for (final o in f.list('orgs')) (o.s('value'), o.s('label'))],
              onChanged: (v) => setState(() {
                org = v;
                _setParent(f, '');
              }),
            ),
            const Hint('To move this officer to the other organization, change the Organization and choose a Zone Officer of it. The organization always follows the Zone Officer.'),
          ],
          if (sup)
            FormSelect(
              label: edit ? 'Works under (Zone Officer)' : 'Zone Officer *',
              value: parent,
              hint: 'Select Zone Officer…',
              options: [for (final p in parents) (p.s('username'), p.s('label'))],
              onChanged: (v) => _setParent(f, v),
            ),
          FormBox(name, 'Full name', hint: 'e.g. Rahul Verma', maxLength: 60),
          FormBox(user, 'Username', hint: 'letters, numbers, _', maxLength: 40),
          if (!edit) FormBox(pass, 'Password', hint: 'Min 8 characters', password: true),
          if (edit) ...[
            FormBox(email, 'E-mail', keyboard: TextInputType.emailAddress, maxLength: 80),
            FormBox(mobile, 'Mobile', keyboard: TextInputType.phone, maxLength: 20),
            const Hint('Changing the username keeps all their orders; they sign in with the new username and the same password. Use Reset password in the list to change the password.'),
          ],
          if (!edit && sup && parent.isEmpty)
            const Hint('Choose a Zone Officer to pick the region and sales areas.')
          else ...[
            FormSelect(
              label: 'Region *',
              value: region,
              hint: 'Select region…',
              options: [for (final r in regions) (r.s('value'), r.s('name'))],
              onChanged: (v) => setState(() {
                region = v;
                on.clear();   // another region: its sales areas, none ticked
              }),
            ),
            const SizedBox(height: 12),
            Text('Sales areas (SA) * — tick every sales area this officer handles', style: Theme.of(context).textTheme.titleSmall),
            const SizedBox(height: 4),
            SalesAreaPicker(region: region, list: f.obj('sales_areas').strings(region), info: f['sa_info'] == null ? null : f.obj('sa_info').obj(region), on: on, onChanged: () => setState(() {})),
          ],
          if (pages != null) PageAccess(pages: pages!, onChanged: () => setState(() {})),
        ],
      );
    },
  );
}

// ── Super Admin ──────────────────────────────────────────────────────────────────────────────────────────────────────────────────────────

class SuperAdminForm extends ConsumerStatefulWidget {
  const SuperAdminForm({super.key, this.username = ''});
  final String username;
  @override
  ConsumerState<SuperAdminForm> createState() => _SuperAdminFormState();
}

class _SuperAdminFormState extends ConsumerState<SuperAdminForm> {
  final name = TextEditingController(), user = TextEditingController(), pass = TextEditingController(), email = TextEditingController(), mobile = TextEditingController();
  String type = 'rohan';
  List<PickZone>? states;
  List<PageBox>? pages;
  bool busy = false;
  String? error;
  bool get edit => widget.username.isNotEmpty;
  FormKey get k => (kind: 'sa', username: widget.username, parent: '');

  @override
  void dispose() {
    for (final c in [name, user, pass, email, mobile]) {
      c.dispose();
    }
    super.dispose();
  }

  void _init(J f) {
    if (states != null) return;
    states = PickZone.of(f.list('states'));
    pages = PageBox.of(f);
    if (edit) {
      final u = f.obj('user');
      name.text = u.s('label');
      user.text = u.s('username');
      email.text = u.s('email');
      mobile.text = u.s('mobile');
      type = u.s('org');
    }
  }

  Future<void> _save() async {
    final label = name.text.trim(), un = user.text.trim(), pw = pass.text.trim();
    final st = statesPicked(states!);
    setState(() => error = null);
    Map<String, Object?> body;
    if (!edit) {
      if (label.isEmpty || un.isEmpty || pw.isEmpty) return setState(() => error = fillIn);
      if (pw.length < 8) return setState(() => error = passwordShort);
      if (st.states.isEmpty) return setState(() => error = 'Tick at least one state whose orders this Super Admin approves.');
      body = {'username': un, 'password': pw, 'label': label, 'org': type, if (!st.all) 'states': st.states};   // everything ticked = every state: nothing is sent
    } else {
      if (label.isEmpty) return setState(() => error = 'Enter a name.');
      if (st.states.isEmpty) return setState(() => error = 'Tick at least one state.');
      if (!usernameRe.hasMatch(un)) return setState(() => error = usernameError);
      body = {'username': widget.username, 'label': label, if (st.all) 'all_states': true else 'states': st.states, 'email': email.text.trim(), 'mobile': mobile.text.trim()};
      if (pages != null) {
        final pg = pagesPicked(pages!);
        if (pg.error != null) return setState(() => error = pg.error);
        body['hidden_pages'] = pg.hidden;
      }
      if (un != widget.username) body['new_username'] = un;
    }
    setState(() => busy = true);
    final m = ScaffoldMessenger.of(context), nav = GoRouter.of(context);
    try {
      await ref.read(usersRepositoryProvider).act(edit ? 'update_super_admin' : 'add_super_admin', body);
      final s = ref.read(sessionProvider).value;
      if (edit && un != widget.username && s is AuthSignedIn && s.session.user.username == widget.username) {
        await ref.read(sessionProvider.notifier).refreshSession();   // this Super Admin renamed their own account: the app's sign-in follows (as on the web)
      }
      m.showSnackBar(SnackBar(content: Text(edit ? 'Super Admin updated' : '${type == 'hpcl' ? 'HPCL' : 'Rohan Energy'} Super Admin $un created')));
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
  Widget build(BuildContext context) => _FormFrame(
    title: edit ? 'Edit Super Admin — ${widget.username}' : 'Add Super Admin',
    k: k,
    busy: busy,
    error: error,
    button: edit ? 'Save changes' : '+ Create Super Admin',
    save: _save,
    body: (f) {
      _init(f);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!edit)
            const Hint(
              'A Rohan Energy Super Admin has exactly the same rights as you. An HPCL Super Admin works for HPCL only: it does not see the Admin, Inventory or Permissions pages, creates and manages HPCL Zone / Regional Officers only, approves the orders Rohan Energy places, and can add and edit SAP numbers. Share the credentials with the person yourself.',
            ),
          if (edit) Text(type == 'hpcl' ? 'HPCL Super Admin' : 'Rohan Energy Super Admin', style: Theme.of(context).textTheme.titleSmall),
          FormBox(name, 'Full name', hint: 'e.g. Dinesh', maxLength: 60),
          FormBox(user, 'Username', hint: 'letters, numbers, _', maxLength: 40),
          if (!edit) ...[
            FormBox(pass, 'Password', hint: 'Min 8 characters', password: true),
            FormSelect(label: 'Type', value: type, options: [for (final o in f.list('types')) (o.s('value'), o.s('label'))], onChanged: (v) => setState(() => type = v)),
          ],
          if (edit) ...[
            FormBox(email, 'E-mail', keyboard: TextInputType.emailAddress, maxLength: 80),
            FormBox(mobile, 'Mobile', keyboard: TextInputType.phone, maxLength: 20),
            const Hint('Changing the username keeps all their orders; they sign in with the new username and the same password. Each Super Admin changes their own password with Change password in the app (or Password at the top of the web).'),
          ],
          const SizedBox(height: 14),
          Text('States whose orders this Super Admin approves *', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          ZonePicker(zones: states!, states: true, onChanged: () => setState(() {})),
          Hint(
            edit
                ? 'Only the Pending Approvals are limited to the states ticked here; every other page shows everything.'
                : 'Every page shows everything to a Super Admin; only the Pending Approvals are limited to the states ticked here (all are ticked to start with — leave them all ticked to approve every state). A Rohan Energy Super Admin approves the orders HPCL places; an HPCL Super Admin approves the orders Rohan Energy places.',
          ),
          if (pages != null) PageAccess(pages: pages!, onChanged: () => setState(() {})),
        ],
      );
    },
  );
}
