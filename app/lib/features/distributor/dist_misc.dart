import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../admin/admin_widgets.dart';
import 'distributor_data.dart';

/// "HP DEF - 1X20L" -> "1X20L" (the web's column heads).
String _short(String s) => s.replaceFirst(RegExp(r'^HP DEF - '), '');

/// The inventory table (distributor.js invTable): the Distributor's own holding, or for the Super Admin Rohan's stock, every Distributor and the totals.
class DistInventoryTable extends StatelessWidget {
  const DistInventoryTable({super.key, required this.data, required this.admin});
  final J data;
  final bool admin;

  @override
  Widget build(BuildContext context) {
    final cols = data.strings('items');
    final rows = data.list('rows');
    Widget line(String label, List<num?> vals, num? tot, {bool bold = false, String? sub}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontWeight: bold ? FontWeight.w700 : FontWeight.w600)),
            if (sub != null) Hint(sub),
            Wrap(spacing: 14, children: [
              for (var i = 0; i < cols.length; i++) Text('${_short(cols[i])}: ${vals[i] == null ? 'no limit' : fmtN(vals[i]!)}', style: const TextStyle(fontSize: 13)),
              Text('Total: ${tot == null ? '—' : fmtN(tot)} EA', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700)),
            ]),
          ]),
        );
    if (!admin) {
      final d = rows.isEmpty ? const J({}) : rows.first;
      return line('Your inventory', [for (final c in cols) d.obj('by_item').n(c)], d.n('ea'), bold: true);
    }
    final ro = data.list('rohan');
    final rv = [for (final c in cols) ro.where((x) => x.s('item') == c).firstOrNull?.nn('ea')];
    final dv = [for (final c in cols) data.obj('totals').n(c)];
    final gv = [for (var i = 0; i < cols.length; i++) rv[i] == null ? null : rv[i]! + dv[i]];
    num? sumOrNull(List<num?> l) => l.any((x) => x == null) ? null : l.fold<num>(0, (a, b) => a + b!);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      line('Rohan Energy', rv, sumOrNull(rv), bold: true, sub: 'available stock${data.b('stock_enabled') ? '' : ' (stock limits are switched off)'}'),
      const Divider(height: 8),
      for (final d in rows) line(d.s('dist'), [for (final c in cols) d.obj('by_item').n(c)], d.n('ea')),
      const Divider(height: 8),
      line('All Distributors', dv, data.n('total_ea'), bold: true),
      line('Total HP DEF inventory', gv, sumOrNull(gv), bold: true, sub: 'Rohan + Distributors'),
    ]);
  }
}

/// My Inventory (page dinv): what the Distributor holds from completed Purchase Orders.
class DistInventoryPage extends ConsumerWidget {
  const DistInventoryPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(poInventoryProvider);
    final v = a.value;
    if (v == null) return a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(poInventoryProvider)) : const LoadingView();
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(poInventoryProvider),
      child: ListView(key: const Key('dist-inventory'), padding: const EdgeInsets.fromLTRB(14, 4, 14, 32), children: [
        SectionCard(title: 'My inventory (HP DEF)', sub: 'What you hold from completed Purchase Orders.', children: [
          DistInventoryTable(data: v, admin: false),
          const Hint('Units are added to your inventory when a Purchase Order is completed (invoice uploaded, payment confirmed and payment receipt uploaded).'),
        ]),
      ]),
    );
  }
}

/// The card the Super Admin's Inventory page shows under its own cards (orders.js leaves #po-inv-card for distributor.js).
class DistInventoryCard extends ConsumerWidget {
  const DistInventoryCard({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(poInventoryProvider);
    final v = a.value;
    return SectionCard(
      key: const Key('dist-inv-card'),
      title: 'Distributor inventory (HP DEF)',
      sub: "Total inventory of HP DEF: Rohan Energy's own stock plus what each Distributor holds. Only completed Purchase Orders count for a Distributor.",
      children: [
        if (v == null) a.hasError ? Text(ErrorView.messageOf(a.error!), style: const TextStyle(color: kRed)) : const Padding(padding: EdgeInsets.all(8), child: LinearProgressIndicator()) else DistInventoryTable(data: v, admin: true),
      ],
    );
  }
}

/// A Distributor's own profile (distributor.js): its details, and the phone number and e-mail it may change.
class DistProfileScreen extends ConsumerStatefulWidget {
  const DistProfileScreen({super.key});
  @override
  ConsumerState<DistProfileScreen> createState() => _DistProfileScreenState();
}

class _DistProfileScreenState extends ConsumerState<DistProfileScreen> {
  final phone = TextEditingController(), email = TextEditingController();
  bool loaded = false, busy = false;
  String err = '';
  Map<String, String> fe = {};

  @override
  void dispose() {
    phone.dispose();
    email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final m = ScaffoldMessenger.of(context);
    setState(() {
      busy = true;
      err = '';
      fe = {};
    });
    try {
      await ref.read(distRepositoryProvider).saveProfile(phone: phone.text.trim(), email: email.text.trim());
      ref.invalidate(poProfileProvider);
      m.showSnackBar(const SnackBar(content: Text('Profile saved')));
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          err = e.message;
          fe = e.fields;
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(poProfileProvider);
    final p = a.value;
    if (p != null && !loaded) {
      loaded = true;
      phone.text = p.s('phone');
      email.text = p.s('email');
    }
    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
      body: p == null
          ? (a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(poProfileProvider)) : const LoadingView())
          : ListView(padding: const EdgeInsets.all(14), children: [
              SectionCard(title: p.s('label'), sub: 'Distributor · ${p.s('username')}', children: [
                KV('Zones', p.strings('zones').join(', ')),
                KV('Regions', p.strings('regions').join(', ')),
                KV('Districts', p.strings('districts').join(', ')),
                KV('Password set', fmtDate(p.sn('pass_at'))),
                const Divider(height: 24),
                TextField(key: const Key('dp-phone'), controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Phone number', errorText: fe['phone'], border: const OutlineInputBorder())),
                const SizedBox(height: 10),
                TextField(key: const Key('dp-email'), controller: email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: 'E-mail', errorText: fe['email'], border: const OutlineInputBorder())),
                ErrText(fe.isEmpty ? err : ''),
                const SizedBox(height: 10),
                BusyButton(key: const Key('dp-save'), label: 'Save', busy: busy, onPressed: _save),
              ]),
            ]),
    );
  }
}

// ── the Super Admin's Distributors ───────────────────────────────────────────

const _pageLabels = {
  'dnew': 'New Purchase',
  'dpo': 'Purchase Orders',
  'dinv': 'My Inventory',
  'dashboard': 'Dashboard',
  'rawdata': 'Raw Data',
  'mis': 'MIS',
  'approvals': 'Approvals',
  'allorders': 'Orders',
  'returns': 'Returns',
  'foc': 'FOC',
  'sap': 'SAP Nos.',
  'roreport': 'RO Report',
};

/// Distributors (Users & Zones, Rohan Energy Super Admin): the list with Edit / Delete and "Add Distributor".
class DistributorsScreen extends ConsumerWidget {
  const DistributorsScreen({super.key});

  Future<void> _delete(BuildContext context, WidgetRef ref, J d) async {
    final m = ScaffoldMessenger.of(context);
    final repo = ref.read(distRepositoryProvider);
    try {
      final r = await repo.deleteDistributor(d.i('id'));
      if (!context.mounted) return;
      final by = r.obj('by_status').m.entries.map((e) => '${e.value} ${e.key}').join(', ');
      final pos = r.i('pos');
      final ok = await confirmDialog(
        context,
        'Delete Distributor ${d.s('username')}?',
        '${d.s('label')}\n\n• The profile and its login are deleted.\n'
            '• ${pos > 0 ? '$pos Purchase Order${pos == 1 ? '' : 's'} ($by) are deleted with it, with ${r.i('files')} uploaded file${r.i('files') == 1 ? '' : 's'} (invoice and payment receipts).' : 'It has no Purchase Orders.'}\n'
            '${r.i('inventory_ea') > 0 ? '• Its inventory of ${fmtN(r.i('inventory_ea'))} EA is removed from the Distributor totals.\n' : ''}'
            '• This cannot be undone. To keep the history, use Edit instead.',
        'Yes, delete this Distributor',
        danger: true,
      );
      if (!ok) return;
      await repo.deleteDistributor(d.i('id'), confirm: true);
      ref.invalidate(distributorsProvider);
      m.showSnackBar(const SnackBar(content: Text('Distributor deleted')));
    } catch (e) {
      m.showSnackBar(SnackBar(content: Text(ErrorView.messageOf(e))));
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(distributorsProvider);
    final l = a.value;
    return Scaffold(
      appBar: AppBar(title: const Text('Distributors')),
      floatingActionButton: FloatingActionButton.extended(
        key: const Key('add-distributor'),
        onPressed: () async {
          if (await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const DistributorForm())) == true) ref.invalidate(distributorsProvider);
        },
        icon: const Icon(Icons.add),
        label: const Text('Distributor'),
      ),
      body: l == null
          ? (a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(distributorsProvider)) : const LoadingView())
          : RefreshIndicator(
              onRefresh: () async => ref.invalidate(distributorsProvider),
              child: ListView(key: const Key('distributors-list'), padding: const EdgeInsets.fromLTRB(12, 8, 12, 90), children: [
                const Hint('A Distributor places Purchase Orders for HP DEF with Rohan Energy and confirms the payment. It signs in on the “Rohan Energy” tab with its username and password. Its data pages show only its own area (regions and districts).'),
                if (l.isEmpty) const Padding(padding: EdgeInsets.all(24), child: Text('No Distributor yet.', textAlign: TextAlign.center)),
                for (final d in l)
                  Card(
                    key: Key('dist-${d.s('username')}'),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Text(d.s('label'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                        Hint('${d.s('username')} · ${d.strings('zones').length} zone(s) · ${d.strings('regions').length} region(s) · ${d.obj('districts').m.values.fold<int>(0, (t, v) => t + (v is List ? v.length : 0))} district(s)'),
                        Text('${d.i('pos')} Purchase Order${d.i('pos') == 1 ? '' : 's'}${d.i('pending') > 0 ? ' (${d.i('pending')} pending)' : ''}', style: const TextStyle(fontSize: 13)),
                        Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                          TextButton(
                            key: Key('dist-edit-${d.s('username')}'),
                            onPressed: () async {
                              if (await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => DistributorForm(existing: d))) == true) ref.invalidate(distributorsProvider);
                            },
                            child: const Text('Edit'),
                          ),
                          TextButton(key: Key('dist-del-${d.s('username')}'), style: TextButton.styleFrom(foregroundColor: kRed), onPressed: () => _delete(context, ref, d), child: const Text('Delete')),
                        ]),
                      ]),
                    ),
                  ),
              ]),
            ),
    );
  }
}

/// Add / edit a Distributor: name, login, password, contact, regions with their districts, and the pages it can use.
class DistributorForm extends ConsumerStatefulWidget {
  const DistributorForm({super.key, this.existing});
  final J? existing;
  @override
  ConsumerState<DistributorForm> createState() => _DistributorFormState();
}

class _DistributorFormState extends ConsumerState<DistributorForm> {
  late final label = TextEditingController(text: widget.existing?.s('label') ?? '');
  late final user = TextEditingController(text: widget.existing?.s('username') ?? '');
  final password = TextEditingController();
  late final phone = TextEditingController(text: widget.existing?.s('phone') ?? '');
  late final email = TextEditingController(text: widget.existing?.s('email') ?? '');
  final regions = <String, Set<String>>{};   // region -> districts ticked
  late final Set<String> pages = widget.existing == null ? {..._pageLabels.keys} : widget.existing!.strings('pages').toSet();
  J geo = const J({});
  bool loaded = false, busy = false;
  String err = '';
  Map<String, String> fe = {};
  String search = '';

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    if (e != null) {
      for (final r in e.strings('regions')) {
        regions[r] = {...e.obj('districts').strings(r)};
      }
    }
    ref.read(distRepositoryProvider).geo().then((g) {
      if (mounted) {
        setState(() {
          geo = g;
          loaded = true;
        });
      }
    }).catchError((Object x) {
      if (mounted) {
        setState(() {
          err = ErrorView.messageOf(x);
          loaded = true;
        });
      }
    });
  }

  @override
  void dispose() {
    for (final c in [label, user, password, phone, email]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    setState(() {
      busy = true;
      err = '';
      fe = {};
    });
    final nav = Navigator.of(context);
    try {
      await ref.read(distRepositoryProvider).saveDistributor({
        'id': widget.existing?.i('id') ?? 0,
        'label': label.text.trim(),
        if (widget.existing == null) 'username': user.text.trim(),
        'password': password.text,
        'phone': phone.text.trim(),
        'email': email.text.trim(),
        'regions': regions.keys.toList(),
        'districts': {for (final e in regions.entries) e.key: e.value.toList()},
        'pages': pages.toList(),
      });
      nav.pop(true);
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          err = e.message;
          fe = {...e.fields, if (e.fields['username'] != null) 'user': e.fields['username']!};
        });
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final edit = widget.existing != null;
    final names = geo.m.keys.where((r) => r.toLowerCase().contains(search.toLowerCase()) || regions.containsKey(r)).toList()..sort();
    return Scaffold(
      appBar: AppBar(title: Text(edit ? 'Edit Distributor ${user.text}' : 'Add Distributor')),
      body: ListView(key: const Key('distributor-form'), padding: const EdgeInsets.fromLTRB(14, 8, 14, 32), children: [
        TextField(key: const Key('df-label'), controller: label, decoration: InputDecoration(labelText: 'Distributor name *', errorText: fe['label'], border: const OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(key: const Key('df-user'), controller: user, enabled: !edit, autocorrect: false, decoration: InputDecoration(labelText: 'Username (login) *', errorText: fe['username'], border: const OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(key: const Key('df-password'), controller: password, obscureText: true, decoration: InputDecoration(labelText: edit ? 'New password (leave empty to keep)' : 'Password * (at least 8 characters)', errorText: fe['password'], border: const OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(key: const Key('df-phone'), controller: phone, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: 'Phone number', errorText: fe['phone'], border: const OutlineInputBorder())),
        const SizedBox(height: 10),
        TextField(key: const Key('df-email'), controller: email, keyboardType: TextInputType.emailAddress, decoration: InputDecoration(labelText: 'E-mail', errorText: fe['email'], border: const OutlineInputBorder())),
        SectionCard(title: 'Area', sub: 'Tick its regions, then the districts of each. Its data pages show only this area.', children: [
          TextField(onChanged: (t) => setState(() => search = t), decoration: const InputDecoration(isDense: true, prefixIcon: Icon(Icons.search), hintText: 'Search regions', border: OutlineInputBorder())),
          if (!loaded) const Padding(padding: EdgeInsets.all(12), child: LinearProgressIndicator()),
          for (final r in names)
            ExpansionTile(
              key: Key('df-region-$r'),
              tilePadding: EdgeInsets.zero,
              leading: Checkbox(
                value: regions.containsKey(r),
                onChanged: (v) => setState(() {
                  if (v == true) {
                    regions[r] = {...geo.obj(r).m.keys};   // all its districts, as the web ticks them
                  } else {
                    regions.remove(r);
                  }
                }),
              ),
              title: Text(r, style: const TextStyle(fontSize: 14)),
              subtitle: regions.containsKey(r) ? Text('${regions[r]!.length} of ${geo.obj(r).m.length} districts', style: const TextStyle(fontSize: 12)) : null,
              children: [
                for (final d in geo.obj(r).m.keys)
                  CheckboxListTile(
                    dense: true,
                    value: regions[r]?.contains(d) ?? false,
                    title: Text('$d (${geo.obj(r).i(d)} SAP)'),
                    onChanged: (v) => setState(() {
                      final s = regions.putIfAbsent(r, () => <String>{});
                      if (v == true) {
                        s.add(d);
                      } else {
                        s.remove(d);
                      }
                    }),
                  ),
              ],
            ),
          ErrText(fe['regions'] ?? fe['districts'] ?? ''),
        ]),
        SectionCard(title: 'Pages it can use', children: [
          Wrap(spacing: 6, children: [
            for (final e in _pageLabels.entries)
              FilterChip(key: Key('df-page-${e.key}'), label: Text(e.value), selected: pages.contains(e.key), onSelected: (v) => setState(() => v ? pages.add(e.key) : pages.remove(e.key))),
          ]),
          ErrText(fe['pages'] ?? ''),
        ]),
        ErrText(err),
        const SizedBox(height: 8),
        BusyButton(key: const Key('df-save'), label: edit ? 'Save' : '+ Create Distributor', busy: busy, onPressed: _save),
        const SizedBox(height: 4),
        TextButton(onPressed: () => context.pop(), child: const Text('Cancel')),
      ]),
    );
  }
}
