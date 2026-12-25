import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/config/flavor.dart';
import '../../core/providers.dart';
import '../auth/application/session_controller.dart';
import '../shell/home_shell.dart';

/// The signed-in user, change password, sign out, app version.
class AccountScreen extends ConsumerWidget {
  const AccountScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider).value;
    final version = ref.watch(currentAppVersionProvider).value ?? '';
    final u = s is AuthSignedIn ? s.session.user : null;
    return Scaffold(
      appBar: AppBar(title: const Text('Account')),
      body: ListView(children: [
        if (u != null)
          ListTile(
            leading: const CircleAvatar(radius: 24, child: Icon(Icons.person)),
            title: Text(u.label, key: const Key('account-name')),
            subtitle: Text('${u.username}\n${roleLabel(u)}'),
            isThreeLine: true,
          ),
        const Divider(),
        ListTile(key: const Key('account-profile'), leading: const Icon(Icons.badge_outlined), title: const Text('My profile'), onTap: () => context.push(u != null && u.distributor ? '/account/distributor' : '/account/profile')),
        if (u != null && u.role != 'superadmin' && !u.distributor)   // nobody is above a Super Admin (the web shows the button to everybody else)
          ListTile(key: const Key('account-superiors'), leading: const Icon(Icons.account_tree_outlined), title: const Text('My superiors'), onTap: () => context.push('/account/superiors')),
        ListTile(leading: const Icon(Icons.lock_outline), title: const Text('Change password'), onTap: () => context.push('/account/password')),
        ListTile(
          key: const Key('account-sign-out'),
          leading: const Icon(Icons.logout),
          title: const Text('Sign out'),
          onTap: () async {
            await ref.read(sessionProvider.notifier).signOut();
          },
        ),
        const Divider(),
        ListTile(
          leading: const Icon(Icons.info_outline),
          title: const Text('App version'),
          subtitle: Text('$version${flavor == Flavor.prod ? '' : ' (${flavor.name}) · $apiBase'}'),
        ),
      ]),
    );
  }
}
