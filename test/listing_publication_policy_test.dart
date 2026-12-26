import 'package:flutter_test/flutter_test.dart';
import 'package:sokotena/listing_publication_policy.dart';

void main() {
  group('ListingPublicationPolicy', () {
    test('only the verified owner bypasses AI moderation', () {
      expect(ListingPublicationPolicy.ownerCanBypassAi('owner'), isTrue);
      expect(ListingPublicationPolicy.ownerCanBypassAi('seller'), isFalse);
      expect(ListingPublicationPolicy.ownerCanBypassAi('customer'), isFalse);
      expect(ListingPublicationPolicy.ownerCanBypassAi('admin'), isFalse);
    });

    test('owner media uses the public catalogue bucket while seller media is staged', () {
      expect(ListingPublicationPolicy.mediaBucketForRole('owner'), 'sokotena-products');
      expect(ListingPublicationPolicy.mediaBucketForRole('seller'), 'sokotena-product-staging');
      expect(ListingPublicationPolicy.mediaBucketForRole('customer'), 'sokotena-product-staging');
      expect(ListingPublicationPolicy.requiresPrivateStaging('owner'), isFalse);
      expect(ListingPublicationPolicy.requiresPrivateStaging('seller'), isTrue);
    });
  });
}
