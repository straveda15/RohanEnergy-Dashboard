import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/network/api_client.dart';
import '../../core/network/api_exception.dart';
import '../../core/providers.dart';
import '../../core/util/format.dart';
import '../../core/util/json.dart';
import '../../core/widgets/common.dart';
import '../orders/application/order_list_controller.dart';
import '../sap/sap_data.dart';

final peopleRepositoryProvider = Provider<PeopleRepository>((ref) => PeopleRepository(ref.watch(apiClientProvider)));

class PeopleRepository {
  PeopleRepository(this.api);
  final ApiClient api;
  Future<J> profile() async => J(await api.get('orders.php', {'action': 'profile'})).obj('profile');
  Future<J> superiors() async => J(await api.get('orders.php', {'action': 'superiors'}));
  Future<J> outletOfficers() async => J(await api.get('orders.php', {'action': 'outlet_officers'}));

  /// The signed-in user's own mobile number and e-mail (auth.php update_contact). The server checks the format.
  Future<J> updateContact({required String mobile, required String email}) async => J(await api.post('auth.php', {'action': 'update_contact', 'mobile': mobile, 'email': email}));
}

final profileProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(peopleRepositoryProvider).profile());
final superiorsProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(peopleRepositoryProvider).superiors());
final outletOfficersProvider = FutureProvider.autoDispose<J>((ref) => ref.watch(peopleRepositoryProvider).outletOfficers());

String _initials(String name) {
  final w = name.replaceAll(RegExp(r'[^A-Za-z ]'), ' ').split(RegExp(r'\s+')).where((x) => x.isNotEmpty).take(2).map((x) => x[0].toUpperCase()).join();
  return w.isEmpty ? '?' : w;
}

/// Tappable phone / e-mail (the web's tel: / mailto: links).
Widget contactLinks(String mobile, String email, {String none = 'No contact added'}) => Builder(builder: (context) {
      final c = <Widget>[
        if (mobile.isNotEmpty) InkWell(onTap: () => launchUrl(Uri(scheme: 'tel', path: mobile)), child: Text('☎ $mobile', style: TextStyle(color: Theme.of(context).colorScheme.primary))),
        if (email.isNotEmpty) InkWell(onTap: () => launchUrl(Uri(scheme: 'mailto', path: email)), child: Text('✉ $email', style: TextStyle(color: Theme.of(context).colorScheme.primary))),
      ];
      return c.isEmpty ? Text(none, style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5)) : Column(crossAxisAlignment: CrossAxisAlignment.start, children: c);
    });

Widget _kv(BuildContext context, String k, Widget v) => Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 130, child: Text(k, style: const TextStyle(color: Color(0xFF6B7280), fontSize: 13))),
        Expanded(child: DefaultTextStyle.merge(style: const TextStyle(fontSize: 14), child: v)),
      ]),
    );

/// My profile (orders.js profileHtml): everything the portal holds about the signed-in user; mobile and e-mail can be changed (not for an outlet login).
class ProfileScreen extends ConsumerStatefulWidget {
  const ProfileScreen({super.key});
  @override
  ConsumerState<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends ConsumerState<ProfileScreen> {
  bool _editing = false, _busy = false;
  String? _err;
  final _mobile = TextEditingController(), _email = TextEditingController();

  @override
  void dispose() {
    _mobile.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => (_busy = true, _err = null));
    try {
      await ref.read(peopleRepositoryProvider).updateContact(mobile: _mobile.text.trim(), email: _email.text.trim());
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Contact details saved')));
      setState(() => (_busy = false, _editing = false));
      ref.invalidate(profileProvider);
      ref.invalidate(ordersMetaProvider);
    } on ApiException catch (e) {
      setState(() => (_busy = false, _err = e.message));
    }
  }

  @override
  Widget build(BuildContext context) {
    final a = ref.watch(profileProvider);
    final p = a.value;
    return Scaffold(
      appBar: AppBar(title: const Text('My profile')),
      body: p == null
          ? (a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(profileProvider)) : const LoadingView())
          : ListView(key: const Key('profile'), padding: const EdgeInsets.fromLTRB(16, 16, 16, 32), children: _body(context, p)),
    );
  }

  List<Widget> _body(BuildContext context, J p) {
    final outlet = p.has('outlet');
    String list(List<String> a) => a.isEmpty ? '—' : a.join(', ');
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    Widget sec(String t) => Padding(padding: const EdgeInsets.only(top: 14, bottom: 8), child: Text(t, style: Theme.of(context).textTheme.titleSmall));
    Widget person(J x, String line) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text.rich(TextSpan(children: [TextSpan(text: x.s('name'), style: const TextStyle(fontWeight: FontWeight.w600)), TextSpan(text: '  $line', style: sub)])),
            contactLinks(x.s('mobile'), x.s('email'), none: ''),
          ]),
        );
    final pw = p.obj('password_changed');
    final o = p.obj('outlet');
    return [
      Row(children: [
        CircleAvatar(radius: 26, child: Text(_initials(p.s('name')))),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(p.s('name'), key: const Key('profile-name'), style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
            Text('${p.s('role_name')} · ${p.s('org_name')}', style: sub),
          ]),
        ),
      ]),
      const SizedBox(height: 14),
      _kv(context, outlet ? 'SAP number (user name)' : 'User name', Text(p.s('username'))),
      _kv(context, 'Organisation', Text(p.s('org_name'))),
      _kv(context, 'Role', Text(p.s('role_name'))),
      _kv(context, 'Mobile', p.s('mobile').isEmpty ? Text('Not added', style: sub) : contactLinks(p.s('mobile'), '')),
      _kv(context, 'E-mail', p.s('email').isEmpty ? Text(outlet ? '—' : 'Not added', style: sub) : contactLinks('', p.s('email'))),
      if (p.s('created_by').isNotEmpty) _kv(context, 'Account created by', Text(p.s('created_by'))),
      if (pw.s('at').isNotEmpty)
        _kv(context, 'Password last changed', Text('${fmtDate(pw.s('at'))}${pw.s('at').length >= 16 ? ' ${pw.s('at').substring(11, 16)}' : ''}${pw.s('by').isNotEmpty && pw.s('by') != p.s('username') ? ' by ${pw.s('by')}' : ''}')),
      if (!outlet) ...[
        if (!_editing)
          Align(
            alignment: Alignment.centerLeft,
            child: OutlinedButton.icon(
              key: const Key('profile-edit'),
              onPressed: () => setState(() {
                _editing = true;
                _mobile.text = p.s('mobile');
                _email.text = p.s('email');
              }),
              icon: const Icon(Icons.edit, size: 18),
              label: const Text('Edit mobile & e-mail'),
            ),
          )
        else ...[
          TextField(key: const Key('profile-mobile'), controller: _mobile, maxLength: 20, keyboardType: TextInputType.phone, decoration: const InputDecoration(labelText: 'Mobile', border: OutlineInputBorder(), counterText: '')),
          const SizedBox(height: 10),
          TextField(key: const Key('profile-email'), controller: _email, maxLength: 120, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'E-mail', border: OutlineInputBorder(), counterText: '')),
          FormError(_err),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(child: BusyButton(key: const Key('profile-save'), label: 'Save', busy: _busy, onPressed: _save)),
            const SizedBox(width: 10),
            TextButton(onPressed: () => setState(() => (_editing = false, _err = null)), child: const Text('Cancel')),
          ]),
        ],
      ],
      sec('Your area'),
      if (outlet) ...[
        _kv(context, 'Outlet', Text(o.s('name'))),
        _kv(context, 'Address', Text(o.s('address').isEmpty ? '—' : o.s('address'))),
        _kv(context, 'Zone', Text(o.s('zone').isEmpty ? '—' : o.s('zone'))),
        _kv(context, 'Region', Text(roName(o.s('ro')).isEmpty ? '—' : roName(o.s('ro')))),
        _kv(context, 'Sales area', Text(o.s('sales_area').isEmpty ? '—' : o.s('sales_area'))),
        _kv(context, 'Phone', Text(o.s('phone').isEmpty ? '—' : o.s('phone'))),
        _kv(context, 'GSTIN', Text(o.s('gstin').isEmpty ? '—' : o.s('gstin'))),
      ] else ...[
        if (p.strings('zones').isNotEmpty || p.s('role_name') != 'Super Admin' || p.s('org_name') == 'HPCL') _kv(context, 'Zones', Text(list(p.strings('zones')))),
        if (!(p.s('role_name') == 'Super Admin' && p.strings('regions').isEmpty))
          _kv(context, 'Regions', Text(p.strings('regions').isNotEmpty ? p.strings('regions').map(roName).join(', ') : (p.has('sales_areas') ? 'Whole zone' : '—'))),
        if (p.has('sales_areas')) _kv(context, 'Sales areas', Text(list(p.strings('sales_areas')))),
        if (p.has('states')) _kv(context, 'States whose pending orders you approve', Text(p.strings('states').isEmpty ? 'All states' : list(p.strings('states')))),
        if (p.s('scope_note').isNotEmpty && p.strings('zones').isEmpty) _kv(context, 'Covers', Text(p.s('scope_note'))),
      ],
      _kv(context, 'SAP numbers under you', Text(fmtN(p.n('sap_count')), style: const TextStyle(fontWeight: FontWeight.w700))),
      if (outlet) ...[
        sec('Officers who have access to your SAP number (${p.list('officers').length})'),
        if (p.list('officers').isEmpty) Text('None yet.', style: sub),
        for (final x in p.list('officers')) person(x, '${x.s('org_name')} · ${x.s('level_name')}'),
      ],
      if (p.has('regional_officers')) ...[
        sec('Your Regional Officers (${p.list('regional_officers').length})'),
        if (p.list('regional_officers').isEmpty) Text('No Regional Officer has been added under you yet.', style: sub),
        for (final x in p.list('regional_officers')) person(x, x.s('area')),
      ],
    ];
  }
}

/// My superiors (orders.js renderSuperiors): the hierarchy above the user, top first, down to "You".
class SuperiorsScreen extends ConsumerWidget {
  const SuperiorsScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(superiorsProvider);
    final j = a.value;
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    Widget person(J x, {bool me = false}) => Card(
          color: me ? const Color(0xFFE1EFFE) : null,
          margin: const EdgeInsets.only(bottom: 6),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              CircleAvatar(radius: 18, backgroundColor: x.s('org') == 'hpcl' ? const Color(0xFF1A56DB) : const Color(0xFF047857), child: Text(_initials(x.s('name')), style: const TextStyle(color: Colors.white, fontSize: 13))),
              const SizedBox(width: 10),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text.rich(TextSpan(children: [
                    TextSpan(text: x.s('name'), style: const TextStyle(fontWeight: FontWeight.w600)),
                    if (x.b('creator')) TextSpan(text: '  created your account', style: sub),
                  ])),
                  if (x.s('designation').isNotEmpty) Text(x.s('designation'), style: sub),
                  if (x.s('area').isNotEmpty) Text(x.s('area'), style: sub),
                  contactLinks(x.s('mobile'), x.s('email')),
                ]),
              ),
            ]),
          ),
        );
    return Scaffold(
      appBar: AppBar(title: const Text('My superiors')),
      body: j == null
          ? (a.hasError ? ErrorView(message: ErrorView.messageOf(a.error!), onRetry: () => ref.invalidate(superiorsProvider)) : const LoadingView())
          : ListView(key: const Key('superiors'), padding: const EdgeInsets.fromLTRB(16, 12, 16, 32), children: [
              Text('Who is above you, from the top of the hierarchy down to you. Tap a phone number or e-mail to call or write.', style: sub),
              const SizedBox(height: 10),
              if (j.list('chains').isEmpty)
                EmptyView(message: j.b('top') ? 'You are at the top of the hierarchy - there is nobody above you.' : 'No superior has been set up for you yet.')
              else
                for (final c in j.list('chains')) ...[
                  Padding(padding: const EdgeInsets.only(top: 6, bottom: 6), child: Chip(label: Text(c.s('org_name')))),
                  for (final t in c.list('tiers')) ...[
                    Padding(padding: const EdgeInsets.only(top: 4, bottom: 4), child: Text('${t.s('title')} (${t.list('people').length})', style: Theme.of(context).textTheme.titleSmall)),
                    for (final x in t.list('people')) person(x),
                    const Center(child: Icon(Icons.arrow_downward, size: 18, color: Color(0xFF9CA3AF))),
                  ],
                  Text('You', style: Theme.of(context).textTheme.titleSmall),
                  person(j.obj('me'), me: true),
                ],
            ]),
    );
  }
}

/// My Officers (outlet logins, orders.js renderOfficers): the outlet, and the Zone / Regional Officers who have access to its SAP number.
class OfficersPage extends ConsumerWidget {
  const OfficersPage({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final a = ref.watch(outletOfficersProvider);
    final p = ref.watch(profileProvider).value;
    final j = a.value;
    if (j == null) return a.hasError ? ErrorView(message: 'Could not load: ${ErrorView.messageOf(a.error!)}', onRetry: () => ref.invalidate(outletOfficersProvider)) : const LoadingView();
    final o = p?.obj('outlet') ?? const J({});
    final sub = TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12.5);
    final meta = [if (o.s('zone').isNotEmpty) 'Zone: ${o.s('zone')}', if (o.s('ro').isNotEmpty) 'Region: ${o.s('ro')}', if (o.s('sales_area').isNotEmpty) 'Sales area: ${o.s('sales_area')}', if (o.s('phone').isNotEmpty) 'Phone: ${o.s('phone')}', if (o.s('gstin').isNotEmpty) 'GSTIN: ${o.s('gstin')}'];
    final officers = j.list('officers');
    return RefreshIndicator(
      onRefresh: () async => ref.invalidate(outletOfficersProvider),
      child: ListView(key: const Key('officers'), padding: const EdgeInsets.fromLTRB(12, 12, 12, 32), children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('${o.s('name').isEmpty ? 'Outlet' : o.s('name')}  ${j.s('sap')}', style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(o.s('address').isEmpty ? '—' : o.s('address')),
              if (meta.isNotEmpty) Text(meta.join('  ·  '), style: sub),
            ]),
          ),
        ),
        Padding(padding: const EdgeInsets.fromLTRB(4, 12, 4, 6), child: Text('Officers who have access to this SAP number (${officers.length})', style: Theme.of(context).textTheme.titleSmall)),
        if (officers.isEmpty) const EmptyView(message: 'No Zone Officer or Regional Officer has been given access to this SAP number yet.'),
        for (final x in officers)
          Card(
            key: Key('officer-${x.s('name')}'),
            margin: const EdgeInsets.only(bottom: 6),
            child: ListTile(
              title: Text(x.s('name'), style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('${x.s('org_name')} · ${x.s('level_name')}${x.s('area').isNotEmpty ? ' · ${x.s('area')}' : ''}'),
                contactLinks(x.s('mobile'), x.s('email'), none: '—'),
              ]),
            ),
          ),
      ]),
    );
  }
}
