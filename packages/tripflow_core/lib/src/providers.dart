import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';
import 'repositories.dart';

final supabaseProvider = Provider<SupabaseClient>((_) => Supabase.instance.client);
final tripRepoProvider = Provider((ref) => TripRepository(ref.watch(supabaseProvider)));
final bookingRepoProvider = Provider((ref) => BookingRepository(ref.watch(supabaseProvider)));

final authStateProvider = StreamProvider<AuthState>((ref) => ref.watch(supabaseProvider).auth.onAuthStateChange);

final tripSearchProvider = FutureProvider.family<List<Trip>, String>(
    (ref, q) => ref.watch(tripRepoProvider).search(query: q));
final tripProvider = FutureProvider.family<Trip, String>((ref, id) => ref.watch(tripRepoProvider).byId(id));
final departuresProvider = FutureProvider.family<List<Departure>, String>(
    (ref, id) => ref.watch(tripRepoProvider).departures(id));
final itineraryProvider = FutureProvider.family<List<Map<String, dynamic>>, String>(
    (ref, id) => ref.watch(tripRepoProvider).itinerary(id));
final myBookingsProvider = FutureProvider<List<Booking>>((ref) => ref.watch(bookingRepoProvider).mine());
