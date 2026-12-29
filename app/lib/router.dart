import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'features/account/account_screen.dart';
import 'features/admin/bulk_screen.dart';
import 'features/admin/correct_order_screen.dart';
import 'features/admin/invoice_edit_screen.dart';
import 'features/admin/prices.dart';
import 'features/auth/application/session_controller.dart';
import 'features/auth/presentation/change_password_screen.dart';
import 'features/auth/presentation/sign_in_screen.dart';
import 'features/auth/presentation/splash_screen.dart';
import 'features/auth/presentation/update_required_screen.dart';
import 'core/util/json.dart';
import 'features/changelog/change_log_screen.dart';
import 'features/distributor/dist_misc.dart';
import 'features/files/documents_section.dart';
import 'features/orders/presentation/order_detail_page.dart';
import 'features/outlets/outlet_import.dart';
import 'features/people/people_screens.dart';
import 'features/reports/ro_report_page.dart';
import 'features/sap/sap_form_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/shell/home_shell.dart';
import 'features/shell/page_registry.dart';
import 'features/users/officer_import.dart';
import 'features/users/user_forms.dart';

/// Screens follow the session: starting -> splash, too old -> update, signed out -> sign-in, else home.
/// A default password is not forced to change (as on the web); the user can change it from Account.
final routerProvider = Provider<GoRouter>((ref) {
  // Re-check the routes only when the answer can change (signed in / out, update gate), not on every
  // session refresh: a needless re-check races with the screen's own navigation (e.g. closing the password screen).
  final refresh = ValueNotifier<String>(_routingKey(ref.read(sessionProvider)));
  ref.listen(sessionProvider, (_, next) => refresh.value = _routingKey(next));

  final router = GoRouter(
    initialLocation: '/splash',
    refreshListenable: refresh,
    redirect: (context, st) {
      final s = ref.read(sessionProvider);
      final loc = st.matchedLocation;
      final v = s.value;
      if (s.isLoading && v == null || s.hasError && v == null) return loc == '/splash' ? null : '/splash';
      return switch (v) {
        AuthUpdateRequired() => loc == '/update' ? null : '/update',
        AuthSignedOut() => loc == '/sign-in' ? null : '/sign-in',
        AuthSignedIn(:final session) => _outside.contains(loc) ? _home(session.pages) : null,   // signed in: every screen of the app, but not the ones before it
        null => '/splash',
      };
    },
    routes: [
      GoRoute(path: '/splash', builder: (_, _) => const SplashScreen()),
      GoRoute(path: '/sign-in', builder: (_, _) => const SignInScreen()),
      GoRoute(path: '/update', builder: (_, _) => const UpdateRequiredScreen()),
      GoRoute(path: '/home/:page', builder: (_, st) => HomeShell(pageId: st.pathParameters['page']!)),
      GoRoute(path: '/home', redirect: (_, _) {
        final v = ref.read(sessionProvider).value;
        return v is AuthSignedIn ? _home(v.session.pages) : '/splash';
      }),
      GoRoute(path: '/order/:id', builder: (_, st) => OrderDetailPage(id: int.tryParse(st.pathParameters['id']!) ?? 0), routes: [
        GoRoute(path: 'doc/:doc', builder: (_, st) => DocumentScreen(orderId: int.tryParse(st.pathParameters['id']!) ?? 0, doc: st.pathParameters['doc'] == 'invoice' ? 'invoice' : 'so')),
        GoRoute(path: 'correct', builder: (_, st) => CorrectOrderScreen(id: int.tryParse(st.pathParameters['id']!) ?? 0)),
        GoRoute(path: 'invoice', builder: (_, st) => InvoiceEditScreen(id: int.tryParse(st.pathParameters['id']!) ?? 0)),
      ]),
      GoRoute(path: '/settings', builder: (_, _) => const SettingsScreen()),
      GoRoute(path: '/prices', builder: (_, _) => const PricesScreen()),
      GoRoute(path: '/distributors', builder: (_, _) => const DistributorsScreen()),
      GoRoute(path: '/bulk', builder: (_, _) => const BulkScreen()),
      GoRoute(path: '/sap/new', builder: (_, _) => const SapFormScreen()),
      GoRoute(path: '/sap/edit', builder: (_, st) => SapFormScreen(row: st.extra is J ? st.extra as J : null)),
      GoRoute(path: '/changelog/:area', builder: (_, st) => ChangeLogScreen(area: st.pathParameters['area']!)),
      GoRoute(path: '/roreport/officer', builder: (_, st) {
        final x = st.extra is (J, J) ? st.extra as (J, J) : (const J({}), const J({}));
        return RoOfficerScreen(g: x.$1, o: x.$2);
      }),
      GoRoute(path: '/users/zo', builder: (_, st) => ZoneOfficerForm(username: st.uri.queryParameters['u'] ?? '')),
      GoRoute(path: '/users/ro', builder: (_, st) => RegionalOfficerForm(username: st.uri.queryParameters['u'] ?? '', parent: st.uri.queryParameters['parent'] ?? '')),
      GoRoute(path: '/users/sa', builder: (_, st) => SuperAdminForm(username: st.uri.queryParameters['u'] ?? '')),
      GoRoute(path: '/users/import', builder: (_, _) => const OfficerImportScreen()),
      GoRoute(path: '/outlets/import', builder: (_, _) => const OutletImportScreen()),
      GoRoute(path: '/account', builder: (_, _) => const AccountScreen(), routes: [
        GoRoute(path: 'password', builder: (_, _) => const ChangePasswordScreen()),
        GoRoute(path: 'profile', builder: (_, _) => const ProfileScreen()),
        GoRoute(path: 'distributor', builder: (_, _) => const DistProfileScreen()),
        GoRoute(path: 'superiors', builder: (_, _) => const SuperiorsScreen()),
      ]),
    ],
  );
  ref.onDispose(() {
    router.dispose();
    refresh.dispose();
  });
  return router;
});

/// The screens of a user who is not (fully) signed in: a signed-in user is sent home from them.
const _outside = {'/', '/splash', '/sign-in', '/update'};

String _routingKey(AsyncValue<AuthState> s) {
  final v = s.value;
  if (v == null) return s.hasError ? 'error' : 'loading';
  return switch (v) {
    AuthUpdateRequired() => 'update',
    AuthSignedOut() => 'out',
    AuthSignedIn(:final session) => 'in:${session.user.username}',
  };
}

/// The first page the user has (as on the web), or "More" when the app shows none of their pages yet.
String _home(List pages) {
  final tabs = menuOf(pages.cast()).tabs;
  return tabs.isEmpty ? '/home/more' : '/home/${tabs.first.id}';
}
