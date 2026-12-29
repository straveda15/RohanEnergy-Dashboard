import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers.dart';
import '../auth/application/session_controller.dart';

/// The pages the signed-in user put in the bottom bar (App settings), kept on this phone for each user name; null = the standard ones.
final navChoiceProvider = AsyncNotifierProvider<NavChoice, List<String>?>(NavChoice.new);

class NavChoice extends AsyncNotifier<List<String>?> {
  String _key = '';

  @override
  Future<List<String>?> build() async {
    final user = ref.watch(sessionProvider.select((s) => s.value is AuthSignedIn ? (s.value as AuthSignedIn).session.user.username : ''));
    _key = 'bar_$user';
    if (user.isEmpty) return null;
    try {
      final v = await ref.read(tokenStoreProvider).readPref(_key);
      return v == null || v.isEmpty ? null : v.split(',');
    } catch (_) {
      return null; // storage not readable: the standard bar
    }
  }

  Future<void> choose(List<String>? ids) async {
    final v = ids == null || ids.isEmpty ? null : ids;
    state = AsyncData(v);
    await ref.read(tokenStoreProvider).writePref(_key, v?.join(','));
  }
}
