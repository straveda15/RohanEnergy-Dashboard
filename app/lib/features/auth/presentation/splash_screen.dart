import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/common.dart';
import '../application/session_controller.dart';

/// Shown while the app checks the stored sign-in; shows the problem with "Try again" when the server cannot be reached.
class SplashScreen extends ConsumerWidget {
  const SplashScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider);
    return Scaffold(
      body: SafeArea(
        child: Column(children: [
          const Spacer(),
          const AppLogos(height: 52),
          const SizedBox(height: 32),
          if (s.hasError && !s.isLoading)
            ErrorView(message: ErrorView.messageOf(s.error!), onRetry: () => ref.read(sessionProvider.notifier).retry())
          else
            const LoadingView(),
          const Spacer(),
        ]),
      ),
    );
  }
}
