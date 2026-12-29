import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';
import 'core/util/downloads.dart';
import 'features/push/firebase_push.dart';
import 'features/push/push_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  final push = FirebasePushService();
  notifyDownloaded = push.downloaded;
  runApp(ProviderScope(
    retry: noRetry,
    overrides: [pushServiceProvider.overrideWithValue(push)],
    child: const PortalApp(),
  ));
}

/// Riverpod 3 retries failed providers by itself; the app shows errors with "Try again" instead (no silent repeated sign-ins).
Duration? noRetry(int retryCount, Object error) => null;
