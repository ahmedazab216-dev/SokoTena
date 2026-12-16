import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/marketplace_safety_scanner.dart';

void main() {
  group('MarketplaceSafetyScanner', () {
    test('flags advance-payment pressure in English and Kiswahili', () {
      expect(
        MarketplaceSafetyScanner.scanText('Please pay a deposit before viewing'),
        contains('Advance-payment pressure'),
      );
      expect(
        MarketplaceSafetyScanner.scanText('Lipa kwanza kabla ya kuona bidhaa'),
        contains('Advance-payment pressure'),
      );
    });

    test('flags requests for OTPs and passwords', () {
      expect(
        MarketplaceSafetyScanner.scanText('Send your OTP to verify your account'),
        contains('Requests for secret codes or credentials'),
      );
    });

    test('does not flag an ordinary product question', () {
      expect(
        MarketplaceSafetyScanner.scanText('Can I inspect the television this afternoon?'),
        isEmpty,
      );
    });

    test('checks listing title and description together', () {
      expect(
        MarketplaceSafetyScanner.scanListing(
          title: 'Investment opportunity',
          description: 'Guaranteed profit and double your money',
        ),
        contains('Unrealistic profit or investment claim'),
      );
    });
  });
}
