import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:tripflow_core/tripflow_core.dart';

/// Current user's role from profiles (RLS lets users read their own row).
final roleProvider = FutureProvider<String?>((ref) async {
  final db = ref.watch(supabaseProvider);
  final uid = db.auth.currentUser?.id;
  if (uid == null) return null;
  final row = await db.from('profiles').select('role').eq('id', uid).single();
  return row['role'] as String;
});

final adminTripsProvider = FutureProvider((ref) =>
    ref.watch(supabaseProvider).from('trips').select().order('created_at', ascending: false));

final adminBookingsProvider = FutureProvider((ref) => ref.watch(supabaseProvider)
    .from('bookings').select('*, departures(starts_on, trips(title))').order('created_at', ascending: false).limit(200));

final adminComplaintsProvider = FutureProvider((ref) =>
    ref.watch(supabaseProvider).from('complaints').select().order('created_at', ascending: false));

final auditLogsProvider = FutureProvider((ref) =>
    ref.watch(supabaseProvider).from('audit_logs').select().order('created_at', ascending: false).limit(200));

final statsProvider = FutureProvider<Map<String, num>>((ref) async {
  final db = ref.watch(supabaseProvider);
  final rows = await db.from('bookings').select('status,total_cents');
  num revenue = 0; int confirmed = 0, cancelled = 0;
  for (final r in rows) {
    if (r['status'] == 'confirmed') { confirmed++; revenue += r['total_cents'] as int; }
    if (r['status'] == 'cancelled') cancelled++;
  }
  return {'confirmed': confirmed, 'cancelled': cancelled, 'revenue_cents': revenue};
});
