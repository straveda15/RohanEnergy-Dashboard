import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../router.dart';
import '../auth/application/session_controller.dart';
import '../notifications/notifications_data.dart';
import 'open_target.dart';
import 'push_service.dart';

/// Ties push notifications to the sign-in: tells the server this phone's push address after sign-in, and opens what a tapped
/// notification is about (marking it read in the bell). Sign-out needs nothing here: the server forgets the phone with the sign-in (app.php token_revoke).
class PushRegistrar extends ConsumerStatefulWidget {
  const PushRegistrar({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<PushRegistrar> createState() => _PushRegistrarState();
}

class _PushRegistrarState extends ConsumerState<PushRegistrar> with WidgetsBindingObserver {
  late final PushService _push;
  StreamSubscription<PushTap>? _taps;
  StreamSubscription<String>? _tokens;
  StreamSubscription<void>? _received;
  bool _ready = false;
  String? _registeredFor;
  PushTap? _pending;

  @override
  void initState() {
    super.initState();
    _push = ref.read(pushServiceProvider);
    _taps = _push.taps.listen((t) {
      // a tap made while signed out must not open something for whoever signs in next
      if (ref.read(sessionProvider).value is AuthSignedOut) return;
      _pending = t;
      _openPending();
    });
    _tokens = _push.tokenChanges.listen(_register);
    _received = _push.received.listen((_) => ref.invalidate(notificationsProvider));
    WidgetsBinding.instance.addObserver(this);
    ref.listenManual(sessionProvider, (_, next) => _onSession(next.value), fireImmediately: true);
    _push.start().then((ok) {
      if (!mounted || !ok) return;
      _ready = true;
      _onSession(ref.read(sessionProvider).value);
    });
  }

  @override
  void dispose() {
    _taps?.cancel();
    _tokens?.cancel();
    _received?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) ref.invalidate(notificationsProvider); // what arrived while the app was away
  }

  Future<void> _onSession(AuthState? s) async {
    if (s is AuthSignedOut) {
      _registeredFor = null;
      _pending = null; // the same for a tap that arrived while the app was still starting
      return;
    }
    if (s is! AuthSignedIn) return;
    _openPending();
    final user = s.session.user.username;
    if (!_ready || _registeredFor == user) return;
    _registeredFor = user;
    try {
      await _push.askPermission();
      final token = await _push.token();
      if (token != null) await _register(token);
    } catch (e) {
      _registeredFor = null; // tried again at the next sign-in or app start
      debugPrint('Push registration failed: $e');
    }
  }

  Future<void> _register(String token) async {
    if (!mounted || ref.read(sessionProvider).value is! AuthSignedIn) return;
    try {
      final version = await ref.read(currentAppVersionProvider.future);
      await ref.read(authRepositoryProvider).registerDevice(token, version);
    } catch (e) {
      _registeredFor = null;
      debugPrint('Push registration failed: $e');
    }
  }

  void _openPending() {
    if (_pending == null || ref.read(sessionProvider).value is! AuthSignedIn) return;
    // after the frame: just after start-up or sign-in the router has not left the splash / sign-in screen yet
    WidgetsBinding.instance.addPostFrameCallback((_) => _open());
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _open() {
    final tap = _pending;
    final s = mounted ? ref.read(sessionProvider).value : null;
    if (tap == null || s is! AuthSignedIn) return;
    _pending = null;
    final router = ref.read(routerProvider);
    final at = router.routerDelegate.currentConfiguration.uri.path;
    if (const {'', '/', '/splash', '/sign-in'}.contains(at)) router.go('/home');

    ref.read(notificationActionsProvider).markRead(tap.nids);
    openTarget(router, s.session, tap.type, tap.id);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
