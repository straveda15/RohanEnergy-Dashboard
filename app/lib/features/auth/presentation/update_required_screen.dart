import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/widgets/common.dart';
import '../application/session_controller.dart';

/// This version is older than the server's min_app_version: the app cannot be used until it is updated.
class UpdateRequiredScreen extends ConsumerWidget {
  const UpdateRequiredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider).value;
    if (s is! AuthUpdateRequired) return const Scaffold(body: LoadingView());
    final url = s.info.updateUrl;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const AppLogos(),
            const SizedBox(height: 32),
            const Icon(Icons.system_update, size: 56, color: Color(0xFF1A56DB)),
            const SizedBox(height: 16),
            Text('Update required', key: const Key('update-required'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            Text(
              s.info.message.isNotEmpty ? s.info.message : 'This version of the app (${s.current}) is no longer supported. Please install version ${s.info.minAppVersion} or newer.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            if (url.isNotEmpty)
              FilledButton.icon(
                onPressed: () => launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication),
                icon: const Icon(Icons.open_in_new),
                label: const Text('Update now'),
              )
            else
              const Text('Ask your administrator for the new version.', textAlign: TextAlign.center),
            const SizedBox(height: 8),
            TextButton(onPressed: () => ref.read(sessionProvider.notifier).retry(), child: const Text('Check again')),
          ]),
        ),
      ),
    );
  }
}
