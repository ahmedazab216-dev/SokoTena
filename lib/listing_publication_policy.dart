/// Small, testable policy decisions for listing publication.
class ListingPublicationPolicy {
  const ListingPublicationPolicy._();

  static bool ownerCanBypassAi(String role) => role.trim().toLowerCase() == 'owner';

  static bool requiresPrivateStaging(String role) =>
      !ownerCanBypassAi(role);

  static String mediaBucketForRole(String role) =>
      ownerCanBypassAi(role) ? 'sokotena-products' : 'sokotena-product-staging';
}
