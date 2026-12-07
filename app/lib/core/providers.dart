import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'config/flavor.dart';
import 'network/api_client.dart';
import 'storage/token_store.dart';

/// Where the tokens are kept (overridden in tests).
final tokenStoreProvider = Provider<TokenStore>((ref) => SecureTokenStore());

/// The one HTTP client of the app.
final apiClientProvider = Provider<ApiClient>((ref) {
  final c = ApiClient(baseUrl: apiBase, store: ref.watch(tokenStoreProvider));
  ref.onDispose(c.dispose);
  return c;
});

/// This app's version (pubspec "version"), for the update gate.
final currentAppVersionProvider = FutureProvider<String>((ref) async => (await PackageInfo.fromPlatform()).version);
