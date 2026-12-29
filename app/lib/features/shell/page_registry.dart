import 'package:material_ui/material_ui.dart';

import '../../core/config/flavor.dart';
import '../auth/data/models.dart';

/// Every page of the web portal (the goal is all of them, decided 3 Dec 2026). The SERVER decides which pages a user has (auth.php `pages`);
/// this list says which of them the app has built and in which phase each is built (docs/phases.md). Unbuilt pages: dev builds show a
/// placeholder, staging / production hide them.
class PageDef {
  const PageDef(this.icon, this.phase, this.shortLabel, {this.built = false});
  final IconData icon;

  /// The phase of the plan that builds the page (docs/phases.md).
  final int phase;

  /// The bottom bar's label (the full name, from the server, is the page title).
  final String shortLabel;
  final bool built;
}

const pageRegistry = <String, PageDef>{
  'dashboard': PageDef(Icons.bar_chart_outlined, 10, 'Dashboard', built: true),
  'rawdata': PageDef(Icons.table_rows_outlined, 10, 'Raw Data', built: true),
  'mis': PageDef(Icons.grid_on_outlined, 10, 'MIS', built: true),
  'entry': PageDef(Icons.post_add_outlined, 11, 'Data Entry', built: true),
  'admin': PageDef(Icons.admin_panel_settings_outlined, 11, 'Admin', built: true),
  'neworder': PageDef(Icons.add_shopping_cart, 3, 'New Order', built: true),
  'myorders': PageDef(Icons.receipt_long, 4, 'My Orders', built: true),
  'approvals': PageDef(Icons.fact_check_outlined, 4, 'Approvals', built: true),
  'allorders': PageDef(Icons.list_alt, 4, 'Orders', built: true),
  'returns': PageDef(Icons.assignment_return_outlined, 5, 'Returns', built: true),
  'inventory': PageDef(Icons.inventory_2_outlined, 8, 'Inventory', built: true),
  'foc': PageDef(Icons.redeem_outlined, 8, 'FOC', built: true),
  'sap': PageDef(Icons.storefront_outlined, 7, 'SAP Nos.', built: true),
  'roreport': PageDef(Icons.analytics_outlined, 7, 'RO Report', built: true),
  'perms': PageDef(Icons.tune, 8, 'Permissions', built: true),
  'zones': PageDef(Icons.manage_accounts_outlined, 9, 'Users', built: true),
  'team': PageDef(Icons.groups_outlined, 9, 'Regional Officers', built: true),
  'outlets': PageDef(Icons.store_mall_directory_outlined, 9, 'Outlets', built: true),
  'officers': PageDef(Icons.badge_outlined, 7, 'Officers', built: true),
  // the Distributor module (UPDATE 32): Purchase Orders to Rohan Energy; 'purchase' is the Super Admin's side of them
  'dnew': PageDef(Icons.add_business_outlined, 12, 'New Purchase', built: true),
  'dpo': PageDef(Icons.request_quote_outlined, 12, 'Purchase Orders', built: true),
  'dinv': PageDef(Icons.warehouse_outlined, 12, 'My Inventory', built: true),
  'purchase': PageDef(Icons.request_quote_outlined, 12, 'Purchase', built: true),
};

/// The pages to show in the menu, in the server's order: built ones always, planned ones only in dev builds.
List<AppPage> visiblePages(List<AppPage> serverPages, {bool? includePlanned}) {
  final planned = includePlanned ?? showPlannedPages;
  return [
    for (final p in serverPages)
      if (pageRegistry[p.id] case final d? when d.built || planned) p,
  ];
}

/// The bottom bar and "More". Without a choice the bar holds the first [maxTabs] BUILT pages in the server's order. With [chosen] (the
/// user's own pages, App settings) it holds those, in that order; a chosen page the user no longer has is replaced, in its place, by the
/// first page of "More" (and comes back when the access does). "More" holds the rest of the built pages, then (dev builds) the planned ones.
({List<AppPage> tabs, List<AppPage> more}) menuOf(List<AppPage> serverPages, {int maxTabs = 4, bool? includePlanned, List<String>? chosen}) {
  final all = visiblePages(serverPages, includePlanned: includePlanned);
  final built = all.where((p) => pageRegistry[p.id]!.built).toList();
  final planned = all.where((p) => !pageRegistry[p.id]!.built).toList();
  if (chosen == null || chosen.isEmpty) return (tabs: built.take(maxTabs).toList(), more: [...built.skip(maxTabs), ...planned]);
  final byId = {for (final p in built) p.id: p};
  final ids = chosen.toSet().take(maxTabs).toList();
  final spare = built.where((p) => !ids.contains(p.id)).toList();
  final tabs = <AppPage>[
    for (final id in ids)
      if (byId[id] case final p?) p else if (spare.isNotEmpty) spare.removeAt(0),
  ];
  return (tabs: tabs, more: [...built.where((p) => !tabs.contains(p)), ...planned]);
}
