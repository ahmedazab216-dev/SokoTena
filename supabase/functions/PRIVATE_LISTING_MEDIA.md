# SokoLink private listing media rollout

The private staging flow is deployed to Supabase.

- Edge Function: `sokolink-listing-media` initializes the private `sokotena-product-staging` bucket through the Storage API for an authenticated seller.
- Migration: `20261223000200_private_listing_media_storage.sql` restricts staging uploads, reads, and deletes to the seller's own user-ID folder.
- Moderation: `sokolink-marketplace-ai` reviews staging images through short-lived signed URLs, then copies approved media to the existing public `sokotena-products` bucket and removes the staging copy.
- Existing public listing media remains supported during rollout; the public bucket and existing published assets are unchanged.

The staging bucket is created lazily on the first authenticated listing-media preparation request. No paid Auth feature or plan upgrade is required.
