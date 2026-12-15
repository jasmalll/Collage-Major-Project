import 'package:supabase_flutter/supabase_flutter.dart';
import 'models.dart';

class TripRepository {
  TripRepository(this._db);
  final SupabaseClient _db;

  Future<List<Trip>> search({String? query, String? destination}) async {
    var q = _db.from('trips').select().eq('status', 'published');
    if (query != null && query.trim().isNotEmpty) {
      final t = query.trim().replaceAll(RegExp(r'[%,()]'), '');
      q = q.or('title.ilike.%$t%,destination.ilike.%$t%,summary.ilike.%$t%');
    }
    if (destination != null) q = q.eq('destination', destination);
    final rows = await q.order('created_at', ascending: false);
    return rows.map<Trip>(Trip.fromJson).toList();
  }

  Future<Trip> byId(String id) async => Trip.fromJson(await _db.from('trips').select().eq('id', id).single());

  Future<List<Map<String, dynamic>>> itinerary(String tripId) =>
      _db.from('itinerary_days').select().eq('trip_id', tripId).order('day_number');

  Future<List<Departure>> departures(String tripId) async {
    final rows = await _db.from('departures').select().eq('trip_id', tripId)
        .eq('status', 'scheduled').gte('starts_on', DateTime.now().toIso8601String().substring(0, 10))
        .order('starts_on');
    return rows.map<Departure>(Departure.fromJson).toList();
  }
}

class BookingRepository {
  BookingRepository(this._db);
  final SupabaseClient _db;

  Future<List<Booking>> mine() async {
    final rows = await _db.from('bookings').select().order('created_at', ascending: false);
    return rows.map<Booking>(Booking.fromJson).toList();
  }

  /// Returns the hosted checkout URL. Pass a stable [idempotencyKey] per user intent.
  Future<({String bookingId, String checkoutUrl})> startBooking({
    required String departureId, required int seats, required String idempotencyKey,
    List<Map<String, dynamic>> travelers = const [],
  }) async {
    final res = await _db.functions.invoke('create-booking',
        headers: {'Idempotency-Key': idempotencyKey},
        body: {'departure_id': departureId, 'seats': seats, 'traveler_details': travelers});
    final data = res.data as Map<String, dynamic>;
    return (bookingId: data['booking_id'] as String, checkoutUrl: data['checkout_url'] as String);
  }

  Future<void> cancel(String bookingId, {String? reason}) async {
    await _db.functions.invoke('cancel-booking', body: {'booking_id': bookingId, 'reason': reason});
  }

  Future<void> submitReview({required String tripId, required String bookingId, required int rating, String comment = ''}) =>
      _db.from('reviews').insert({'trip_id': tripId, 'booking_id': bookingId,
        'user_id': _db.auth.currentUser!.id, 'rating': rating, 'comment': comment});
}
