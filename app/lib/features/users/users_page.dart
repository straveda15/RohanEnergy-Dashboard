import 'dart:async';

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

/// users_view for a page and its filters (Users & Zones: org, zone, search).
typedef UsersQuery = ({String page, String org, String zone, String q});

final usersViewProvider = FutureProvider.autoDispose.family<J, UsersQuery>(
  (ref, q) => ref.watch(usersRepositoryProvider).view(q.page, org: q.org, zone: q.zone, q: q.q),
);

/// Users & Zones (the Super Admins): the zone cards, every Zone Officer with the Regional Officers under them, the Super Admins (Rohan Energy
/// Super Admin), and the buttons that open the add forms and the officer import. orders.js drawZones / drawGroups / superAdminCards.
class UsersZonesPage extends ConsumerStatefulWidget {
  const UsersZonesPage({super.key});
  @override
  ConsumerState<UsersZonesPage> createState() => _UsersZonesPageState();
}

class _UsersZonesPageState extends ConsumerState<UsersZonesPage> {
  String org = '', zone = '', q = '';
  final _q = TextEditingController();
  Timer? _t;
  final open = <String>{};
  bool? allOpen;   // Open all / Close all (null = as the search decides)
  J? _last;
  UsersQuery get _key => (page: 'zones', org: org, zone: zone, q: q);

  @override
  void dispose() {
    _t?.cancel();
    _q.dispose();
    super.dispose();
  }

  void _reload() => ref.invalidate(usersViewProvider);

  Future<void> _act(String action, J r) async {
    if (await runUserAction(context, ref, action, r)) _reload();
  }

  Future<void> _convert() async {
    final m = ScaffoldMessenger.of(context);
    try {
      final j = await ref.read(usersRepositoryProvider).act('convert_to_sales_areas', {});
      final n = j.i('converted'), left = j.i('left');
      m.showSnackBar(SnackBar(content: Text('$n Regional Officer${n == 1 ? '' : 's'} converted${left > 0 ? ' — $left could not be placed and need their sales areas ticked by hand (Edit)' : ''}')));
      _reload();
    } on ApiException catch (e) {
      m.showSnackBar(SnackBar(content: Text('Could not convert: ${e.message}')));
    }
  }

  Future<void> _push(String path) async {
    if (await context.push<bool>(path) == true) _reload();
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(usersViewProvider(_key));
    if (a.value != null) _last = a.value;
    final j = a.value ?? _last;   // a new search or filter keeps the page (and the search box) on screen while it loads
    if (j == null || (a.hasError && a.value == null && !a.isLoading)) {
      return a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: _reload) : const LoadingView();
    }
    final f = j.obj('filters');
    final outline = Theme.of(context).colorScheme.outline;
    final cv = j['convert'] == null ? null : j.obj('convert');
    // orders.js: an "Admin" account (cannot delete) has no Super Admin cards
    final me = ref.watch(sessionProvider).value;
    final noDel = me is AuthSignedIn && me.session.user.nodelete;
    final sas = j['super_admins'] == null || noDel ? null : j.obj('super_admins');
    final groups = j.list('groups');
    return RefreshIndicator(
      onRefresh: () async => _reload(),
      child: ListView(
        key: const Key('zones-list'),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
        children: [
          if (a.isLoading) const LinearProgressIndicator(),
          if (cv != null)
            Note(
              '',
              color: kWarn,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(cv.s('title'), style: const TextStyle(fontWeight: FontWeight.w700)),
                  Text(cv.s('text')),
                  const SizedBox(height: 6),
                  FilledButton(key: const Key('sa-convert'), onPressed: _convert, child: const Text('Convert them now')),
                  Hint(cv.s('hint')),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton.icon(key: const Key('add-zo'), onPressed: () => _push('/users/zo'), icon: const Icon(Icons.person_add_alt), label: const Text('Zone Officer')),
                if (j.obj('add_regional').list('parents').isNotEmpty)
                  FilledButton.tonalIcon(key: const Key('add-ro'), onPressed: () => _push('/users/ro'), icon: const Icon(Icons.person_add_alt_1), label: const Text('Regional Officer')),
                OutlinedButton.icon(key: const Key('imp-open'), onPressed: () => _push('/users/import'), icon: const Icon(Icons.upload_file), label: const Text('Import from Excel')),
                if (sas != null)
                  OutlinedButton.icon(key: const Key('open-distributors'), onPressed: () => context.push('/distributors'), icon: const Icon(Icons.local_shipping_outlined), label: const Text('Distributors')),
                if (sas != null)
                  OutlinedButton.icon(key: const Key('add-sa'), onPressed: () => _push('/users/sa'), icon: const Icon(Icons.shield_outlined), label: const Text('Super Admin')),
              ],
            ),
          ),
          if (j.obj('add_regional').s('empty').isNotEmpty) Hint(j.obj('add_regional').s('empty')),
          SectionCard(
            title: 'Zone mapping',
            sub: 'Each zone needs at least one HPCL approving officer and one or more Rohan Energy officers. Orders are routed by zone.',
            children: [
              for (final c in j.list('cards')) _ZoneCard(c),
            ],
          ),
          if (sas != null)
            SectionCard(
              key: const Key('super-admins'),
              title: sas.s('title'),
              children: [
                for (final x in sas.list('list'))
                  ListTile(
                    key: Key('sa-${x.s('username')}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(text: x.s('label'), style: const TextStyle(fontWeight: FontWeight.w600)),
                          TextSpan(text: '  @${x.s('username')}', style: TextStyle(fontSize: 12.5, color: outline)),
                        ],
                      ),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(padding: const EdgeInsets.only(top: 2), child: OrgChip(x.s('org') == 'hpcl' ? 'hpcl' : 'admin', x.s('type'))),
                        Text('Approves orders of: ${x.s('states')}${x.s('states_more').isEmpty ? '' : ' ${x.s('states_more')}'}', style: const TextStyle(fontSize: 12.5)),
                        Text('Created by ${x.s('created_by')}', style: TextStyle(fontSize: 12, color: outline)),
                      ],
                    ),
                    trailing: PopupMenuButton<String>(
                      key: Key('sa-acts-${x.s('username')}'),
                      onSelected: (v) => _act(v, x),
                      itemBuilder: (_) => [
                        const PopupMenuItem(value: 'sa-edit', child: Text('Edit')),
                        if (!x.b('you')) const PopupMenuItem(value: 'pw', child: Text('Reset password')),
                        if (!x.b('you')) const PopupMenuItem(value: 'del', child: Text('Remove')),
                      ],
                      child: x.b('you') ? Padding(padding: const EdgeInsets.all(8), child: Text('You ⋮', style: TextStyle(color: outline))) : null,
                    ),
                  ),
              ],
            ),
          // filters
          Padding(
            padding: const EdgeInsets.only(top: 14),
            child: Row(
              children: [
                if (f['orgs'] != null) ...[
                  Expanded(
                    child: FormSelect(
                      label: 'Organization',
                      value: org,
                      options: [for (final o in f.list('orgs')) (o.s('value'), o.s('label'))],
                      onChanged: (v) => setState(() => org = v),
                    ),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: FormSelect(
                    label: 'Zone',
                    value: zone,
                    options: [for (final o in f.list('zones')) (o.s('value'), o.s('label'))],
                    onChanged: (v) => setState(() => zone = v),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: TextField(
              key: const Key('users-q'),
              controller: _q,
              decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search name, username, region, sales area…', border: OutlineInputBorder(), isDense: true),
              onChanged: (v) {
                _t?.cancel();
                _t = Timer(const Duration(milliseconds: 300), () => setState(() {
                  q = v;
                  allOpen = null;
                }));
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Row(
              children: [
                Expanded(child: Text(j.s('title'), key: const Key('ug-title'), style: Theme.of(context).textTheme.titleMedium)),
                TextButton(key: const Key('ug-all'), onPressed: () => setState(() => allOpen = true), child: const Text('Open all')),
                TextButton(
                  key: const Key('ug-none'),
                  onPressed: () => setState(() {
                    allOpen = false;
                    open.clear();
                  }),
                  child: const Text('Close all'),
                ),
              ],
            ),
          ),
          Wrap(
            spacing: 8,
            children: [
              for (final s in j.list('summary'))
                Row(mainAxisSize: MainAxisSize.min, children: [OrgChip(s.s('org'), s.s('label')), const SizedBox(width: 4), Text(s.s('text'), style: const TextStyle(fontSize: 12.5))]),
            ],
          ),
          if (j.s('empty').isNotEmpty) Padding(padding: const EdgeInsets.only(top: 24), child: EmptyView(message: j.s('empty'))),
          for (final g in groups) _group(g),
          if (j['orphans'] != null) _orphans(j.obj('orphans')),
        ],
      ),
    );
  }

  Widget _group(J g) {
    final z = g.obj('zone_officer');
    final u = z.s('username');
    final isOpen = allOpen == true || open.contains(u) || (allOpen == null && g.b('open'));
    final outline = Theme.of(context).colorScheme.outline;
    final contact = [z.s('email'), z.s('mobile')].where((x) => x.isNotEmpty).join(' · ');
    return Card(
      key: Key('ug-$u'),
      margin: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            key: Key('ug-toggle-$u'),
            onTap: () => setState(() {
              if (isOpen) {
                open.remove(u);
                if (allOpen == true) allOpen = null;
              } else {
                open.add(u);
              }
            }),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 0, 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(isOpen ? Icons.expand_more : Icons.chevron_right, color: outline),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          crossAxisAlignment: WrapCrossAlignment.center,
                          spacing: 6,
                          children: [
                            Text(z.s('label'), style: const TextStyle(fontWeight: FontWeight.w700)),
                            Text('@$u', style: TextStyle(fontSize: 12.5, color: outline)),
                            OrgChip(z.s('org'), z.s('org_short')),
                          ],
                        ),
                        Text('${z.s('zone_line')} · ${z.s('reg_line')}${contact.isEmpty ? '' : ' · $contact'}', style: TextStyle(fontSize: 12.5, color: outline)),
                        Text(z.s('kids'), key: Key('ug-kids-$u'), style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                        if (z['password'] != null) PasswordLine(z.obj('password'), id: u),
                      ],
                    ),
                  ),
                  PopupMenuButton<String>(
                    key: Key('acts-$u'),
                    onSelected: (v) => _act(v, z),
                    itemBuilder: (_) => const [
                      PopupMenuItem(value: 'ro-for', child: Text('+ Regional Officer')),
                      PopupMenuItem(value: 'edit', child: Text('Edit')),
                      PopupMenuItem(value: 'pw', child: Text('Reset password')),
                      PopupMenuItem(value: 'del', child: Text('Remove')),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (isOpen) ...[
            const Divider(height: 1),
            if (g.s('empty').isNotEmpty) Padding(padding: const EdgeInsets.all(12), child: Text(g.s('empty'), style: TextStyle(color: outline))),
            for (final r in g.list('regionals')) ...[OfficerTile(r: r, onAction: (v) => _act(v, r)), if (r != g.list('regionals').last) const Divider(height: 1, indent: 12)],
          ],
        ],
      ),
    );
  }

  Widget _orphans(J o) => Card(
    key: const Key('ug-orphans'),
    margin: const EdgeInsets.only(top: 10),
    color: const Color(0xFFFFFBEB),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(o.s('title'), style: const TextStyle(fontWeight: FontWeight.w700)),
              Hint(o.s('hint')),
              Text(o.s('count'), style: const TextStyle(fontWeight: FontWeight.w600)),
            ],
          ),
        ),
        for (final r in o.list('regionals')) ...[const Divider(height: 1), OfficerTile(r: r, onAction: (v) => _act(v, r))],
      ],
    ),
  );
}

class _ZoneCard extends StatelessWidget {
  const _ZoneCard(this.c);
  final J c;
  @override
  Widget build(BuildContext context) => Container(
    key: Key('zc-${c.s('zone')}'),
    margin: const EdgeInsets.only(bottom: 8),
    decoration: BoxDecoration(border: Border.all(color: const Color(0xFFE5E7EB)), borderRadius: BorderRadius.circular(8)),
    child: ExpansionTile(
      dense: true,
      tilePadding: const EdgeInsets.symmetric(horizontal: 12),
      childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
      expandedCrossAxisAlignment: CrossAxisAlignment.start,
      title: Text(c.s('zone'), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
      subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(c.s('count'), style: TextStyle(fontSize: 12, color: Theme.of(context).colorScheme.onSurfaceVariant)),
        for (final w in c.strings('warnings')) Text(w, style: const TextStyle(fontSize: 12, color: Color(0xFFB45309))),
      ]),
      children: [
        for (final o in c.list('officers'))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              children: [
                OrgChip(o.s('org'), o.s('org_short')),
                const SizedBox(width: 6),
                Expanded(child: Text('${o.s('label')} · ${o.s('zone_line')}', style: const TextStyle(fontSize: 12.5))),
              ],
            ),
          ),
        if (c.s('more').isNotEmpty) Hint(c.s('more')),
      ],
    ),
  );
}

/// Regional Officers (a Zone Officer): the officers they made, and the button that opens the add form. orders.js drawTeam.
class TeamPage extends ConsumerWidget {
  const TeamPage({super.key});
  static const _key = (page: 'team', org: '', zone: '', q: '');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(usersViewProvider(_key));
    final j = a.value;
    void reload() => ref.invalidate(usersViewProvider);
    if (j == null) return a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: reload) : const LoadingView();
    Future<void> act(String v, J r) async {
      if (await runUserAction(context, ref, v, r)) reload();
    }

    final list = j.list('regionals');
    return RefreshIndicator(
      onRefresh: () async => reload(),
      child: ListView(
        key: const Key('team-list'),
        padding: const EdgeInsets.fromLTRB(12, 4, 12, 32),
        children: [
          Note(j.s('intro')),
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: FilledButton.icon(
              key: const Key('add-ro'),
              onPressed: () async {
                if (await context.push<bool>('/users/ro') == true) reload();
              },
              icon: const Icon(Icons.person_add_alt_1),
              label: const Text('Add Regional Officer'),
            ),
          ),
          Padding(padding: const EdgeInsets.only(top: 14), child: Text(j.s('title'), key: const Key('team-title'), style: Theme.of(context).textTheme.titleMedium)),
          if (list.isEmpty) Padding(padding: const EdgeInsets.only(top: 24), child: EmptyView(message: j.s('empty'))),
          if (list.isNotEmpty)
            Card(
              margin: const EdgeInsets.only(top: 8),
              child: Column(children: [for (final r in list) ...[OfficerTile(r: r, onAction: (v) => act(v, r)), if (r != list.last) const Divider(height: 1)]]),
            ),
        ],
      ),
    );
  }
}
