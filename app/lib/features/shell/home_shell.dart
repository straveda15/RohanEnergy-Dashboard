import '../admin/foc_page.dart';
import '../dash/dash_page.dart';
import '../distributor/dist_misc.dart';
import '../distributor/distributor_data.dart';
import '../distributor/po_pages.dart';
import '../mis/mis_page.dart';
import '../admin/inventory_page.dart';
import '../admin/perms_page.dart';
import '../admintab/admin_tab_page.dart';
import '../entry/entry_page.dart';
import '../entry/entry_watch.dart';
import '../notifications/notification_bell.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/theme/app_theme.dart';
import '../../core/util/format.dart';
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
  if (u.distributor) return 'Distributor';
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
    final meta = pages.any((p) => const {'myorders', 'approvals', 'returns', 'foc'}.contains(p.id)) ? ref.watch(ordersMetaProvider).value : null;
    // "The FOC scheme has changed": a banner under the top bar for everybody who has the FOC page (orders.js focAnnounce); tapping it opens the FOC page
    final focAnn = pages.any((p) => p.id == 'foc') ? meta?.focAnn : null;
    // Admin = entries of Data Entry operators waiting for approval (index.html pending-badge; EntryWatch reads it every 60 s)
    // Purchase Orders waiting for the Rohan Energy Super Admin (distributor.js setBadge('purchase'))
    final poPending = pages.any((p) => p.id == 'purchase') ? ref.watch(poListProvider).value?.i('pending') ?? 0 : 0;
    final badge = {'purchase': poPending, 'myorders': meta?.counts.pending.count ?? 0, 'approvals': meta?.awaiting.count ?? 0, 'returns': meta?.ret.awaiting ?? 0,
      'admin': pages.any((p) => p.id == 'admin') ? ref.watch(entryPendingProvider) : 0};
    final moreCount = menu.more.fold<int>(0, (t, p) => t + (badge[p.id] ?? 0));

    return Scaffold(
      appBar: AppBar(
        // the web's top bar: the logo, the page, who is signed in
        title: Row(children: [
          Container(
            width: 34,
            height: 34,
            padding: const EdgeInsets.all(3),
            decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(8)),
            child: Image.asset('assets/images/logo-rohan.png', excludeFromSemantics: true),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text(current?.label ?? 'More', maxLines: 1, overflow: TextOverflow.ellipsis),
              Text(s.session.user.label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w400, color: AppColors.navySub)),
            ]),
          ),
        ]),
        actions: [
          const NotificationBell(),
          if (current != null && const {'dashboard', 'rawdata'}.contains(current.id)) const DashExportButton(),
          IconButton(key: const Key('open-account'), tooltip: 'Account', icon: const Icon(Icons.account_circle_outlined), onPressed: () => context.push('/account')),
        ],
      ),
      body: EntryWatch(
        child: Column(children: [
          if (focAnn != null && focAnn.v > 0 && current?.id != 'foc')
            Material(
              color: const Color(0xFFFEF3C7),
              child: InkWell(
                key: const Key('foc-banner'),
                onTap: () => context.go('/home/foc'),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  child: Row(children: [
                    const Icon(Icons.redeem, size: 16, color: Color(0xFFB45309)),
                    const SizedBox(width: 8),
                    Expanded(child: Text('New FOC scheme · ${fmtDateTime(focAnn.at)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E)))),
                    const Text('View', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.primary)),
                    const Icon(Icons.chevron_right, size: 16, color: AppColors.primary),
                  ]),
                ),
              ),
            ),
          Expanded(child: current != null ? pageBody(current) : MorePage(pages: menu.more, user: s.session.user, badges: badge)),
        ]),
      ),
      bottomNavigationBar: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
        child: NavigationBar(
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
  Widget build(BuildContext context, WidgetRef ref) {
    Widget group(List<Widget> tiles) => Card(
          child: Column(children: [
            for (final (i, t) in tiles.indexed) ...[if (i > 0) const Divider(indent: 60), t],
          ]),
        );
    Widget icon(IconData d, {Color color = AppColors.primary, Color back = AppColors.primarySoft}) =>
        Container(width: 34, height: 34, decoration: BoxDecoration(color: back, borderRadius: BorderRadius.circular(8)), child: Icon(d, size: 19, color: color));
    return ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
      Card(
        color: AppColors.navy,
        child: ListTile(
          leading: const CircleAvatar(backgroundColor: Color(0x33FFFFFF), child: Icon(Icons.person, color: Colors.white)),
          title: Text(user.label, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 15)),
          subtitle: Text(roleLabel(user), style: const TextStyle(color: AppColors.navySub, fontSize: 12)),
          trailing: const Icon(Icons.chevron_right, color: Colors.white70),
          onTap: () => context.push('/account'),
        ),
      ),
      if (pages.isNotEmpty)
        group([
          for (final p in pages)
            ListTile(
              key: Key('more-${p.id}'),
              leading: icon(pageRegistry[p.id]!.icon),
              title: Text(p.label),
              subtitle: pageRegistry[p.id]!.built ? null : Text('Coming in Phase ${pageRegistry[p.id]!.phase}'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                if ((badges[p.id] ?? 0) > 0) Badge(label: Text('${badges[p.id]}', key: Key('${p.id}-badge'))),
                const Icon(Icons.chevron_right, color: AppColors.faint),
              ]),
              onTap: () => context.go('/home/${p.id}'),
            ),
        ]),
      group([
        ListTile(leading: icon(Icons.lock_outline), title: const Text('Change password'), trailing: const Icon(Icons.chevron_right, color: AppColors.faint), onTap: () => context.push('/account/password')),
        ListTile(
          key: const Key('more-sign-out'),
          leading: icon(Icons.logout, color: AppColors.red, back: const Color(0xFFFDE8E8)),
          title: const Text('Sign out'),
          onTap: () => ref.read(sessionProvider.notifier).signOut(),
        ),
      ]),
    ]);
  }
}

/// The screen of a page: the built ones, or a placeholder (dev builds only list unbuilt pages).
Widget pageBody(AppPage p) => switch (p.id) {
      'dashboard' => const DashboardPage(),
      'rawdata' => const RawDataPage(),
      'mis' => const MisPage(),
      'entry' => const DataEntryPage(),
      'admin' => const AdminTabPage(),
      'neworder' => const NewOrderPage(),
      'dnew' => const NewPurchasePage(),
      'dpo' => const PoListPage(admin: false),
      'dinv' => const DistInventoryPage(),
      'purchase' => const PoListPage(admin: true),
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
