import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/tanzania_location_data.dart';

void main() {
  group('Tanzania seller location suggestions', () {
    test('covers all 31 Tanzania regions', () {
      expect(tanzaniaSellerRegions, hasLength(31));
      expect(tanzaniaCouncilsByRegion, hasLength(31));
      expect(tanzaniaCouncilsByRegion.keys.toSet(), tanzaniaSellerRegions.toSet());
      expect(tanzaniaCouncilsByRegion.values.every((items) => items.isNotEmpty), isTrue);
    });

    test('offers region-specific councils and preserves Dar neighbourhood search', () {
      expect(tanzaniaCouncilsByRegion['Dar es Salaam'], contains('Kinondoni'));
      expect(tanzaniaCouncilsByRegion['Dar es Salaam'], contains('Ubungo'));
      expect(tanzaniaCouncilsByRegion['Tanga'], contains('Bumbuli'));
      expect(tanzaniaCouncilsByRegion['Mwanza'], contains('Buchosa'));
      expect(tanzaniaCouncilsByRegion['Kaskazini Pemba'], contains('Micheweni'));
      expect(tanzaniaCouncilsByRegion['Kusini Pemba'], contains('Mkoani'));
      expect(normalizeTanzaniaSellerRegion('Zanzibar North'), 'Kaskazini Unguja');
      expect(normalizeTanzaniaSellerRegion('Zanzibar South'), 'Kusini Unguja');
      expect(normalizeTanzaniaSellerRegion('Zanzibar West'), 'Mjini Magharibi');
      expect(normalizeTanzaniaSellerRegion('Pemba North'), 'Kaskazini Pemba');
      expect(normalizeTanzaniaSellerRegion('Pemba South'), 'Kusini Pemba');
    });

    test('does not include Kenya as a seller region or council', () {
      expect(tanzaniaCouncilsByRegion.keys, isNot(contains('Kenya')));
      expect(
        tanzaniaCouncilsByRegion.values.expand((items) => items),
        isNot(contains('Nairobi')),
      );
    });
  });
}
