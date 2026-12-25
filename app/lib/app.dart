import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'core/theme/app_theme.dart';
import 'features/push/push_registrar.dart';
import 'features/shell/live_updates.dart';
import 'router.dart';

const brandBlue = AppColors.primary;
const brandDark = AppColors.navy;

class PortalApp extends ConsumerWidget {
  const PortalApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'Rohan Portal',
      debugShowCheckedModeBanner: false,
      routerConfig: ref.watch(routerProvider),
      scaffoldMessengerKey: rootMessengerKey,
      builder: (_, child) => PushRegistrar(child: LiveUpdates(child: child ?? const SizedBox.shrink())),
      theme: appTheme(),
    );
  }
}
