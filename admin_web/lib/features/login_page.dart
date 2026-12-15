import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tripflow_core/tripflow_core.dart';

/// Email/password, then TOTP challenge (enrols a factor on first login).
class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});
  @override
  ConsumerState<LoginPage> createState() => _LoginState();
}

class _LoginState extends ConsumerState<LoginPage> {
  final _email = TextEditingController(), _pass = TextEditingController(), _code = TextEditingController();
  String? _factorId, _enrollUri, _error;
  bool _needsCode = false;

  Future<void> _signIn() async {
    final auth = ref.read(supabaseProvider).auth;
    try {
      await auth.signInWithPassword(email: _email.text.trim(), password: _pass.text);
      final factors = (await auth.mfa.listFactors()).totp;
      if (factors.isEmpty) {
        final e = await auth.mfa.enroll(factorType: FactorType.totp);
        _factorId = e.id; _enrollUri = e.totp?.uri;
      } else {
        _factorId = factors.first.id;
      }
      setState(() { _needsCode = true; _error = null; });
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    }
  }

  Future<void> _verify() async {
    final auth = ref.read(supabaseProvider).auth;
    try {
      final ch = await auth.mfa.challenge(factorId: _factorId!);
      await auth.mfa.verify(factorId: _factorId!, challengeId: ch.id, code: _code.text.trim());
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: Center(
          child: SizedBox(
            width: 380,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text('TripFlow Admin', style: Theme.of(context).textTheme.headlineMedium),
              const SizedBox(height: 16),
              if (!_needsCode) ...[
                TextField(controller: _email, decoration: const InputDecoration(labelText: 'Email')),
                TextField(controller: _pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                const SizedBox(height: 12),
                FilledButton(onPressed: _signIn, child: const Text('Continue')),
              ] else ...[
                if (_enrollUri != null)
                  SelectableText('Add this to your authenticator app:\n$_enrollUri'),
                TextField(controller: _code, decoration: const InputDecoration(labelText: '6-digit code')),
                const SizedBox(height: 12),
                FilledButton(onPressed: _verify, child: const Text('Verify')),
              ],
              if (_error != null) Padding(padding: const EdgeInsets.only(top: 8),
                  child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
            ]),
          ),
        ),
      );
}
