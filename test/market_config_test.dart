import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/market_config.dart';

void main() {
  group('MarketConfig', () {
    test('keeps Tanzania and Kenya currencies distinct', () {
      expect(MarketConfig.tanzania.countryCode, 'TZ');
      expect(MarketConfig.tanzania.currencyCode, 'TZS');
      expect(MarketConfig.kenya.countryCode, 'KE');
      expect(MarketConfig.kenya.currencyCode, 'KES');
    });

    test('resolves country codes case-insensitively', () {
      expect(MarketConfig.fromCountryCode('ke'), MarketConfig.kenya);
      expect(MarketConfig.fromCountryCode('TZ'), MarketConfig.tanzania);
      expect(MarketConfig.fromCountryCode('UG'), isNull);
    });

    test('always labels displayed amounts with their currency', () {
      expect(MarketConfig.tanzania.formatAmount(25000), 'TZS 25,000');
      expect(MarketConfig.kenya.formatAmount(25000), 'KES 25,000');
    });
  });
}
