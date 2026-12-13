import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/money_formatter.dart';

void main() {
  group('formatMoney', () {
    test('groups thousands consistently', () {
      expect(formatMoney(0), '0');
      expect(formatMoney(999), '999');
      expect(formatMoney(1000), '1,000');
      expect(formatMoney(1250000), '1,250,000');
    });

    test('accepts numeric strings and already grouped values', () {
      expect(formatMoney('250000'), '250,000');
      expect(formatMoney('1,250,000'), '1,250,000');
    });

    test('formats TZS values without changing the amount', () {
      expect(formatTzs(200000), 'TZS 200,000');
    });
  });
}
