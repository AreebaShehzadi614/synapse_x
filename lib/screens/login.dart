import 'package:flutter/material.dart';
import '../i18n.dart';
import '../state.dart';
import '../theme.dart';
import '../widgets.dart';
import 'home.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _form = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _pass = TextEditingController();
  bool _isLogin = true, _hide = true, _busy = false;

  void _go() => Navigator.of(context)
      .pushReplacement(MaterialPageRoute(builder: (_) => const HomeShell()));

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _busy = true);
    final err = _isLogin
        ? await appState.signIn(_email.text.trim(), _pass.text)
        : await appState.signUp(
            _name.text.trim(), _email.text.trim(), _pass.text);
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    _go();
  }

  Future<void> _google() async {
    setState(() => _busy = true);
    final err = await appState.signInWithGoogle();
    if (!mounted) return;
    setState(() => _busy = false);
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    _go();
  }

  Future<void> _offline() async {
    await appState.continueOffline();
    if (mounted) _go();
  }

  @override
  Widget build(BuildContext context) {
    return LangBuilder(builder: (context) => Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 26, vertical: 20),
            child: Form(
              key: _form,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () => langCtl.set(!langCtl.ur),
                      icon: const Icon(Icons.language, size: 18),
                      label: Text(langCtl.ur ? 'English' : 'اردو'),
                    ),
                  ),
                  const Center(child: Logo(size: 76)),
                  const SizedBox(height: 18),
                  Text(tr('SYNAPSE X'),
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          fontSize: 26,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 4)),
                  const SizedBox(height: 4),
                  Text(tr('Making Roads Smarter. Making Journeys Safer.'),
                      textAlign: TextAlign.center,
                      style: TextStyle(color: kMuted, fontSize: 13)),
                  const SizedBox(height: 28),
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                        color: kLavender,
                        borderRadius: BorderRadius.circular(16)),
                    child: Row(children: [
                      _tab(tr('Login'), _isLogin, () => setState(() => _isLogin = true)),
                      _tab(tr('Sign Up'), !_isLogin, () => setState(() => _isLogin = false)),
                    ]),
                  ),
                  const SizedBox(height: 22),
                  if (!_isLogin) ...[
                    TextFormField(
                      controller: _name,
                      decoration: InputDecoration(
                          labelText: tr('Full name'),
                          prefixIcon: Icon(Icons.person_outline)),
                      validator: (v) =>
                          (v == null || v.trim().length < 2) ? tr('Enter your name') : null,
                    ),
                    const SizedBox(height: 14),
                  ],
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    decoration: InputDecoration(
                          labelText: tr('Email'),
                        prefixIcon: Icon(Icons.mail_outline)),
                    validator: (v) => (v == null || !v.contains('@') || !v.contains('.'))
                        ? tr('Enter a valid email')
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _pass,
                    obscureText: _hide,
                    decoration: InputDecoration(
                      labelText: tr('Password'),
                      prefixIcon: const Icon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        icon: Icon(_hide ? Icons.visibility_off : Icons.visibility),
                        onPressed: () => setState(() => _hide = !_hide),
                      ),
                    ),
                    validator: (v) =>
                        (v == null || v.length < 6) ? tr('Minimum 6 characters') : null,
                  ),
                  const SizedBox(height: 22),
                  FilledButton(
                    onPressed: _busy ? null : _submit,
                    child: _busy
                        ? const SizedBox(
                            width: 22,
                            height: 22,
                            child: CircularProgressIndicator(
                                strokeWidth: 2.4, color: Colors.white))
                        : Text(_isLogin ? tr('Login') : tr('Create account')),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy ? null : _google,
                    icon: Text(tr('G'),
                        style: TextStyle(fontSize: 20, fontWeight: FontWeight.w900)),
                    label: Text(tr('Continue with Google')),
                  ),
                  const SizedBox(height: 18),
                  Row(children: [
                    Expanded(child: Divider(color: kBorder)),
                    Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Text(tr('or'), style: TextStyle(color: kMuted))),
                    Expanded(child: Divider(color: kBorder)),
                  ]),
                  const SizedBox(height: 18),
                  OutlinedButton.icon(
                    onPressed: _offline,
                    icon: const Icon(Icons.cloud_off_rounded),
                    label: Text(tr('Continue in Offline Mode')),
                  ),
                  const SizedBox(height: 10),
                  Text(tr('Offline mode saves hazards on your device and syncs them later.'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: kMuted, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ));
  }

  Widget _tab(String t, bool on, VoidCallback f) => Expanded(
        child: GestureDetector(
          onTap: f,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
                color: on ? kPurple : Colors.transparent,
                borderRadius: BorderRadius.circular(12)),
            child: Text(t,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: on ? Colors.white : kPurple)),
          ),
        ),
      );
}
