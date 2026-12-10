import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/application/session_controller.dart';
import '../shell/live_updates.dart' show pollIntervalProvider;
import 'entry_data.dart';
import 'entry_notice.dart';
import 'entry_page.dart' show MyPendingWatch;

/// The Admin tab's badge: entries of Data Entry operators waiting for approval (pending_count), Rohan Energy Super Admin only.
final entryPendingProvider = NotifierProvider<EntryPending, int>(EntryPending.new);

class EntryPending extends Notifier<int> {
  @override
  int build() {
    ref.watch(sessionProvider.select((s) => s.value is AuthSignedIn ? (s.value as AuthSignedIn).session.user.username : ''));
    return 0;
  }

  void set(int n) => state = n;
}

/// The web's startPendingPoll, while the app is open: every 60 s the Rohan Energy Super Admin's count of pending entries (a message when it grew:
/// "New pending entry"), and a Data Entry operator's submissions (a message when one was rejected or approved since the last check).
class EntryWatch extends ConsumerStatefulWidget {
  const EntryWatch({super.key, required this.child});
  final Widget child;
  @override
  ConsumerState<EntryWatch> createState() => _EntryWatchState();
}

class _EntryWatchState extends ConsumerState<EntryWatch> {
  Timer? _t;
  String _who = '';
  int _last = -1;
  MyPendingWatch _mine = MyPendingWatch();

  @override
  void dispose() {
    _t?.cancel();
    super.dispose();
  }

  (String, bool, bool) _me() {
    final s = ref.read(sessionProvider).value;
    if (s is! AuthSignedIn) return ('', false, false);
    final u = s.session.user;
    return (u.username, u.role == 'superadmin' && u.org != 'hpcl', u.role == 'entry');
  }

  void _start() {
    final (who, rohanSuper, entry) = _me();
    if (who == _who) return;
    _who = who;
    EntryNotice.hide();   // a new user: the last one's notice goes
    _t?.cancel();
    _t = null;
    _last = -1;
    _mine = MyPendingWatch();
    if (who.isEmpty || !(rohanSuper || entry)) return;
    _tick(first: true);
    if (ref.read(pollIntervalProvider) != null) _t = Timer.periodic(const Duration(seconds: 60), (_) => _tick());
  }

  // red for rejected entries, as the web's popup
  void _say(String m) => EntryNotice.show(context, m, red: m.split('\n').first.endsWith('rejected'));

  Future<void> _tick({bool first = false}) async {
    final (who, rohanSuper, entry) = _me();
    if (who.isEmpty || who != _who) return;
    final repo = ref.read(entryRepositoryProvider);
    try {
      if (rohanSuper) {
        final n = await repo.pendingCount();
        if (!mounted || who != _who) return;
        ref.read(entryPendingProvider.notifier).set(n);
        if (!first && n > _last && _last >= 0) {
          final d = n - _last;
          _say(d == 1 ? 'New pending entry\nA data entry operator submitted a new entry for approval.' : '$d new pending entries\n$d new entries submitted for approval.');
        }
        _last = n;
      }
      if (entry) {
        final m = _mine.check(await repo.myPending());
        if (m != null && mounted && who == _who) _say(m);
      }
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    ref.listen(sessionProvider, (_, _) => _start());
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _start();
    });
    return widget.child;
  }
}
