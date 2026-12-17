import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/category_taxonomy.dart';

void main() {
  group('MarketplaceCategoryTaxonomy', () {
    test('uses database-compatible keys for vehicle manufacturer and fuel', () {
      expect(MarketplaceCategoryTaxonomy.brandAttributeKeyFor('Vehicles'), 'make');
      expect(MarketplaceCategoryTaxonomy.brandAttributeKeyFor('Phones & tablets'), 'brand');
      expect(MarketplaceCategoryTaxonomy.vehicleFuelAttributeKey, 'fuel');
    });

    test('provides a separate Real Estate category with selectable subcategories', () {
      expect(MarketplaceCategoryTaxonomy.subcategories['Real Estate'], containsAll([
        'Apartments', 'Houses', 'Land', 'Shops', 'Offices',
      ]));
    });

    test('keeps property brand suggestions safe when no fixed brand list exists', () {
      expect(MarketplaceCategoryTaxonomy.brands['Real Estate'], isEmpty);
    });

    test('includes common Tanzania vehicle makes and models', () {
      expect(MarketplaceCategoryTaxonomy.vehicleMakes, contains('Toyota'));
      expect(MarketplaceCategoryTaxonomy.suggestionsFor('Vehicles', 'Toyota'), contains('Passo'));
    });

    test('allows free-text model entry when a model is not in the suggestions', () {
      expect(MarketplaceCategoryTaxonomy.suggestionsFor('Vehicles', 'An unlisted make'), isEmpty);
    });
  });
}
