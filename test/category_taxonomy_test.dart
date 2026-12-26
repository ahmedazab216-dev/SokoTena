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
        'Sports cars', 'Classic cars', 'Electric vehicles',
      ]));
    });

    test('includes commercial kitchen and popcorn machine categories', () {
      expect(MarketplaceCategoryTaxonomy.subcategories['Commercial Equipment & Tools'],
          contains('Restaurant & Catering Equipment'));
      expect(MarketplaceCategoryTaxonomy.subcategories['Restaurant & Catering Equipment'],
          contains('Commercial Kitchen Equipment'));
      expect(MarketplaceCategoryTaxonomy.subcategories['Commercial Kitchen Equipment'],
          containsAll(['Popcorn Machines', 'Commercial Bakery Ovens',
            'Industrial Mixers', 'Commercial Deep Fryers']));
    });

    test('separates commercial equipment from household kitchen appliances', () {
      expect(MarketplaceCategoryTaxonomy.subcategories['Home, Furniture & Appliances'],
          contains('Home Appliances'));
      expect(MarketplaceCategoryTaxonomy.subcategories['Commercial Kitchen Equipment'],
          isNot(contains('Home Appliances')));
    });

    test('maps commercial kitchen labels to the database category slugs', () {
      expect(MarketplaceCategoryTaxonomy.slugFor('Commercial Kitchen Equipment'),
          'commercial-kitchen-equipment');
      expect(MarketplaceCategoryTaxonomy.slugFor('Popcorn Machines'),
          'popcorn-machines');
      expect(MarketplaceCategoryTaxonomy.slugFor('Commercial Bakery Ovens'),
          'commercial-bakery-ovens');
    });

    test('normalizes static labels and database subcategory slugs consistently', () {
      expect(MarketplaceCategoryTaxonomy.slugFor('Cars'), 'cars');
      expect(MarketplaceCategoryTaxonomy.slugFor('Motorcycles & Scooters'), 'motorcycles');
      expect(MarketplaceCategoryTaxonomy.slugFor('Houses for sale'), 'houses-for-sale');
      expect(MarketplaceCategoryTaxonomy.slugFor('  Land & plots for rent  '), 'land-for-rent');
      expect(MarketplaceCategoryTaxonomy.slugFor('Land & plots for sale'), 'land-for-sale');
      expect(MarketplaceCategoryTaxonomy.slugFor('Vehicle parts & accessories'), 'vehicle-parts');
      expect(MarketplaceCategoryTaxonomy.slugFor('Construction & heavy machinery'), 'heavy-machinery');
    });

    test('keeps property brand suggestions safe when no fixed brand list exists', () {
      expect(MarketplaceCategoryTaxonomy.brands['Real Estate'], isEmpty);
    });

    test('offers Jiji Tanzania home appliance and kitchen appliance subcategories', () {
      expect(MarketplaceCategoryTaxonomy.subcategories['Home appliances'], containsAll([
        'Fans', 'Standing fans', 'Ceiling fans', 'Portable fans', 'Washing machines',
        'Air conditioners', 'Vacuum cleaners', 'Irons',
      ]));
      expect(MarketplaceCategoryTaxonomy.subcategories['Kitchen appliances'], containsAll([
        'Blenders', 'Popcorn makers', 'Microwaves', 'Kettles', 'Food processors',
      ]));
    });

    test('brand suggestions are case-insensitive and category-aware', () {
      expect(MarketplaceCategoryTaxonomy.brandsFor('Home appliances'), contains('Hisense'));
      expect(MarketplaceCategoryTaxonomy.brandsFor('home appliances'), contains('Samsung'));
      expect(MarketplaceCategoryTaxonomy.brandsFor('Kitchen Appliances'), contains('Kenwood'));
      expect(MarketplaceCategoryTaxonomy.brandsFor('kitchen appliances'), contains('Sokany'));
    });

    test('routes common product words to the correct Tanzania category', () {
      expect(MarketplaceCategoryTaxonomy.suggestedCategoryPathForTitle('Fan'), ['home-appliances', 'fans']);
      expect(MarketplaceCategoryTaxonomy.suggestedCategoryPathForTitle('Blender'), ['kitchen-appliances', 'blenders']);
      expect(MarketplaceCategoryTaxonomy.suggestedCategoryPathForTitle('Toyota Van'), ['vehicles', 'vans-buses-trucks']);
      expect(MarketplaceCategoryTaxonomy.suggestedCategoryPathForTitle('Popcorn machine'), ['kitchen-appliances', 'popcorn-makers']);
    });

    test('includes Jiji-style jobs, CV and leisure top-level categories', () {
      expect(MarketplaceCategoryTaxonomy.topLevelCategories, containsAll([
        'Jobs', 'Seeking Work & CVs', 'Leisure & Activities',
        'Vehicles', 'Property', 'Phones & tablets', 'Electronics',
        'Home appliances', 'Fashion & clothing', 'Health & beauty',
      ]));
      expect(MarketplaceCategoryTaxonomy.subcategories['Jobs'], containsAll([
        'Full-time jobs', 'Part-time jobs', 'Internships', 'Remote jobs',
        'Drivers & transport', 'IT & software',
      ]));
      expect(MarketplaceCategoryTaxonomy.subcategories['Seeking Work & CVs'],
          contains('CVs & resumes'));
      expect(MarketplaceCategoryTaxonomy.subcategories['Leisure & Activities'],
          containsAll(['Musical instruments', 'Camping & hiking', 'Arts & crafts']));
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
