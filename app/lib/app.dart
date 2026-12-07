import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'features/shell/live_updates.dart';
import 'router.dart';

const brandBlue = Color(0xFF1A56DB);
const brandDark = Color(0xFF1A1A2E);

class PortalApp extends ConsumerWidget {
  const PortalApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Rohan Portal',
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      scaffoldMessengerKey: rootMessengerKey,
      builder: (_, child) => LiveUpdates(child: child ?? const SizedBox.shrink()),
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: brandBlue, primary: brandBlue),
        appBarTheme: const AppBarTheme(backgroundColor: brandDark, foregroundColor: Colors.white),
        inputDecorationTheme: const InputDecorationTheme(isDense: true),
      ),
    );
  }
}
