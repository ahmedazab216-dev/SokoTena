import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/market_config.dart';

void main() {
  group('MarketConfig', () {
    test('supports Tanzania and TZS only', () {
      expect(MarketConfig.tanzania.countryCode, 'TZ');
      expect(MarketConfig.tanzania.currencyCode, 'TZS');
      expect(MarketConfig.supportedMarkets, [MarketConfig.tanzania]);
    });

    test('resolves only Tanzania case-insensitively', () {
      expect(MarketConfig.fromCountryCode('tz'), MarketConfig.tanzania);
      expect(MarketConfig.fromCountryCode('TZ'), MarketConfig.tanzania);
      expect(MarketConfig.fromCountryCode('KE'), isNull);
      expect(MarketConfig.fromCountryCode('UG'), isNull);
    });

    test('formats prices in Tanzanian shillings', () {
      expect(MarketConfig.tanzania.formatAmount(25000), 'TZS 25,000');
    });
  });
}
