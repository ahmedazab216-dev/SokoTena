import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/category_taxonomy.dart';

void main() {
  group('MarketplaceCategoryTaxonomy', () {
    test('uses database-compatible keys for vehicle manufacturer and fuel', () {
      expect(MarketplaceCategoryTaxonomy.brandAttributeKeyFor('Vehicles'), 'make');
      expect(MarketplaceCategoryTaxonomy.brandAttributeKeyFor('Motorcycles & Scooters'), 'make');
      expect(MarketplaceCategoryTaxonomy.brandAttributeKeyFor('Phones & tablets'), 'brand');
      expect(MarketplaceCategoryTaxonomy.vehicleFuelAttributeKey, 'fuel');
    });

    test('provides a separate Real Estate category with selectable subcategories', () {
      expect(MarketplaceCategoryTaxonomy.subcategories['Real Estate'], containsAll([
        'Houses for sale', 'Houses for rent', 'Apartments for sale',
        'Land & plots for sale', 'Commercial property for rent',
        'Short stays & holiday rentals',
      ]));
      expect(MarketplaceCategoryTaxonomy.subcategories['Vehicles'], containsAll([
        'Cars', 'Luxury cars', 'SUVs', 'Sedans', 'Pickup trucks',
        'Buses & microbuses', 'Trucks & trailers', 'Motorcycles & scooters',
        'Construction & heavy machinery', 'Vehicle parts & accessories',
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
