import 'package:flutter_test/flutter_test.dart';
import 'package:tripflow_core/tripflow_core.dart';

void main() {
  test('booking parses hold expiry', () {
    final b = Booking.fromJson({
      'id': '1', 'reference': 'ABC12345', 'departure_id': 'd', 'status': 'pending_payment',
      'currency': 'USD ', 'seats': 2, 'total_cents': 2000, 'refund_cents': 0,
      'hold_expires_at': '2027-01-01T10:00:00Z',
    });
    expect(b.currency, 'USD');
    expect(b.holdExpiresAt, isNotNull);
  });
}
