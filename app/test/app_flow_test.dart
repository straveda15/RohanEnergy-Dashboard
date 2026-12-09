import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/main.dart' show noRetry;

import 'support/fake_portal.dart';

void main() {
  late FakePortal portal;
  late MemoryTokenStore store;
  String minVersion = '1.0.0';

  (int, Map<String, Object?>) server(FakeRequest r) {
    switch (r.action) {
      case 'app_version':
        return (200, {'ok': true, 'min_app_version': minVersion, 'latest': minVersion, 'update_url': '', 'message': ''});
      case 'login':
        if (r.body['password'] != 'Rohan#12345') return (401, {'ok': false, 'error': 'Invalid username or password. Please try again.'});
        return (200, {'ok': true, 'user': userRohan, 'csrf': 'c'});
      case 'token_issue':
        return (200, tokenJson('1', mustChange: r.headers['Cookie'] == 'PHPSESSID=must'));
      case 'check':
        return r.bearer == null ? (401, {'ok': false, 'error': 'x', 'code': 'token_missing'}) : (200, {'ok': true, ...tokenJson('1')});
      default:
        return (200, {'ok': true});
    }
  }

  setUp(() {
    minVersion = '1.0.0';
    store = MemoryTokenStore();
    portal = FakePortal(server)..setCookies = {'auth.php': ['PHPSESSID=abc; path=/']};
  });

  Future<void> pumpApp(WidgetTester t) async {
    await t.pumpWidget(ProviderScope(
      retry: noRetry,
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: portal)),
        currentAppVersionProvider.overrideWith((ref) async => '1.0.0'),
      ],
      child: const PortalApp(),
    ));
    await t.pumpAndSettle();
  }

  Future<void> signIn(WidgetTester t, String password) async {
    await t.enterText(find.byKey(const Key('login-username')), 'rohan_c1');
    await t.enterText(find.byKey(const Key('login-password')), password);
    await t.tap(find.byKey(const Key('login-submit')));
    await t.pumpAndSettle();
  }

  testWidgets('signed out -> sign-in screen with the three tabs', (t) async {
    await pumpApp(t);
    expect(find.text('Sign in'), findsOneWidget);
    for (final tab in ['Rohan Energy', 'HPCL', 'SAP No.']) {
      expect(find.text(tab), findsOneWidget);
    }
  });

  testWidgets('empty fields: the web\'s message, nothing sent', (t) async {
    await pumpApp(t);
    await t.tap(find.byKey(const Key('login-submit')));
    await t.pumpAndSettle();
    expect(find.text('Please enter your username and password.'), findsOneWidget);
    expect(portal.count('login'), 0);
  });

  testWidgets('wrong password: the server\'s message', (t) async {
    await pumpApp(t);
    await signIn(t, 'nope');
    expect(find.text('Invalid username or password. Please try again.'), findsOneWidget);
    expect(store.tokens, isNull);
  });

  testWidgets('sign in -> tokens stored -> menu from the server pages (dev shows planned pages)', (t) async {
    await pumpApp(t);
    await signIn(t, 'Rohan#12345');
    expect(store.tokens?.access, 'access1');
    expect(portal.requests.firstWhere((r) => r.action == 'token_issue').headers['Cookie'], 'PHPSESSID=abc');
    // the server's order: Dashboard and Raw Data (Phase 10) come first; Approvals and the rest are in "More"
    for (final label in ['Dashboard', 'Raw Data', 'New Order', 'My Orders', 'More']) {
      expect(find.text(label), findsWidgets);
    }
    expect(find.byKey(const Key('tab-approvals')), findsNothing);
    expect(find.text('MIS'), findsNothing);
  });

  testWidgets('default password -> forced change screen, no way past it', (t) async {
    portal.setCookies = {'auth.php': ['PHPSESSID=must; path=/']};
    await pumpApp(t);
    await signIn(t, 'Rohan#12345');
    expect(find.byKey(const Key('forced-change-notice')), findsOneWidget);
    await t.enterText(find.byKey(const Key('pw-current')), 'Rohan#12345');
    await t.enterText(find.byKey(const Key('pw-new')), 'short');
    await t.enterText(find.byKey(const Key('pw-repeat')), 'short');
    await t.tap(find.byKey(const Key('pw-submit')));
    await t.pumpAndSettle();
    expect(find.text('The new password must be at least 8 characters.'), findsOneWidget);
    expect(portal.count('change_password'), 0);
  });

  testWidgets('reopen with stored tokens -> straight to the menu', (t) async {
    store.tokens = const Tokens(access: 'access1', refresh: 'refresh1', csrf: 'csrf1');
    await pumpApp(t);
    expect(find.text('Sign in'), findsNothing);
    expect(find.text('New Order'), findsWidgets);
  });

  testWidgets('app older than min_app_version -> update screen', (t) async {
    minVersion = '2.0.0';
    await pumpApp(t);
    expect(find.byKey(const Key('update-required')), findsOneWidget);
  });

  testWidgets('server unreachable at start (signed in) -> error with Try again', (t) async {
    store.tokens = const Tokens(access: 'access1', refresh: 'refresh1', csrf: 'csrf1');
    portal.offline = true;
    await pumpApp(t);
    expect(find.byKey(const Key('error-retry')), findsOneWidget);
    expect(store.tokens, isNotNull);
    portal.offline = false;
    await t.tap(find.byKey(const Key('error-retry')));
    await t.pumpAndSettle();
    expect(find.text('New Order'), findsWidgets);
  });

  testWidgets('sign out from More', (t) async {
    store.tokens = const Tokens(access: 'access1', refresh: 'refresh1', csrf: 'csrf1');
    await pumpApp(t);
    await t.tap(find.byKey(const Key('tab-more')));
    await t.pumpAndSettle();
    await t.scrollUntilVisible(find.byKey(const Key('more-sign-out')), 200, scrollable: find.byType(Scrollable).last);
    await t.tap(find.byKey(const Key('more-sign-out')));
    await t.pumpAndSettle();
    expect(find.text('Sign in'), findsOneWidget);
    expect(store.tokens, isNull);
    expect(portal.count('token_revoke'), 1);
  });
}
