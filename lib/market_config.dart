/// SokoLink is a Tanzania-only marketplace.
/// All listings, orders, and displayed prices use Tanzanian shillings (TZS).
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

  static const supportedMarkets = <MarketConfig>[tanzania];

  static MarketConfig? fromCountryCode(String code) {
    return code.trim().toUpperCase() == 'TZ' ? tanzania : null;
  }

  String formatAmount(int amount) {
    final digits = amount.toString().replaceAllMapped(
      RegExp(r'\B(?=(\d{3})+(?!\d))'),
      (match) => ',',
    );
    return '$currencyCode $digits';
  }
}
