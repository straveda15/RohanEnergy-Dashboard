import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_exception.dart';
import '../../../core/providers.dart';
import '../../../core/util/version.dart';
import '../data/auth_repository.dart';
import '../data/models.dart';

final authRepositoryProvider = Provider<AuthRepository>((ref) => AuthRepository(ref.watch(apiClientProvider)));

/// Where the app stands: the router sends the user to the matching screen.
sealed class AuthState {
  const AuthState();
}

/// This app version is older than the server's min_app_version.
class AuthUpdateRequired extends AuthState {
  const AuthUpdateRequired(this.info, this.current);
  final AppVersionInfo info;
  final String current;
}

class AuthSignedOut extends AuthState {
  const AuthSignedOut([this.message]);

  /// Why the session ended (expired, password changed, ...), shown on the sign-in screen.
  final String? message;
}

class AuthSignedIn extends AuthState {
  const AuthSignedIn(this.session);
  final SessionInfo session;
}

final sessionProvider = AsyncNotifierProvider<SessionController, AuthState>(SessionController.new);

/// Start-up (update gate -> stored sign-in -> auth.php check), sign-in, password change and sign-out.
class SessionController extends AsyncNotifier<AuthState> {
  AuthRepository get _repo => ref.read(authRepositoryProvider);

  @override
  Future<AuthState> build() async {
    final sub = ref.read(apiClientProvider).signedOut.listen((reason) {
      if (state.value is AuthSignedIn) state = AsyncData(AuthSignedOut(reason));
    });
    ref.onDispose(sub.cancel);

    final gate = await _updateGate();
    if (gate != null) return gate;
    if (!await _repo.hasTokens()) return const AuthSignedOut();
    try {
      return AuthSignedIn(await _repo.check());
    } on ApiException catch (e) {
      if (e.isAuth) return AuthSignedOut(e.code == 'token_missing' ? null : e.message);
      rethrow; // network / server trouble: the splash screen shows it with "Try again"
    }
  }

  /// Null when this version may be used. A failed check does not block (the server is asked again at the next start).
  Future<AuthState?> _updateGate() async {
    try {
      final info = await _repo.appVersion();
      final current = await ref.read(currentAppVersionProvider.future);
      if (compareVersions(current, info.minAppVersion) < 0) return AuthUpdateRequired(info, current);
    } catch (_) {/* offline: the session check below reports it */}
    return null;
  }

  /// Throws [ApiException] with the server's message when the sign-in fails; the sign-in screen shows it.
  Future<void> signIn(LoginOrg org, String username, String password) async {
    final s = await _repo.signIn(org, username, password);
    state = AsyncData(AuthSignedIn(s));
  }

  Future<void> changePassword(String current, String next) async {
    final now = state.value;
    await _repo.changePassword(current, next, distributor: now is AuthSignedIn && now.session.user.distributor);
    await refreshSession();
  }

  /// Ask the server again (pages or the password flag may have changed).
  Future<void> refreshSession() async {
    try {
      state = AsyncData(AuthSignedIn(await _repo.check()));
    } on ApiException catch (e) {
      if (e.isAuth) {
        state = AsyncData(AuthSignedOut(e.message));
      } else {
        rethrow;
      }
    }
  }

  Future<void> signOut() async {
    await _repo.signOut();
    state = const AsyncData(AuthSignedOut());
  }

  /// "Try again" on the splash screen.
  void retry() => ref.invalidateSelf();
}
