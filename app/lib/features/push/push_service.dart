import 'package:flutter_riverpod/flutter_riverpod.dart';

/// What a tapped notification asks to open: the server's `type` (order, approvals, orders, returns, purchase, dpo) and the order's id.
class PushTap {
  const PushTap(this.type, [this.id, this.nids = const []]);
  final String type;
  final int? id;

  /// The rows of the bell's history this notification stands for (several for a summary); tapping it marks them read.
  final List<int> nids;

  /// From a message's data `{type, id, nid}`; null when it is not one of the portal's notifications.
  static PushTap? fromData(Map<String, dynamic> data) {
    final type = data['type'];
    if (type is! String || type.isEmpty) return null;
    final nids = '${data['nid'] ?? ''}'.split(',').map(int.tryParse).nonNulls.toList();
    return PushTap(type, int.tryParse('${data['id'] ?? ''}'), nids);
  }
}

/// Push notifications of this phone. The real one is FirebasePushService; tests and builds without it use [NoPushService].
abstract class PushService {
  /// Gets ready. False when this build has no Firebase set up: then nothing else is asked.
  Future<bool> start();

  /// The phone's permission question (Android 13+, iPhone); asked once by the system, after sign-in.
  Future<void> askPermission();

  /// Whether the phone lets the app show notifications.
  Future<bool> allowed();

  /// This phone's push address, which the server keeps (app.php device_register).
  Future<String?> token();
  Stream<String> get tokenChanges;

  /// Notifications the user tapped, including the one that opened the app.
  Stream<PushTap> get taps;

  /// A notification arrived while the app is open.
  Stream<void> get received;

  /// Takes notifications out of the phone's tray (they were read in the app).
  Future<void> clear(List<int> nids);
  Future<void> clearAll();
}

class NoPushService implements PushService {
  const NoPushService();
  @override
  Future<bool> start() async => false;
  @override
  Future<void> askPermission() async {}
  @override
  Future<bool> allowed() async => false;
  @override
  Future<String?> token() async => null;
  @override
  Stream<String> get tokenChanges => const Stream.empty();
  @override
  Stream<PushTap> get taps => const Stream.empty();
  @override
  Stream<void> get received => const Stream.empty();
  @override
  Future<void> clear(List<int> nids) async {}
  @override
  Future<void> clearAll() async {}
}

/// main() puts the Firebase one here.
final pushServiceProvider = Provider<PushService>((ref) => const NoPushService());
