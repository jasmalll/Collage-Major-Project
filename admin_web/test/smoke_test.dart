import 'package:flutter_test/flutter_test.dart';
import 'package:tripflow_core/tripflow_core.dart';

void main() {
  test('money formatting used by dashboard', () => expect(formatMoney(500, 'USD'), 'USD 5.00'));
}
