import 'package:flutter_test/flutter_test.dart';
import 'package:tripflow_core/tripflow_core.dart';

void main() {
  test('departure seatsAvailable accounts for holds and bookings', () {
    final d = Departure.fromJson({
      'id': 'd', 'trip_id': 't', 'currency': 'USD', 'status': 'scheduled',
      'starts_on': '2027-01-10', 'ends_on': '2027-01-15', 'price_cents': 1000,
      'capacity': 10, 'seats_held': 2, 'seats_booked': 3,
    });
    expect(d.seatsAvailable, 5);
  });
  test('formatMoney', () => expect(formatMoney(12345, 'USD'), 'USD 123.45'));
}
