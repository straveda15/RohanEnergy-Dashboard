import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/application/session_controller.dart';
import '../push/open_target.dart';
import 'notifications_data.dart';

/// The bell in the top bar: the unread count, and on tap the notification history.
class NotificationBell extends ConsumerWidget {
  const NotificationBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final unread = ref.watch(notificationsProvider).value?.unread ?? 0;
    return IconButton(
      key: const Key('bell'),
      tooltip: 'Notifications',
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 99 ? '99+' : '$unread', key: const Key('bell-badge')),
        child: const Icon(Icons.notifications_none),
      ),
      onPressed: () => _open(context, ref),
    );
  }

  Future<void> _open(BuildContext context, WidgetRef ref) async {
    // taken now: the bell is gone once another page is opened
    final router = GoRouter.of(context);
    final actions = ref.read(notificationActionsProvider);
    final s = ref.read(sessionProvider).value;
    ref.invalidate(notificationsProvider);
    final picked = await showModalBottomSheet<AppNotification>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      builder: (_) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: .7,
        maxChildSize: .95,
        builder: (_, scroll) => _NotificationList(scroll),
      ),
    );
    if (picked == null || s is! AuthSignedIn) return;
    if (!picked.read) actions.markRead([picked.id]);
    openTarget(router, s.session, picked.type, picked.ref);
  }
}

class _NotificationList extends ConsumerWidget {
  const _NotificationList(this.scroll);
  final ScrollController scroll;

  static const _muted = Color(0xFF6B7280);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final v = ref.watch(notificationsProvider);
    final data = v.value;
    Widget message(String text) => Padding(padding: const EdgeInsets.all(24), child: Center(child: Text(text, style: const TextStyle(color: _muted))));
    return ListView(controller: scroll, key: const Key('notification-list'), children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 8, 4),
        child: Row(children: [
          const Expanded(child: Text('Notifications', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600))),
          if ((data?.unread ?? 0) > 0)
            TextButton(key: const Key('notif-read-all'), onPressed: () => ref.read(notificationActionsProvider).markAllRead(), child: const Text('Mark all as read'))
          else
            const SizedBox(height: 40),
        ]),
      ),
      if (data == null && v.hasError) ...[
        message('Could not load the notifications.'),
        Center(child: OutlinedButton(onPressed: () => ref.invalidate(notificationsProvider), child: const Text('Try again'))),
      ] else if (data == null)
        message('Loading...')
      else if (data.items.isEmpty)
        message('No notifications yet')
      else
        for (final n in data.items)
          ListTile(
            key: Key('notif-${n.id}'),
            tileColor: n.read ? null : const Color(0x141A56DB),
            leading: Badge(
              isLabelVisible: !n.read,
              smallSize: 9,
              child: Icon(switch (n.type) {
                'purchase' || 'dpo' => Icons.shopping_bag_outlined,
                'returns' => Icons.assignment_return_outlined,
                _ => Icons.receipt_long_outlined,
              }),
            ),
            title: Text(n.title, style: TextStyle(fontSize: 14, fontWeight: n.read ? FontWeight.w400 : FontWeight.w700)),
            subtitle: Text('${n.body}\n${n.ago}', style: const TextStyle(fontSize: 12.5)),
            onTap: () => Navigator.of(context).pop(n),
          ),
    ]);
  }
}
