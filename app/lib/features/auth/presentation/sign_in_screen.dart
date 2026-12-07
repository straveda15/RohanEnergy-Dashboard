import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/common.dart';
import '../application/session_controller.dart';
import '../data/models.dart';

/// The portal's sign-in: Rohan Energy / HPCL / SAP No. tabs, same texts as the web.
class SignInScreen extends ConsumerStatefulWidget {
  const SignInScreen({super.key});

  @override
  ConsumerState<SignInScreen> createState() => _SignInScreenState();
}

class _SignInScreenState extends ConsumerState<SignInScreen> {
  final _user = TextEditingController(), _pass = TextEditingController();
  LoginOrg _org = LoginOrg.rohan;
  bool _busy = false, _showPass = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    ref.read(authRepositoryProvider).lastLoginOrg().then((o) {
      if (mounted) setState(() => _org = o);
    });
    final s = ref.read(sessionProvider).value;
    if (s is AuthSignedOut) _error = s.message;   // why the last session ended
  }

  @override
  void dispose() {
    _user.dispose();
    _pass.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final u = _user.text.trim(), p = _pass.text.trim();
    if (u.isEmpty || p.isEmpty) {
      setState(() => _error = _org == LoginOrg.sap ? 'Please enter your SAP number and password.' : 'Please enter your username and password.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(sessionProvider.notifier).signIn(_org, u, p);
    } catch (e) {
      if (mounted) setState(() => _error = ErrorView.messageOf(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final sap = _org == LoginOrg.sap;
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          image: DecorationImage(
            image: AssetImage('assets/images/login-bg.jpg'),
            fit: BoxFit.cover,
            colorFilter: ColorFilter.mode(Color(0xC20F2027), BlendMode.srcOver),
          ),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 440),
                child: Card(
                  elevation: 12,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
                    child: AutofillGroup(
                      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        const AppLogos(),
                        const SizedBox(height: 20),
                        const Text('Rohan Energy–HPCL Cluster 2 Reporting Portal',
                            textAlign: TextAlign.center, style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700, color: Color(0xFF1A1A2E))),
                        const SizedBox(height: 4),
                        const Text('Secondary Sales & Order Approvals — DEF Cluster 2',
                            textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: Color(0xFF6B7280))),
                        const SizedBox(height: 20),
                        Text('Sign in', style: Theme.of(context).textTheme.titleLarge),
                        const SizedBox(height: 12),
                        SegmentedButton<LoginOrg>(
                          showSelectedIcon: false,
                          segments: [
                            for (final o in LoginOrg.values)
                              ButtonSegment(value: o, label: FittedBox(fit: BoxFit.scaleDown, child: Text(o.label, key: Key('login-tab-${o.name}'), maxLines: 1))),
                          ],
                          selected: {_org},
                          onSelectionChanged: _busy ? null : (s) => setState(() => _org = s.first),
                        ),
                        const SizedBox(height: 16),
                        TextField(
                          key: const Key('login-username'),
                          controller: _user,
                          enabled: !_busy,
                          keyboardType: sap ? TextInputType.number : TextInputType.text,
                          autocorrect: false,
                          textInputAction: TextInputAction.next,
                          autofillHints: const [AutofillHints.username],
                          decoration: InputDecoration(
                            labelText: sap ? 'SAP number' : 'Username',
                            hintText: sap ? 'Enter your outlet SAP number' : 'Enter username',
                            border: const OutlineInputBorder(),
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextField(
                          key: const Key('login-password'),
                          controller: _pass,
                          enabled: !_busy,
                          obscureText: !_showPass,
                          autocorrect: false,
                          enableSuggestions: false,
                          textInputAction: TextInputAction.done,
                          autofillHints: const [AutofillHints.password],
                          onSubmitted: (_) => _submit(),
                          decoration: InputDecoration(
                            labelText: 'Password',
                            hintText: 'Enter password',
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              tooltip: _showPass ? 'Hide password' : 'Show password',
                              icon: Icon(_showPass ? Icons.visibility_off : Icons.visibility),
                              onPressed: () => setState(() => _showPass = !_showPass),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        BusyButton(key: const Key('login-submit'), label: 'Sign In →', busy: _busy, onPressed: _submit),
                        FormError(_error),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
