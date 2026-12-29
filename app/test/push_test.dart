import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:portal/app.dart';
import 'package:portal/core/network/api_client.dart';
import 'package:portal/core/providers.dart';
import 'package:portal/core/storage/token_store.dart';
import 'package:portal/features/push/push_service.dart';
import 'package:portal/main.dart' show noRetry;
import 'package:portal/router.dart';

import 'support/fake_portal.dart';

class FakePush implements PushService {
  @override
  Future<bool> allowed() async => true;
  FakePush({this.available = true});
  final bool available;
  int asked = 0;
  final changes = StreamController<String>.broadcast();
  final tapped = StreamController<PushTap>.broadcast();
  @override
  Future<bool> start() async => available;
  @override
  Future<void> askPermission() async => asked++;
  @override
  Future<String?> token() async => 'phone-token';
  @override
  Stream<String> get tokenChanges => changes.stream;
  @override
  Stream<PushTap> get taps => tapped.stream;

  final arrived = StreamController<void>.broadcast();
  final cleared = <int>[];
  int clearedAll = 0;
  @override
  Stream<void> get received => arrived.stream;
  @override
  Future<void> clear(List<int> nids) async => cleared.addAll(nids);
  @override
  Future<void> clearAll() async => clearedAll++;
}

void main() {
  late FakePortal portal;
  late MemoryTokenStore store;
  // the bell's history as the server would keep it
  late List<Map<String, Object?>> history;

  Map<String, Object?> note(int id, int order) =>
      {'id': id, 'title': 'Order waiting for your approval', 'body': 'RE-ORD-00000$order · Outlet $order', 'type': 'order', 'ref': order, 'age': 120, 'read': false};
  int unread() => history.where((n) => n['read'] == false).length;

  (int, Map<String, Object?>) read(FakeRequest r) {
    for (final n in history) {
      if (r.body['all'] == true || (r.body['ids'] as List? ?? const []).contains(n['id'])) n['read'] = true;
    }
    return (200, {'ok': true, 'unread': unread()});
  }

  (int, Map<String, Object?>) server(FakeRequest r) => switch (r.action) {
        'notifications' => (200, {'ok': true, 'unread': unread(), 'items': history}),
        'notifications_read' => read(r),
        'app_version' => (200, {'ok': true, 'min_app_version': '1.0.0', 'latest': '1.0.0', 'update_url': '', 'message': ''}),
        'login' => (200, {'ok': true, 'user': userRohan, 'csrf': 'c'}),
        'token_issue' => (200, tokenJson('1')),
        _ => (200, {'ok': true}),
      };

  setUp(() {
    history = [];
    store = MemoryTokenStore();
    portal = FakePortal(server)..setCookies = {'auth.php': ['PHPSESSID=abc; path=/']};
  });

  Future<void> pumpApp(WidgetTester t, PushService push) async {
    await t.pumpWidget(ProviderScope(
      retry: noRetry,
      overrides: [
        tokenStoreProvider.overrideWithValue(store),
        apiClientProvider.overrideWithValue(ApiClient(baseUrl: 'http://test/', store: store, adapter: portal)),
        currentAppVersionProvider.overrideWith((ref) async => '1.0.0'),
        pushServiceProvider.overrideWithValue(push),
      ],
      child: const PortalApp(),
    ));
    await t.pumpAndSettle();
  }

  Future<void> signIn(WidgetTester t) async {
    await t.enterText(find.byKey(const Key('login-username')), 'rohan_c1');
    await t.enterText(find.byKey(const Key('login-password')), 'Rohan#12345');
    await t.tap(find.byKey(const Key('login-submit')));
    await t.pumpAndSettle();
  }

  String top(WidgetTester t) => ProviderScope.containerOf(t.element(find.byType(PortalApp)))
      .read(routerProvider)
      .routerDelegate
      .currentConfiguration
      .last
      .matchedLocation;

  testWidgets('after sign-in the phone is registered for notifications, and again when its address changes', (t) async {
    final push = FakePush();
    await pumpApp(t, push);
    expect(portal.count('device_register'), 0); // not before sign-in
    await signIn(t);
    expect(push.asked, 1);
    final r = portal.requests.singleWhere((r) => r.action == 'device_register');
    expect(r.script, 'app.php');
    expect(r.body['fcm_token'], 'phone-token');
    expect(r.body['app_version'], '1.0.0');
    expect(r.bearer, 'access1');

    push.changes.add('new-token');
    await t.pumpAndSettle();
    expect(portal.requests.last.body['fcm_token'], 'new-token');
  });

  testWidgets('a build without Firebase registers nothing', (t) async {
    final push = FakePush(available: false);
    await pumpApp(t, push);
    await signIn(t);
    expect(push.asked, 0);
    expect(portal.count('device_register'), 0);
  });

  testWidgets('a tapped notification opens the order or the page it is about', (t) async {
    final push = FakePush();
    await pumpApp(t, push);
    await signIn(t);

    push.tapped.add(const PushTap('order', 7));
    await t.pumpAndSettle();
    expect(top(t), '/order/7');

    push.tapped.add(const PushTap('approvals'));
    await t.pumpAndSettle();
    expect(top(t), '/home/approvals');

    push.tapped.add(const PushTap('orders'));
    await t.pumpAndSettle();
    expect(top(t), '/home/myorders');
  });

  testWidgets('a tap while signed out does not open anything for whoever signs in next', (t) async {
    final push = FakePush();
    await pumpApp(t, push);
    push.tapped.add(const PushTap('order', 7));
    await t.pumpAndSettle();
    await signIn(t);
    expect(top(t), isNot('/order/7'));
  });

  testWidgets('the bell shows the history and the unread count; opening a row marks it read, in the tray too', (t) async {
    history = [note(2, 8), note(1, 7)];
    final push = FakePush();
    await pumpApp(t, push);
    await signIn(t);
    expect((t.widget(find.byKey(const Key('bell-badge'))) as Text).data, '2');

    await t.tap(find.byKey(const Key('bell')));
    await t.pumpAndSettle();
    expect(find.textContaining('Outlet 7'), findsOneWidget);
    await t.tap(find.byKey(const Key('notif-1')));
    await t.pumpAndSettle();
    expect(top(t), '/order/7');
    expect(portal.requests.singleWhere((r) => r.action == 'notifications_read').body['ids'], [1]);
    expect(push.cleared, [1]);
  });

  testWidgets('tapping the phone\'s notification marks its rows read; mark all as read clears the rest', (t) async {
    history = [note(3, 9), note(2, 8), note(1, 7)];
    final push = FakePush();
    await pumpApp(t, push);
    await signIn(t);

    push.tapped.add(const PushTap('approvals', null, [1, 2]));
    await t.pumpAndSettle();
    expect(top(t), '/home/approvals');
    expect(history.where((n) => n['read'] == true).map((n) => n['id']), [2, 1]);
    expect((t.widget(find.byKey(const Key('bell-badge'))) as Text).data, '1');

    await t.tap(find.byKey(const Key('bell')));
    await t.pumpAndSettle();
    await t.tap(find.byKey(const Key('notif-read-all')));
    await t.pumpAndSettle();
    expect(unread(), 0);
    expect(push.clearedAll, 1);
    expect(find.byKey(const Key('bell-badge')), findsNothing);
  });

  testWidgets('a notification arriving while the app is open updates the bell', (t) async {
    final push = FakePush();
    await pumpApp(t, push);
    await signIn(t);
    expect(find.byKey(const Key('bell-badge')), findsNothing);
    history = [note(1, 7)];
    push.arrived.add(null);
    await t.pumpAndSettle();
    expect((t.widget(find.byKey(const Key('bell-badge'))) as Text).data, '1');
  });

  test('the server\'s data becomes a tap', () {
    expect(PushTap.fromData({'type': 'order', 'id': '12'})?.id, 12);
    expect(PushTap.fromData({'type': 'approvals', 'id': '', 'nid': '4,5'})?.nids, [4, 5]);
    expect(PushTap.fromData({'type': 'approvals', 'id': ''})?.id, isNull);
    expect(PushTap.fromData({'other': 'x'}), isNull);
  });
}
