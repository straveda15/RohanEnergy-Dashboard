import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/util/json.dart';
import '../push/push_service.dart';
import '../shell/live_updates.dart';

/// One row of the bell: what this account was told (the same text as the phone's notification).
class AppNotification {
  const AppNotification({required this.id, required this.title, required this.body, required this.type, required this.ref, required this.age, required this.read});
  factory AppNotification.fromJson(J j) =>
      AppNotification(id: j.i('id'), title: j.s('title'), body: j.s('body'), type: j.s('type'), ref: j.i('ref'), age: j.i('age'), read: j.b('read'));

  final int id;
  final String title, body;

  /// What it opens (see PushTap.type) and the order's / Purchase Order's id.
  final String type;
  final int ref;

  /// Seconds since it happened, by the server's clock.
  final int age;
  final bool read;

  String get ago {
    if (age < 60) return 'just now';
    if (age < 3600) return '${age ~/ 60}m ago';
    if (age < 86400) return '${age ~/ 3600}h ago';
    return '${age ~/ 86400}d ago';
  }
}

class Notices {
  const Notices(this.unread, this.items);
  final int unread;
  final List<AppNotification> items;
}

/// app.php: the history kept by the server (app-push.php), so it is the same on every phone of the account.
class NotificationsRepository {
  NotificationsRepository(this.api);
  final ApiClient api;

  Future<Notices> list() async {
    final j = J(await api.get('app.php', {'action': 'notifications'}));
    return Notices(j.i('unread'), [for (final x in j.list('items')) AppNotification.fromJson(x)]);
  }

  Future<void> markRead(List<int> ids) async => api.post('app.php', {'action': 'notifications_read', 'ids': ids});
  Future<void> markAllRead() async => api.post('app.php', {'action': 'notifications_read', 'all': true});
}

final notificationsRepositoryProvider = Provider<NotificationsRepository>((ref) => NotificationsRepository(ref.watch(apiClientProvider)));

/// Read again with the app's 10-second check, when a push arrives and when the app comes back to the front.
final notificationsProvider = FutureProvider.autoDispose<Notices>((ref) {
  ref.watch(pollTickProvider);
  return ref.watch(notificationsRepositoryProvider).list();
});

final notificationActionsProvider = Provider<NotificationActions>(NotificationActions.new);

/// Marking read, in the bell and on the phone's notification tray together.
class NotificationActions {
  NotificationActions(this._ref);
  final Ref _ref;

  Future<void> markRead(List<int> ids) async {
    if (ids.isEmpty) return;
    await _do(() async {
      await _ref.read(pushServiceProvider).clear(ids);
      await _ref.read(notificationsRepositoryProvider).markRead(ids);
    });
  }

  Future<void> markAllRead() => _do(() async {
        await _ref.read(pushServiceProvider).clearAll();
        await _ref.read(notificationsRepositoryProvider).markAllRead();
      });

  Future<void> _do(Future<void> Function() f) async {
    try {
      await f();
    } catch (e) {
      debugPrint('Could not mark as read: $e'); // offline: it stays unread
    }
    _ref.invalidate(notificationsProvider);
  }
}
