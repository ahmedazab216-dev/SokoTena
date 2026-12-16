import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/seller_account_page.dart';

void main() {
  group('sellerAccountText', () {
    test('provides dashboard copy in all supported languages', () {
      for (final language in ['en', 'sw', 'fr', 'ar']) {
        expect(sellerAccountText(language, 'sellerAccount'), isNotEmpty);
        expect(sellerAccountText(language, 'moneyNotice'), isNotEmpty);
        expect(sellerAccountText(language, 'receiptNotice'), isNotEmpty);
      }
    });

    test('falls back safely for unknown language and key', () {
      expect(sellerAccountText('xx', 'sellerAccount'), 'Seller account');
      expect(sellerAccountText('en', 'unknown_key'), 'unknown_key');
    });
  });
}
