import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/providers.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/common.dart';
import '../auth/application/session_controller.dart';
import '../auth/data/models.dart';
import '../push/push_service.dart';
import '../shell/home_shell.dart';
import '../shell/nav_choice.dart';
import '../shell/page_registry.dart';

/// The app's own settings (the web has none of these): which pages sit in the bottom bar, and a check of the notifications.
class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(sessionProvider).value;
    if (s is! AuthSignedIn) return const Scaffold(body: LoadingView());
    final chosen = ref.watch(navChoiceProvider).value;
    final pages = [for (final p in visiblePages(s.session.pages)) if (pageRegistry[p.id]!.built) p];
    final bar = menuOf(s.session.pages, maxTabs: HomeShell.maxTabs, chosen: chosen).tabs;
    return Scaffold(
      appBar: AppBar(title: const Text('App settings')),
      body: ListView(padding: const EdgeInsets.fromLTRB(12, 12, 12, 24), children: [
        _BottomBarCard(pages: pages, bar: bar, custom: chosen != null),
        const SizedBox(height: 12),
        const _NotificationCard(),
      ]),
    );
  }
}

class _BottomBarCard extends ConsumerWidget {
  const _BottomBarCard({required this.pages, required this.bar, required this.custom});
  final List<AppPage> pages, bar;
  final bool custom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = [for (final p in bar) p.id];
    final full = ids.length >= HomeShell.maxTabs;
    Future<void> save(List<String> v) => ref.read(navChoiceProvider.notifier).choose(v);
    Widget move(String id, int by, IconData icon, String tip) {
      final i = ids.indexOf(id), j = i + by;
      return IconButton(
        key: Key('bar-${by < 0 ? 'up' : 'down'}-$id'),
        tooltip: tip,
        visualDensity: VisualDensity.compact,
        icon: Icon(icon, size: 20),
        onPressed: j < 0 || j >= ids.length
            ? null
            : () {
                final v = [...ids]..removeAt(i);
                save(v..insert(j, id));
              },
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(4, 14, 4, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 12),
            child: Text('Bottom bar', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Text('Choose up to ${HomeShell.maxTabs} pages for the bar; the rest are under More. ${ids.length} of ${HomeShell.maxTabs} chosen.', style: const TextStyle(color: AppColors.muted, fontSize: 12.5)),
          ),
          // the chosen ones first, in the bar's order
          for (final p in [...bar, ...pages.where((p) => !ids.contains(p.id))])
            ListTile(
              key: Key('bar-${p.id}'),
              dense: true,
              contentPadding: const EdgeInsets.only(left: 4, right: 4),
              leading: Checkbox(
                value: ids.contains(p.id),
                // at least one page stays; a fifth needs one taken out first
                onChanged: ids.contains(p.id)
                    ? (ids.length > 1 ? (_) => save([...ids]..remove(p.id)) : null)
                    : (full ? null : (_) => save([...ids, p.id])),
              ),
              title: Row(children: [
                Icon(pageRegistry[p.id]!.icon, size: 18, color: ids.contains(p.id) ? AppColors.primary : AppColors.muted),
                const SizedBox(width: 8),
                Expanded(child: Text(p.label, style: const TextStyle(fontSize: 13.5))),
              ]),
              trailing: ids.contains(p.id)
                  ? Row(mainAxisSize: MainAxisSize.min, children: [move(p.id, -1, Icons.arrow_upward, 'Move left in the bar'), move(p.id, 1, Icons.arrow_downward, 'Move right in the bar')])
                  : null,
            ),
          if (custom)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(key: const Key('bar-reset'), onPressed: () => ref.read(navChoiceProvider.notifier).choose(null), child: const Text('Use the standard bar')),
            ),
        ]),
      ),
    );
  }
}

class _NotificationCard extends ConsumerStatefulWidget {
  const _NotificationCard();

  @override
  ConsumerState<_NotificationCard> createState() => _NotificationCardState();
}

class _NotificationCardState extends ConsumerState<_NotificationCard> {
  bool _busy = false;
  List<(bool, String)> _result = const [];

  /// Each step a notification needs, checked in order: the phone allows it, the phone is known to the server, the server can send.
  Future<void> _test() async {
    setState(() {
      _busy = true;
      _result = const [];
    });
    final out = <(bool, String)>[];
    try {
      final PushService push = ref.read(pushServiceProvider);
      if (!await push.start()) {
        out.add((false, 'This build of the app has no notification set-up.'));
      } else {
        await push.askPermission();
        final allowed = await push.allowed();
        out.add((allowed, allowed ? 'This phone allows notifications.' : 'Notifications are blocked for this app. Allow them in the phone\'s Settings > Apps > Rohan Portal > Notifications.'));
        final token = await push.token();
        if (token == null) {
          out.add((false, 'The phone could not get a push address. Check that it has internet and Google Play services.'));
        } else {
          final auth = ref.read(authRepositoryProvider);
          await auth.registerDevice(token, await ref.read(currentAppVersionProvider.future));
          final r = await auth.pushTest();
          final sent = (r['sent'] as num? ?? 0) > 0;
          out.add((sent, sent ? 'The server sent a test notification. It should appear in a few seconds.' : 'The server could not send: ${r['why']}.'));
        }
      }
    } catch (e) {
      out.add((false, ErrorView.messageOf(e)));
    }
    if (mounted) {
      setState(() {
        _busy = false;
        _result = out;
      });
    }
  }

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Text('Notifications', style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            const Text('Sends a test notification to this phone and says what is wrong if it cannot.', style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
            const SizedBox(height: 12),
            BusyButton(key: const Key('push-test'), label: 'Send test notification', busy: _busy, onPressed: _test),
            for (final (ok, text) in _result)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Icon(ok ? Icons.check_circle : Icons.error, size: 18, color: ok ? AppColors.green : AppColors.red),
                  const SizedBox(width: 8),
                  Expanded(child: Text(text, style: const TextStyle(fontSize: 13))),
                ]),
              ),
          ]),
        ),
      );
}
