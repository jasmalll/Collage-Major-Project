class Trip {
  final String id, title, slug, summary, description, destination, status;
  final int durationDays, ratingCount;
  final double ratingAvg;
  final String? coverPath;
  const Trip({required this.id, required this.title, required this.slug, required this.summary,
    required this.description, required this.destination, required this.status,
    required this.durationDays, required this.ratingAvg, required this.ratingCount, this.coverPath});

  factory Trip.fromJson(Map<String, dynamic> j) => Trip(
        id: j['id'], title: j['title'], slug: j['slug'], summary: j['summary'] ?? '',
        description: j['description'] ?? '', destination: j['destination'], status: j['status'],
        durationDays: j['duration_days'], ratingAvg: (j['rating_avg'] as num).toDouble(),
        ratingCount: j['rating_count'], coverPath: j['cover_path']);
}

class Departure {
  final String id, tripId, currency, status;
  final DateTime startsOn, endsOn;
  final int priceCents, capacity, seatsHeld, seatsBooked;
  const Departure({required this.id, required this.tripId, required this.currency, required this.status,
    required this.startsOn, required this.endsOn, required this.priceCents, required this.capacity,
    required this.seatsHeld, required this.seatsBooked});

  int get seatsAvailable => capacity - seatsHeld - seatsBooked;

  factory Departure.fromJson(Map<String, dynamic> j) => Departure(
        id: j['id'], tripId: j['trip_id'], currency: (j['currency'] as String).trim(), status: j['status'],
        startsOn: DateTime.parse(j['starts_on']), endsOn: DateTime.parse(j['ends_on']),
        priceCents: j['price_cents'], capacity: j['capacity'],
        seatsHeld: j['seats_held'], seatsBooked: j['seats_booked']);
}

class Booking {
  final String id, reference, departureId, status, currency;
  final int seats, totalCents, refundCents;
  final DateTime? holdExpiresAt;
  const Booking({required this.id, required this.reference, required this.departureId, required this.status,
    required this.currency, required this.seats, required this.totalCents, required this.refundCents,
    this.holdExpiresAt});

  factory Booking.fromJson(Map<String, dynamic> j) => Booking(
        id: j['id'], reference: j['reference'], departureId: j['departure_id'], status: j['status'],
        currency: (j['currency'] as String).trim(), seats: j['seats'], totalCents: j['total_cents'],
        refundCents: j['refund_cents'] ?? 0,
        holdExpiresAt: j['hold_expires_at'] == null ? null : DateTime.parse(j['hold_expires_at']));
}

String formatMoney(int cents, String currency) => '$currency ${(cents / 100).toStringAsFixed(2)}';
