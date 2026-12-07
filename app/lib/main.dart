import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(ProviderScope(retry: noRetry, child: const PortalApp()));
}

/// Riverpod 3 retries failed providers by itself; the app shows errors with "Try again" instead (no silent repeated sign-ins).
Duration? noRetry(int retryCount, Object error) => null;
