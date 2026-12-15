import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tripflow_core/tripflow_core.dart';

class AuthPage extends ConsumerStatefulWidget {
  const AuthPage({super.key});
  @override
  ConsumerState<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends ConsumerState<AuthPage> {
  final _email = TextEditingController(), _pass = TextEditingController(), _name = TextEditingController();
  bool _signUp = false, _busy = false;
  String? _error;

  Future<void> _submit() async {
    setState(() { _busy = true; _error = null; });
    final auth = ref.read(supabaseProvider).auth;
    try {
      if (_signUp) {
        await auth.signUp(email: _email.text.trim(), password: _pass.text, data: {'full_name': _name.text.trim()});
      } else {
        await auth.signInWithPassword(email: _email.text.trim(), password: _pass.text);
      }
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: ListView(padding: const EdgeInsets.all(24), shrinkWrap: true, children: [
                Text('TripFlow', style: Theme.of(context).textTheme.headlineLarge),
                const SizedBox(height: 24),
                if (_signUp) TextField(controller: _name, decoration: const InputDecoration(labelText: 'Full name')),
                TextField(controller: _email, keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email')),
                TextField(controller: _pass, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
                if (_error != null) Padding(padding: const EdgeInsets.only(top: 8),
                    child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
                const SizedBox(height: 16),
                FilledButton(onPressed: _busy ? null : _submit, child: Text(_signUp ? 'Create account' : 'Sign in')),
                TextButton(onPressed: () => setState(() => _signUp = !_signUp),
                    child: Text(_signUp ? 'Have an account? Sign in' : 'New here? Create account')),
              ]),
            ),
          ),
        ),
      );
}
