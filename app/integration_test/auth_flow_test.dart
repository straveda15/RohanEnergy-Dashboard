// Phase 2 exit test: the real app against the local dev portal (main/dev/mac/start.sh), on a simulator / emulator.
//   flutter test integration_test/auth_flow_test.dart --flavor dev -d <device>
// Needs the dev fixtures: cd ../main && dart run tools/contract_check/bin/contract_check.dart --fixtures
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/auth/application/session_controller.dart';
import 'package:portal/features/shell/page_registry.dart';
import 'package:portal/features/shell/home_shell.dart';
import 'package:portal/main.dart' show noRetry;

/// superadmin's dev password: the kit's, unless --dart-define=SA_PASS=… says otherwise (docs/TEST-ACCOUNTS.md).
const saPass = String.fromEnvironment('SA_PASS', defaultValue: 'Admin#12345');
const kitPasswords = {'Admin#12345', 'Rohan#12345', 'Hpcl#12345', 'Legacy#12345'};   // the kit's published passwords: the app asks for a new one

/// [username, password, tab, role] as in main/tools/contract_check.
const accounts = <List<String>>[
  ['superadmin', saPass, 'rohan', 'admin'],
  ['cz_manager', 'Legacy#12345', 'rohan', 'legacy'],
  ['rohan_c1', 'Rohan#12345', 'rohan', 'rohan_zone'],
  ['rohan_c2', 'Rohan#12345', 'rohan', 'rohan_zone'],
  ['rohan_e1', 'Rohan#12345', 'rohan', 'rohan_zone'],
  ['rohan_n1', 'Rohan#12345', 'rohan', 'rohan_zone'],
  ['hpcl_c1', 'Hpcl#12345', 'hpcl', 'hpcl_zone'],
  ['hpcl_c2', 'Hpcl#12345', 'hpcl', 'hpcl_zone'],
  ['hpcl_e1', 'Hpcl#12345', 'hpcl', 'hpcl_zone'],
  ['fx_hsuper', 'Fixture#2026', 'hpcl', 'hpcl_super'],
  ['fx_rohan_ro', 'Fixture#2026', 'rohan', 'rohan_regional'],
  ['41000048', 'Fixture#2026', 'sap', 'outlet'],
  ['41000049', 'fxruleoutlet_123', 'sap', 'outlet_rule'],
];

/// The web's pages per role (index.html + orders.js); the server's `pages` must equal these.
const expectedPages = <String, List<String>>{
  'admin': ['dashboard', 'rawdata', 'mis', 'admin', 'approvals', 'allorders', 'returns', 'neworder', 'inventory', 'foc', 'sap', 'roreport', 'perms', 'zones', 'outlets'],
  'legacy': ['dashboard', 'rawdata', 'mis'],
  'rohan_zone': ['dashboard', 'rawdata', 'neworder', 'myorders', 'approvals', 'returns', 'sap', 'team', 'roreport', 'mis'],
  'hpcl_zone': ['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'team', 'roreport', 'outlets', 'mis'],
  'hpcl_super': ['dashboard', 'rawdata', 'mis', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'roreport', 'zones', 'outlets'],
  'rohan_regional': ['dashboard', 'rawdata', 'neworder', 'myorders', 'approvals', 'returns', 'sap', 'mis'],
  'outlet': ['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'officers', 'mis'],
  'outlet_rule': ['dashboard', 'rawdata', 'approvals', 'allorders', 'returns', 'neworder', 'sap', 'officers', 'mis'],
};

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  late ProviderContainer container;

  /// Waits for [f] to be on screen and (during a page transition both screens are on screen) for [gone] to have left.
  Future<void> pumpUntil(WidgetTester t, Finder f, {Finder? gone, Duration timeout = const Duration(seconds: 20)}) async {
    final end = DateTime.now().add(timeout);
    while (DateTime.now().isBefore(end)) {
      await t.pump(const Duration(milliseconds: 100));
      if (f.evaluate().isNotEmpty && (gone == null || gone.evaluate().isEmpty)) {
        // let the page transition finish: taps are ignored while a route animates in
        for (var i = 0; i < 6; i++) {
          await t.pump(const Duration(milliseconds: 100));
        }
        return;
      }
    }
    final shown = [for (final e in find.byType(Text).evaluate()) (e.widget as Text).data].whereType<String>().take(25).toList();
    fail('Timed out waiting for ${f.describeMatch(Plurality.one)}. On screen: $shown, state: ${container.read(sessionProvider).value}');
  }

  final loginButton = find.byKey(const Key('login-submit'));

  /// A fresh start of the app (new providers, tokens read from the Keychain / Keystore): the same as killing and reopening it.
  Future<void> launch(WidgetTester t) async {
    container = ProviderContainer(retry: noRetry);
    await t.pumpWidget(UncontrolledProviderScope(container: container, child: const PortalApp()));
  }

  Future<void> close(WidgetTester t) async {
    await t.pumpWidget(const SizedBox());
    container.dispose();
  }

  Future<void> signIn(WidgetTester t, List<String> a) async {
    await pumpUntil(t, find.byKey(const Key('login-submit')));
    await t.tap(find.byKey(Key('login-tab-${a[2]}')));
    await t.pump();
    await t.enterText(find.byKey(const Key('login-username')), a[0]);
    await t.enterText(find.byKey(const Key('login-password')), a[1]);
    await t.tap(find.byKey(const Key('login-submit')));
  }

  Finder signedIn() => find.byWidgetPredicate((w) => w.key == const Key('tab-more') || w.key == const Key('forced-change-notice'));

  // every test starts signed out (a failed test must not leave a sign-in behind for the next one)
  setUp(() async => SecureTokenStore().clear());

  for (final a in accounts) {
    testWidgets('${a[0]} (${a[3]}) signs in and gets exactly its pages', (t) async {
      await launch(t);
      await signIn(t, a);
      await pumpUntil(t, signedIn(), gone: loginButton);
      final s = container.read(sessionProvider).value as AuthSignedIn;
      expect(s.session.pages.map((p) => p.id).toList(), expectedPages[a[3]], reason: 'server pages = web tabs');
      final mustChange = a[1] != 'Fixture#2026' && (a[0] != 'superadmin' || kitPasswords.contains(a[1]));
      expect(s.session.mustChangePassword, mustChange);

      if (mustChange) {
        expect(find.byKey(const Key('forced-change-notice')), findsOneWidget);
        await t.tap(find.byKey(const Key('forced-sign-out')));
        await pumpUntil(t, loginButton, gone: find.byKey(const Key('forced-change-notice')));
      } else {
        // the bottom bar shows the app's built pages in the server's order (first 4), then More
        for (final p in menuOf(s.session.pages).tabs) {
          expect(find.byKey(Key('tab-${p.id}')), findsOneWidget);
        }
        expect(find.byKey(const Key('tab-dashboard')), findsOneWidget);   // Phase 10: every account has the Dashboard first, as on the web
        // kill and reopen: straight back in, no sign-in
        await close(t);
        await launch(t);
        await pumpUntil(t, find.byKey(const Key('tab-more')), gone: find.byKey(const Key('error-retry')));
        expect(loginButton, findsNothing);
        await t.tap(find.byKey(const Key('tab-more')));
        await pumpUntil(t, find.byType(MorePage));   // the More page itself (longer since Phase 7), not the page behind it
        await t.scrollUntilVisible(find.byKey(const Key('more-sign-out')), 200, scrollable: find.descendant(of: find.byType(MorePage), matching: find.byType(Scrollable)).first);
        await t.ensureVisible(find.byKey(const Key('more-sign-out')));
        await t.pump(const Duration(milliseconds: 500));
        await t.tap(find.byKey(const Key('more-sign-out')));
        await pumpUntil(t, loginButton, gone: find.byKey(const Key('tab-more')));
      }
      expect(await SecureTokenStore().read(), isNull, reason: 'signing out forgets the tokens');
      await close(t);
    });
  }

  testWidgets('sign-in errors show the server\'s messages', (t) async {
    await launch(t);
    await signIn(t, ['rohan_c1', 'wrong-password', 'rohan', '']);
    await pumpUntil(t, find.byKey(const Key('form-error')));
    expect(find.text('Invalid username or password. Please try again.'), findsOneWidget);

    await signIn(t, ['rohan_c1', 'Rohan#12345', 'hpcl', '']);
    await pumpUntil(t, find.textContaining('Choose the "Rohan Energy" tab'));

    await signIn(t, ['99999999', 'whatever1', 'sap', '']);
    await pumpUntil(t, find.text('Invalid SAP number or password. Please try again.'));

    await t.tap(find.byKey(const Key('login-tab-sap')));
    await t.enterText(find.byKey(const Key('login-username')), '');
    await t.tap(find.byKey(const Key('login-submit')));
    await t.pump();
    expect(find.text('Please enter your SAP number and password.'), findsOneWidget);
    await close(t);
  });

  testWidgets('forced password change, then the menu; then the password is put back from Account', (t) async {
    const rule = 'fxruleoutlet_123', temp = 'Changed#2026';
    await launch(t);
    await signIn(t, ['41000049', rule, 'sap', 'outlet_rule']);
    await pumpUntil(t, find.byKey(const Key('forced-change-notice')));
    await t.enterText(find.byKey(const Key('pw-current')), rule);
    await t.enterText(find.byKey(const Key('pw-new')), temp);
    await t.enterText(find.byKey(const Key('pw-repeat')), temp);
    await t.tap(find.byKey(const Key('pw-submit')));
    await pumpUntil(t, find.byKey(const Key('tab-more')), gone: find.byKey(const Key('forced-change-notice')));
    expect((container.read(sessionProvider).value as AuthSignedIn).session.mustChangePassword, isFalse);

    // the voluntary change from the Account screen (restores the fixture's rule password)
    await t.tap(find.byKey(const Key('open-account')));
    await pumpUntil(t, find.text('Change password'));
    await t.tap(find.text('Change password'));
    await pumpUntil(t, find.byKey(const Key('pw-submit')));
    await t.enterText(find.byKey(const Key('pw-current')), temp);
    await t.enterText(find.byKey(const Key('pw-new')), rule);
    await t.enterText(find.byKey(const Key('pw-repeat')), rule);
    await t.tap(find.byKey(const Key('pw-submit')));
    await pumpUntil(t, find.byKey(const Key('account-sign-out')), gone: find.byKey(const Key('pw-submit')));
    expect(container.read(sessionProvider).value, isA<AuthSignedIn>(), reason: 'this device stays signed in after its own password change');
    await t.tap(find.byKey(const Key('account-sign-out')));
    await pumpUntil(t, loginButton, gone: find.byKey(const Key('account-sign-out')));
    await close(t);
  });
}
