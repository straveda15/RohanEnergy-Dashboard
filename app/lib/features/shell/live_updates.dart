import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../auth/application/session_controller.dart';
import '../orders/application/order_list_controller.dart';
import '../orders/data/order_models.dart';

/// How often the web re-checks the server while the portal is open (orders.js POLL_MS). Null switches the checks off (widget tests).
final pollIntervalProvider = Provider<Duration?>((ref) => const Duration(seconds: 10));

/// Counts the checks; the open list / order / returns page listens to it and reloads quietly, as the web's pollTick does.
final pollTickProvider = NotifierProvider<PollTick, int>(PollTick.new);

class PollTick extends Notifier<int> {
  @override
  int build() => 0;
  void tick() => state++;
}

/// For messages that do not belong to one screen ("1 new order is waiting for your approval").
final rootMessengerKey = GlobalKey<ScaffoldMessengerState>();

/// The pages whose badges and lists come from orders.php.
const _orderPages = {'myorders', 'approvals', 'allorders', 'returns', 'neworder'};

/// Keeps the app in step with the server the way the web does: every 10 s while the app is in the foreground, and at once when it comes back,
/// the badges (orders.php meta: My Orders, Approvals, Returns) are read again and the open page reloads; when more orders are waiting for this
/// user's decision than at the last check, it says so (the web's toast). Nothing runs while the app is in the background.
class LiveUpdates extends ConsumerStatefulWidget {
  const LiveUpdates({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<LiveUpdates> createState() => _LiveUpdatesState();
}

class _LiveUpdatesState extends ConsumerState<LiveUpdates> with WidgetsBindingObserver {
  Timer? _timer;
  bool _foreground = true;
  int? _awaiting;

  bool _active(AuthState? s) => s is AuthSignedIn && s.session.pages.any((p) => _orderPages.contains(p.id));

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restart();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final was = _foreground;
    _foreground = state == AppLifecycleState.resumed;
    if (_foreground && !was) _tick();   // back in the app: check at once, like the web when its tab is shown again
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    _timer = null;
    final every = ref.read(pollIntervalProvider);
    if (every != null && _foreground) _timer = Timer.periodic(every, (_) => _tick());
  }

  void _tick() {
    if (!mounted || !_active(ref.read(sessionProvider).value)) return;
    ref.invalidate(ordersMetaProvider);
    ref.read(pollTickProvider.notifier).tick();
  }

  @override
  Widget build(BuildContext context) {
    if (_active(ref.watch(sessionProvider).value)) {
      ref.listen<AsyncValue<OrdersMeta>>(ordersMetaProvider, (_, next) {
        final m = next.value;
        if (m == null || next.isLoading) return;
        final n = m.awaiting.count, before = _awaiting;
        _awaiting = n;
        if (before != null && n > before && const {'admin', 'hpcl', 'rohan'}.contains(m.me.kind)) {
          final d = n - before;
          rootMessengerKey.currentState?.showSnackBar(SnackBar(
            key: const Key('new-awaiting'),
            content: Text(d == 1 ? '1 new order is waiting for your approval' : '$d new orders are waiting for your approval'),
          ));
        }
      });
    } else {
      _awaiting = null;
    }
    return widget.child;
  }
}
