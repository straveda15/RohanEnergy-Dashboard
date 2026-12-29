import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/app_theme.dart';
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
        // the portal's login screen: its photo under the same blue-grey shade
        decoration: const BoxDecoration(
          image: DecorationImage(image: AssetImage('assets/images/login-bg.jpg'), fit: BoxFit.cover),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0xB80F2027), Color(0xC72C5364)]),
          ),
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Card(
                    elevation: 12,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 22),
                      child: AutofillGroup(
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                          Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(color: const Color(0xFFF8FAFF), borderRadius: BorderRadius.circular(10), border: Border.all(color: const Color(0xFFDBEAFE))),
                            child: const AppLogos(height: 42),
                          ),
                          const SizedBox(height: 20),
                          const Text('Rohan Energy–HPCL Cluster 2 Reporting Portal',
                              textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.35, fontWeight: FontWeight.w700, color: AppColors.text)),
                          const SizedBox(height: 4),
                          const Text('Secondary Sales & Order Approvals — DEF Cluster 2', textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.muted)),
                          const SizedBox(height: 20),
                          const Text('Sign in', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.text)),
                          const SizedBox(height: 14),
                          _Tabs(value: _org, onChanged: _busy ? null : (o) => setState(() => _org = o)),
                          const SizedBox(height: 16),
                          _Labelled(
                            sap ? 'SAP number' : 'Username',
                            TextField(
                              key: const Key('login-username'),
                              controller: _user,
                              enabled: !_busy,
                              keyboardType: sap ? TextInputType.number : TextInputType.text,
                              autocorrect: false,
                              textInputAction: TextInputAction.next,
                              autofillHints: const [AutofillHints.username],
                              decoration: _box(sap ? 'Enter your outlet SAP number' : 'Enter username'),
                            ),
                          ),
                          const SizedBox(height: 14),
                          _Labelled(
                            'Password',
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
                              decoration: _box('Enter password').copyWith(
                                suffixIcon: IconButton(
                                  tooltip: _showPass ? 'Hide password' : 'Show password',
                                  icon: Icon(_showPass ? Icons.visibility_off_outlined : Icons.visibility_outlined, size: 20, color: AppColors.muted),
                                  onPressed: () => setState(() => _showPass = !_showPass),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 18),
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
      ),
    );
  }
}

InputDecoration _box(String hint) {
  OutlineInputBorder b(Color c) => OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide(color: c, width: 1.5));
  return InputDecoration(
    hintText: hint,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
    border: b(AppColors.border),
    enabledBorder: b(AppColors.border),
    disabledBorder: b(AppColors.border),
    focusedBorder: b(AppColors.primary),
  );
}

/// The portal's field: a small capital label above the box.
class _Labelled extends StatelessWidget {
  const _Labelled(this.label, this.field);
  final String label;
  final Widget field;

  @override
  Widget build(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(label.toUpperCase(), style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, letterSpacing: .5, color: Color(0xFF374151))),
        const SizedBox(height: 5),
        field,
      ]);
}

/// The portal's Rohan Energy / HPCL / SAP No. switch: one outline, the chosen one filled, no lines between them.
class _Tabs extends StatelessWidget {
  const _Tabs({required this.value, required this.onChanged});
  final LoginOrg value;
  final ValueChanged<LoginOrg>? onChanged;

  @override
  Widget build(BuildContext context) => Container(
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: AppColors.border, width: 1.5)),
        clipBehavior: Clip.antiAlias,
        child: Row(children: [
          for (final o in LoginOrg.values)
            Expanded(
              child: Semantics(
                button: true,
                selected: o == value,
                child: Material(
                  color: o == value ? AppColors.primary : Colors.white,
                  child: InkWell(
                    onTap: onChanged == null ? null : () => onChanged!(o),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(o.label, key: Key('login-tab-${o.name}'), maxLines: 1, style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: o == value ? Colors.white : AppColors.muted)),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ]),
      );
}
