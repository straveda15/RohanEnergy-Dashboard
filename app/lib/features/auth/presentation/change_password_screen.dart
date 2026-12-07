import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/common.dart';
import '../application/session_controller.dart';

/// Change the signed-in user's own password (auth.php change_password).
/// [forced]: signed in with a default / rule password: no way back, only "Sign out".
class ChangePasswordScreen extends ConsumerStatefulWidget {
  const ChangePasswordScreen({super.key, required this.forced});
  final bool forced;

  @override
  ConsumerState<ChangePasswordScreen> createState() => _ChangePasswordScreenState();
}

class _ChangePasswordScreenState extends ConsumerState<ChangePasswordScreen> {
  final _cur = TextEditingController(), _new = TextEditingController(), _rep = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _cur.dispose();
    _new.dispose();
    _rep.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final cur = _cur.text, next = _new.text.trim(), rep = _rep.text.trim();
    // the same checks the server makes, so the user gets the answer at once (the server checks again)
    String? err;
    if (cur.isEmpty || next.isEmpty || rep.isEmpty) {
      err = 'Please fill in all three fields.';
    } else if (next.length < 8) {
      err = 'The new password must be at least 8 characters.';
    } else if (next != rep) {
      err = 'The two new passwords do not match.';
    } else if (next == cur) {
      err = 'The new password must be different from the current one.';
    }
    if (err != null) {
      setState(() => _error = err);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    // taken before the call: the session refresh that follows rebuilds the routes, and this screen may be rebuilt meanwhile
    final router = GoRouter.of(context);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await ref.read(sessionProvider.notifier).changePassword(cur, next);
      messenger.showSnackBar(const SnackBar(content: Text('Your password has been changed.')));
      if (!widget.forced && router.canPop()) router.pop();
    } catch (e) {
      if (mounted) setState(() => _error = ErrorView.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _field(Key key, TextEditingController c, String label, {bool last = false}) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          key: key,
          controller: c,
          enabled: !_busy,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          textInputAction: last ? TextInputAction.done : TextInputAction.next,
          onSubmitted: last ? (_) => _submit() : null,
          decoration: InputDecoration(labelText: label, border: const OutlineInputBorder()),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !widget.forced,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Change your password'),
          automaticallyImplyLeading: !widget.forced,
          actions: [
            if (widget.forced)
              TextButton(
                key: const Key('forced-sign-out'),
                onPressed: _busy ? null : () => ref.read(sessionProvider.notifier).signOut(),
                child: const Text('Sign out', style: TextStyle(color: Colors.white)),
              ),
          ],
        ),
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              if (widget.forced)
                Container(
                  key: const Key('forced-change-notice'),
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 20),
                  decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(8)),
                  child: const Text('You signed in with a default password. Choose a new password to continue.'),
                ),
              _field(const Key('pw-current'), _cur, 'Current password'),
              _field(const Key('pw-new'), _new, 'New password (at least 8 characters)'),
              _field(const Key('pw-repeat'), _rep, 'Repeat the new password', last: true),
              const SizedBox(height: 4),
              BusyButton(key: const Key('pw-submit'), label: 'Change password', busy: _busy, onPressed: _submit),
              FormError(_error),
            ]),
          ),
        ),
      ),
    );
  }
}
