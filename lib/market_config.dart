/// Country and currency metadata for the planned multi-market rollout.
///
/// This is deliberately not wired into listings or checkout yet. The live
/// database remains TZS-only until a reviewed Supabase migration is approved.
class MarketConfig {
  final String countryCode;
  final String countryName;
  final String currencyCode;
  final String currencyName;
  final String defaultLanguage;

  const MarketConfig({
    required this.countryCode,
    required this.countryName,
    required this.currencyCode,
    required this.currencyName,
    required this.defaultLanguage,
  });

  static const tanzania = MarketConfig(
    countryCode: 'TZ',
    countryName: 'Tanzania',
    currencyCode: 'TZS',
    currencyName: 'Tanzanian shilling',
    defaultLanguage: 'sw',
  );

  static const kenya = MarketConfig(
    countryCode: 'KE',
    countryName: 'Kenya',
    currencyCode: 'KES',
    currencyName: 'Kenyan shilling',
    defaultLanguage: 'sw',
  );

  static const supportedMarkets = <MarketConfig>[tanzania, kenya];

  static MarketConfig? fromCountryCode(String code) {
    for (final market in supportedMarkets) {
      if (market.countryCode == code.trim().toUpperCase()) return market;
    }
    return null;
  }

  String formatAmount(int amount) {
    final digits = amount.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );
    return '$currencyCode $digits';
  }
}
