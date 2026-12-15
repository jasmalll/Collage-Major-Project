import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:tripflow_core/tripflow_core.dart';
import 'features/auth_page.dart';
import 'features/bookings_page.dart';
import 'features/trip_detail_page.dart';
import 'features/trips_page.dart';

class _AuthRefresh extends ChangeNotifier {
  _AuthRefresh(Stream<dynamic> s) { _sub = s.listen((_) => notifyListeners()); }
  late final StreamSubscription<dynamic> _sub;
  @override
  void dispose() { _sub.cancel(); super.dispose(); }
}

final routerProvider = Provider<GoRouter>((ref) {
  final db = ref.watch(supabaseProvider);
  return GoRouter(
    initialLocation: '/',
    refreshListenable: _AuthRefresh(db.auth.onAuthStateChange),
    redirect: (_, state) {
      final signedIn = db.auth.currentSession != null;
      final onAuth = state.matchedLocation == '/auth';
      if (!signedIn && !onAuth) return '/auth';
      if (signedIn && onAuth) return '/';
      return null;
    },
    routes: [
      GoRoute(path: '/auth', builder: (_, __) => const AuthPage()),
      GoRoute(path: '/', builder: (_, __) => const TripsPage(), routes: [
        GoRoute(path: 'trip/:id', builder: (_, s) => TripDetailPage(tripId: s.pathParameters['id']!)),
        GoRoute(path: 'bookings', builder: (_, __) => const BookingsPage()),
      ]),
    ],
  );
});
