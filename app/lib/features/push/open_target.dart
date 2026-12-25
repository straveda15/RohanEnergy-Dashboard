import 'package:go_router/go_router.dart';

import '../auth/data/models.dart';

/// Opens what a notification is about: a tapped phone notification, or a row of the bell.
void openTarget(GoRouter router, SessionInfo session, String type, int? id) {
  if (type == 'order' && id != null && id > 0) {
    router.push('/order/$id');
    return;
  }
  final pages = {for (final p in session.pages) p.id};
  final wanted = switch (type) {
    'orders' => pages.contains('myorders') ? 'myorders' : 'allorders',
    _ => type,
  };
  router.go(pages.contains(wanted) ? '/home/$wanted' : '/home');
}
