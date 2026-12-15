import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:tripflow_core/tripflow_core.dart';
import 'features/login_page.dart';
import 'features/shell.dart';

class _Refresh extends ChangeNotifier {
  _Refresh(Stream<dynamic> s) { _s = s.listen((_) => notifyListeners()); }
  late final StreamSubscription<dynamic> _s;
  @override
  void dispose() { _s.cancel(); super.dispose(); }
}

final adminRouterProvider = Provider<GoRouter>((ref) {
  final db = ref.watch(supabaseProvider);
  return GoRouter(
    refreshListenable: _Refresh(db.auth.onAuthStateChange),
    redirect: (_, state) {
      final session = db.auth.currentSession;
      final aal2 = db.auth.mfa.getAuthenticatorAssuranceLevel().currentLevel == AuthenticatorAssuranceLevels.aal2;
      final onLogin = state.matchedLocation == '/login';
      if (session == null || !aal2) return onLogin ? null : '/login'; // MFA required for every admin session
      if (onLogin) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/login', builder: (_, __) => const LoginPage()),
      GoRoute(path: '/', builder: (_, __) => const AdminShell()),
    ],
  );
});
