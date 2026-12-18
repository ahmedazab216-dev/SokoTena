import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/price_guidance_math.dart';

void main() {
  group('PriceGuidanceStats', () {
    test('requires a minimum of five comparable samples', () {
      expect(PriceGuidanceStats.fromPrices([100, 110, 120, 130]), isNull);
    });

    test('uses median and trims an extreme asking-price outlier', () {
      final stats = PriceGuidanceStats.fromPrices([100000, 105000, 110000, 115000, 120000, 9000000]);
      expect(stats, isNotNull);
      expect(stats!.median, 110000);
      expect(stats.high, 120000);
      expect(stats.sampleCount, 5);
    });

    test('ignores invalid and non-positive prices', () {
      expect(PriceGuidanceStats.fromPrices([0, -10, 100, 110, 120, 130]), isNull);
    });
  });
}
