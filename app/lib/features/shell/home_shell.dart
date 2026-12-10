import '../admin/foc_page.dart';
import '../dash/dash_page.dart';
import '../mis/mis_page.dart';
import '../admin/inventory_page.dart';
import '../admin/perms_page.dart';
import '../admintab/admin_tab_page.dart';
import '../entry/entry_page.dart';
import '../entry/entry_watch.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/widgets/common.dart';
import '../auth/application/session_controller.dart';
import '../auth/data/models.dart';
import '../orders/application/order_list_controller.dart';
import '../outlets/outlets_page.dart';
import '../orders/presentation/new_order_page.dart';
import '../orders/presentation/order_list_page.dart';
import '../orders/presentation/returns_page.dart';
import '../people/people_screens.dart';
import '../reports/ro_report_page.dart';
import '../sap/sap_page.dart';
import '../users/users_page.dart';
import 'page_registry.dart';

/// Who the user is, as the web shows it in the top bar (display only).
String roleLabel(PortalUser u) {
  if (u.role == 'superadmin') return u.org == 'hpcl' ? 'HPCL Super Admin' : 'Super Admin';
  if (u.outlet) return 'Outlet · SAP ${u.sapCode ?? u.username}';
  if (u.role == 'zone' && (u.org == 'rohan' || u.org == 'hpcl')) {
    return '${u.org == 'hpcl' ? 'HPCL' : 'Rohan Energy'} · ${u.level == 'regional' ? 'Regional Officer' : 'Zone Officer'}';
  }
  return 'Dashboard user';
}

/// The signed-in app: a bottom bar with the first pages the server gives this user, and "More" for the rest + the account.
class HomeShell extends ConsumerWidget {
  const HomeShell({super.key, required this.pageId});

  /// The page to show (an id of auth.php `pages`), or 'more'.
  final String pageId;

  static const maxTabs = 4;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider).value;
    if (s is! AuthSignedIn) return const Scaffold(body: LoadingView());
    final pages = visiblePages(s.session.pages);
    final menu = menuOf(s.session.pages, maxTabs: maxTabs);
    final tabs = menu.tabs;
    final current = pages.where((p) => p.id == pageId).firstOrNull;
    final tabIndex = current == null ? tabs.length : tabs.indexWhere((p) => p.id == current.id);
    final selected = tabIndex < 0 ? tabs.length : tabIndex;   // a page from "More" keeps "More" highlighted
    // the web's badges (orders.js refreshMeta): My Orders = pending orders, Approvals = waiting for this user's decision, Returns = return requests
    // waiting for this user's decision. LiveUpdates reads them again every 10 s, like the web.
    final meta = pages.any((p) => const {'myorders', 'approvals', 'returns'}.contains(p.id)) ? ref.watch(ordersMetaProvider).value : null;
    // Admin = entries of Data Entry operators waiting for approval (index.html pending-badge; EntryWatch reads it every 60 s)
    final badge = {'myorders': meta?.counts.pending.count ?? 0, 'approvals': meta?.awaiting.count ?? 0, 'returns': meta?.ret.awaiting ?? 0,
      'admin': pages.any((p) => p.id == 'admin') ? ref.watch(entryPendingProvider) : 0};
    final moreCount = menu.more.fold<int>(0, (t, p) => t + (badge[p.id] ?? 0));

    return Scaffold(
      appBar: AppBar(
        title: Text(current?.label ?? 'More'),
        actions: [
          if (current != null && const {'dashboard', 'rawdata'}.contains(current.id)) ...[const DashActivityButton(), const DashExportButton()],
          IconButton(key: const Key('open-account'), tooltip: 'Account', icon: const Icon(Icons.account_circle_outlined), onPressed: () => context.push('/account')),
        ],
      ),
      body: EntryWatch(child: current != null ? pageBody(current) : MorePage(pages: menu.more, user: s.session.user, badges: badge)),
      bottomNavigationBar: NavigationBar(
        selectedIndex: selected,
        onDestinationSelected: (i) => context.go(i < tabs.length ? '/home/${tabs[i].id}' : '/home/more'),
        destinations: [
          for (final p in tabs)
            NavigationDestination(
              key: Key('tab-${p.id}'),
              icon: Badge(
                isLabelVisible: (badge[p.id] ?? 0) > 0,
                label: Text('${badge[p.id] ?? 0}', key: Key('${p.id}-badge')),
                child: Icon(pageRegistry[p.id]!.icon),
              ),
              label: pageRegistry[p.id]!.shortLabel,
              tooltip: p.label,
            ),
          // a page in "More" with a badge (Approvals behind Dashboard / Raw Data...): its count shows on "More"
          NavigationDestination(
            key: const Key('tab-more'),
            icon: Badge(isLabelVisible: moreCount > 0, label: Text('$moreCount', key: const Key('more-badge')), child: const Icon(Icons.menu)),
            label: 'More',
          ),
        ],
      ),
    );
  }
}

/// The pages that do not fit in the bottom bar, then the account.
class MorePage extends ConsumerWidget {
  const MorePage({super.key, required this.pages, required this.user, this.badges = const {}});
  final List<AppPage> pages;
  final PortalUser user;

  /// the bottom bar's badges (My Orders, Approvals, Returns), shown here for the pages in "More"
  final Map<String, int> badges;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ListView(children: [
        ListTile(
          leading: const CircleAvatar(child: Icon(Icons.person)),
          title: Text(user.label),
          subtitle: Text(roleLabel(user)),
          onTap: () => context.push('/account'),
        ),
        const Divider(),
        for (final p in pages)
          ListTile(
            key: Key('more-${p.id}'),
            leading: Icon(pageRegistry[p.id]!.icon),
            title: Text(p.label),
            subtitle: pageRegistry[p.id]!.built ? null : Text('Coming in Phase ${pageRegistry[p.id]!.phase}'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              if ((badges[p.id] ?? 0) > 0) Badge(label: Text('${badges[p.id]}', key: Key('${p.id}-badge'))),
              const Icon(Icons.chevron_right),
            ]),
            onTap: () => context.go('/home/${p.id}'),
          ),
        if (pages.isNotEmpty) const Divider(),
        ListTile(leading: const Icon(Icons.lock_outline), title: const Text('Change password'), onTap: () => context.push('/account/password')),
        ListTile(
          key: const Key('more-sign-out'),
          leading: const Icon(Icons.logout),
          title: const Text('Sign out'),
          onTap: () => ref.read(sessionProvider.notifier).signOut(),
        ),
      ]);
}

/// The screen of a page: the built ones, or a placeholder (dev builds only list unbuilt pages).
Widget pageBody(AppPage p) => switch (p.id) {
      'dashboard' => const DashboardPage(),
      'rawdata' => const RawDataPage(),
      'mis' => const MisPage(),
      'entry' => const DataEntryPage(),
      'admin' => const AdminTabPage(),
      'neworder' => const NewOrderPage(),
      'myorders' || 'approvals' || 'allorders' => OrderListPage(key: ValueKey(p.id), page: p.id),
      'returns' => const ReturnsPage(),
      'sap' => const SapPage(),
      'roreport' => const RoReportPage(),
      'officers' => const OfficersPage(),
      'inventory' => const InventoryPage(),
      'foc' => const FocPage(),
      'perms' => const PermsPage(),
      'zones' => const UsersZonesPage(),
      'team' => const TeamPage(),
      'outlets' => const OutletsPage(),
      _ => PlaceholderPage(page: p),
    };

/// Until a page is built (dev builds only list it).
class PlaceholderPage extends StatelessWidget {
  const PlaceholderPage({super.key, required this.page});
  final AppPage page;

  @override
  Widget build(BuildContext context) {
    final d = pageRegistry[page.id]!;
    return EmptyView(icon: d.icon, message: '${page.label}\n\nComing in Phase ${d.phase}.');
  }
}
