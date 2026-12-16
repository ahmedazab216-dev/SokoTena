# Global marketplace feature gap audit — 16 December 2026

## Executive decision

SokoLink already has a stronger foundation than a basic classifieds app: email authentication, multi-photo/video listings, seller-reviewed AI listing assistance, smart/visual search, saved searches, in-app chat, seller inbox filters, seller analytics, ratings, safety reports, buyer-protection foundations, QR/deep-link sharing, recently viewed history and product comparison.

The next high-value additions are not generic gamification or live shopping. For a Tanzania-first used-goods marketplace, prioritize retention, seller productivity and transaction clarity.

## Fresh global signals reviewed

1. **Meta/Facebook Marketplace seller tooling (July 2026):** a dedicated seller workspace combines AI listing drafts from photos, suggested prices, bulk listing, unified buyer inbox, inventory management and performance insights. Meta reported 430 million Marketplace listings per month globally. Source: https://about.fb.com/news/2026/07/introducing-seller-app-facebook-marketplace/
2. **Meta Marketplace social discovery (November 2025):** shared collections, collaborative buying/chat, reactions/comments, more relevant personalized discovery and clearer shipped-order totals/status updates. Source: https://about.fb.com/news/2025/11/facebook-marketplace-gets-a-glow-up/
3. **Meta AI seller assistance (March 2026):** one-click AI listing drafts, suggested local prices, editable auto-replies, shipping workflow and profile activity summaries. Source: https://about.fb.com/news/2026/03/facebook-marketplace-new-meta-ai-tools-make-selling-faster-and-easier/
4. **Global second-hand demand (eBay 2026 Recommerce Report):** 47% of surveyed consumers buy second-hand monthly, compared with 35% in 2025. The report identifies listing accuracy, product condition, authenticity and buyer protection as trust drivers. Source: https://www.ebayinc.com/recommerce-report/
5. **Checkout and delivery friction (DHL 2026):** 67% of shoppers surveyed abandoned carts because of the delivery offering; shoppers value clear total costs, flexible delivery/returns and local payment convenience. Source: https://www.dhl.com/global-en/microsites/ec/ecommerce-insights/insights/reports/2026-ecommerce-trends-report.html

These figures describe the cited surveys and markets; they are not Tanzania-specific forecasts.

## Gap matrix

| Feature pattern | SokoLink status | Decision |
|---|---|---|
| AI-assisted listing draft from photos | Foundation already exists; real device/provider validation remains open | Improve after verifying current workflow; don't duplicate |
| Bulk listing / multi-item draft queue | Not implemented | P1 for SokoLink Business; begin with draft queue, preview and per-item validation |
| Unified seller inbox | Inbox and reply-state filters exist | Keep; improve thread context and response tools later |
| Seller inventory and performance insights | Inventory foundation and analytics exist | Keep; add lead workflow before paid plans |
| AI suggested replies | Not confirmed as a safe, editable in-app workflow | P2; draft-only, seller must review/send |
| Cloud watchlist and followed sellers | Not implemented; saved items are device-local | P0 |
| Real price history and opt-in price-drop alerts | Not implemented | P0 after reviewed database migration and deduplication tests |
| Shared collections / collaborative buying | Not implemented | P2; share listing groups first, collaborative chat later |
| Clear total cost and delivery status | Manual payment and seller/buyer-arranged delivery only | Improve disclosure; do not invent courier tracking or guaranteed delivery |
| Buyer wanted requests and seller offers | Contract/design exists; no live workflow | P1 after secure RLS/RPC and moderation |
| Local services and trade-in | Contracts/design only | Defer until used-goods marketplace is stable |
| Live shopping, auctions, coins/streaks | Not implemented | Defer; poor fit before liquidity and moderation scale |

## Recommended implementation sequence

### 1. P0 — Account-synced watchlist and seller follows
- Add owner-only cloud saved-products and seller-follow relations.
- Prevent self-follow and duplicate rows.
- Migrate device-local saved IDs after sign-in without deleting local data until cloud confirmation.
- Keep follow notifications opt-in, deduplicated and limited.
- Never expose a buyer's saved list publicly.

### 2. P0 — Real price history and alert preferences
- Record only genuine price changes, not initial listing inserts or unchanged updates.
- Add independent preferences for new matching listings and actual price decreases.
- Notify only when a decrease is real, the saved search still matches, the buyer opted in, and a deduplication key has not already fired.
- Scope price comparisons to TZS/Tanzania; do not compare unlike currencies or inactive listings.
- Do not label asking prices as completed-sale prices.

### 3. P1 — Seller bulk-draft workspace
- Allow a seller to prepare several independent listing drafts.
- Each item must have its own required photo, title, price, category and location validation.
- AI may suggest text/price, but seller reviews every field before publishing.
- Do not create bulk-publish privileges or bypass listing moderation.

### 4. P1 — Wanted Marketplace
- Reuse the existing secure contract.
- Buyer request visibility must not reveal private contact details or exact addresses.
- Only approved sellers can submit offers; enforce ownership, rate limits, expiry and moderation server-side.

### 5. P2 — Shared collections and draft replies
- Start with user-controlled collections of listing links and native sharing.
- Add collaborative buyer/seller chat only with participant consent and report/block controls.
- AI replies remain editable drafts; never auto-send.

## Hard safety and launch boundaries

- No COD, escrow, stored wallet, held funds, automatic refunds or unsupported courier guarantees.
- No new live Supabase schema/Auth/Storage change from this audit.
- No public launch claim for any roadmap item until its backend, RLS, automated tests and Android device behavior are verified.
- Production migration requires a reviewed migration, SQL/RLS tests and rollback plan; no staging database is currently available.
- Do not merge or build an APK from an unverified feature branch.

## Current immediate blockers that remain ahead of feature expansion

- **Account types:** implemented in draft PR #108 (five localized choices, registration and account settings); protected `profiles.account_type` migration remains unapplied to live Supabase and real-device switching/confirmation tests remain open.
- **Seller location:** all 31 Tanzania regions and council suggestions are integrated into PR #105. An in-app Google Maps tap-to-pin/current-GPS picker is now implemented, with a draft owner-only `seller_private_locations` table migration. The migration has not been applied; Android Google Maps API key secret is not yet confirmed; physical GPS/permission tests remain open.
- Verify seller approval persistence, email login and password recovery on a real Android device.
- Resolve the pending live-schema gap for buyer-protection and cancellation/return workflows through separately reviewed deployment approval.
- Complete media upload, notification delivery, Smart Search and four-language/RTL device checks.
- Latest location-autocomplete validation run #170 passed. Validation for the subsequent Maps/geolocator integration is pending; no APK/AAB build, live schema change or merge has occurred.



## Latest-head validation checkpoint — 16 December 2026, 16:46 EAT

- PR #105 current head: `5807f7ddade2091047ed6ed0857889028e51af75`.
- Flutter validation run #183 (`49732719011`) completed successfully on that exact head: dependency resolution, Dart/Flutter analysis and all automated tests passed.
- The latest commit also refreshes dependent region/council autocomplete suggestions immediately when the seller changes the typed value or region.
- Source review confirms the in-app map picker supports map tap and current GPS, with English/Swahili/French/Arabic guidance. It returns a coordinate to the seller profile; production persistence still depends on the unapplied owner-only migration `202612170016_seller_private_location_pin.sql`.
- The Android release workflow requires `GOOGLE_MAPS_API_KEY` and all four persistent signing secrets. Their configured presence has not been verified, and no APK/AAB build was started.
- Cancellation/return actions are wired in the order details UI, but their RPCs and return-request table remain dependent on the unapplied draft migration `202612170012_buyer_order_cancellation_and_returns.sql`.
- No merge, live Supabase schema/Auth/Storage change, or public release occurred. CI success is automated code validation, not physical Android/device or production-backend acceptance.
