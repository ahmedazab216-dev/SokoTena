# Global marketplace app benchmark — SokoLink (16 December 2026)

## Scope and method

Reviewed current official product/help pages and store listings for Amazon Shopping, eBay, Etsy, Vinted, OfferUp, AliExpress, Shopee and Jiji Tanzania. The purpose is to identify repeatable buyer/seller workflows that fit a Tanzania-first peer-to-peer used-goods marketplace, not to copy features that depend on escrow, large courier networks, or unsupported payment infrastructure.

## What strong marketplace apps do well

| Reference app | Observed pattern | SokoLink status | Tanzania-fit decision |
|---|---|---|---|
| Amazon Shopping | Saved lists, price-drop notifications, delivery updates, rich product inspection | Local saved items and recent-view history exist; saved items are device-local. Saved-search match notifications exist. No price-history/price-drop preference contract yet. | Add account-synced watchlist and opt-in price-drop alerts after reviewed DB work. Keep delivery updates tied to real seller/courier events. |
| eBay | Saved searches and seller/watch alerts, image search, real-time activity alerts, seller listing/order tools | Saved searches, image search, notifications, QR/share, seller inbox and analytics are present. | Add cloud watchlist, followed sellers and granular alert preferences. |
| Etsy | Recommendations use listing quality, images, price, location, recent activity and user engagement; curated visual discovery | SokoLink has related listings, AI search, visual search and top-listing analytics. | Improve ranking with transparent relevance signals; do not infer authenticity or condition from images. |
| Vinted | Favorites, seller reviews, make-an-offer, bundles, tracking and issue reporting | Saved products are local; seller ratings, offer chat, bundle-discount issue, buyer protection actions and issue reporting exist. | Cloud favorites and seller follow are high priority. Bundle discounts remain gated on trusted server-side checkout. Do not copy escrow/held-money/refund-transfer mechanics. |
| OfferUp | Local-first pickup, seller reputation, member tenure, ratings, followers/following, nearby discovery and in-app messaging | Local listings, seller ratings and local search exist; no cloud follow graph. | Strong fit: seller follows/new-listing alerts and clearer local pickup arrangements. OfferUp is US-only, so copy the workflow pattern, not its market assumptions. |
| AliExpress | Visual search, wish-list price-drop alerts, order tracking, buyer protection and product comparisons | Visual search and order updates exist; no cloud wish-list/price history. | Reuse visual discovery and opt-in price-drop ideas; do not copy coins/gamification or escrow-like payment handling. |
| Shopee | Seller vouchers, bundle deals, follower engagement, seller marketing tools and live shopping | Featured listings and bundle discounts are partially planned; no seller follower graph or live shopping. | Prioritize simple seller-defined bundles only after trusted checkout; defer live shopping and reward mechanics. |
| Jiji Tanzania | Fast listing, direct seller chat, premium promotion, unanswered-chat center, typing indicators, similar ads, social sharing | Listing creation, paid featured foundation, chat, unanswered-chat filters, similar listings and native sharing exist. | Continue local-language polish and reliable chat notifications. Add cloud watchlist and better saved-search controls before growth gimmicks. |

## Current SokoLink foundation verified against repository and live schema

- Listings support multiple photos and optional video; category-specific seller condition checks are disclosed as seller-reported.
- AI-assisted listing, natural-language search, smart price guidance, scam warnings and visual-search parsing are in the codebase; visual-search Edge Function production version 3 is deployed with JWT verification. Real signed-in/device validation is still pending.
- Product sharing uses the app deep link and QR. There is no verified public listing web route/domain yet.
- Saved products and recently viewed IDs are currently stored in local SharedPreferences, not synchronized to a user account.
- Saved searches are stored in public.saved_searches; the current live table has query_text, category, location, max_price_tzs, country_code, user_id, and created_at. A product publish/update trigger creates user_notifications for matching searches.
- The current saved-search trigger sends a general matching-listing notification on qualifying product inserts/updates; there are no dedicated opt-in price-drop settings or price-history records in the inspected schema.
- product_views supports seller-side view analytics, but its live SELECT policy is seller-only; it must not be reused as a buyer-visible browsing-history API.
- Seller ratings, rating summaries, staff-awarded verified badges, buyer-protection acknowledgements/cases and order receipt confirmation foundations exist.
- No favorites/watchlist table, followed-seller table, product price-history table, delivery event/proof table, or bundle-rules table appeared in the inspected live public schema.

## Recommended additions, ordered for Tanzania

### P0 — Account-synced watchlist and followed sellers
Create a user-owned saved_products relation (unique user/product) and seller_follows relation (unique follower/seller, reject self-follow). RLS must restrict rows to the owner. The app should migrate local saved IDs into the cloud after sign-in without losing local data. A followed seller feed can initially be a normal listing query; notifications should be opt-in and deduplicated.

### P0 — Explicit saved-search and price-drop preferences
Extend the saved-search contract with explicit notify_new_matches and notify_price_drops choices and, if desired, a minimum TZS price bound. Keep the existing maximum bound. Add a price-history ledger that records only genuine product price changes. Notify on a real decrease only when the user opted in and the new price still matches the saved search. Add deduplication/cooldown to prevent notification spam. Do not send a price-drop alert for an initial listing or unchanged price.

### P1 — Recently viewed and compare listings
Recently viewed history already exists locally but is not surfaced as a dedicated section in the Saved tab. Surface it now without inventing a server-side browsing history. Add side-by-side comparison for up to three listings using facts already present (price, category, location, condition, photos/video, seller rating where available). No DB change is required.

### P1 — Better review context
Keep verified-buyer ratings and staff verification distinct. Later consider optional post-purchase review photos only with moderation, safe storage policies and privacy controls. Do not imply reviews independently certify an item.

### P2 — Delivery event evidence (optional)
Support a buyer/seller-agreed timeline (arranged, ready, handed over, received, issue reported) with evidence uploaded by the parties only after access-control, retention and abuse handling are designed. Do not claim SokoLink is a courier or offers guaranteed tracking.

### P2 — Same-seller bundle discounts
Continue issue #70. Seller-defined rules, mixed-seller cart grouping and discount totals must be validated and persisted by the trusted checkout RPC under row locks. Never trust a client-calculated discount.

## Explicitly not recommended for the current Tanzania launch

- Escrow, holding or releasing customer money, stored wallet balance, COD, or automatic refunds without licensed partners and approved legal/payment operations.
- Nationwide prepaid courier labels or guaranteed real-time delivery tracking before courier agreements and reliable APIs exist.
- Live auctions, livestream shopping, gamified streaks/coins, aggressive flash-sale mechanics or AI authenticity claims before marketplace liquidity, moderation and operational support are mature.
- Public display of buyer identities, precise addresses, private phone numbers, or unverified seller response/transaction metrics.

## Database implementation contract (not applied to production)

The next database-backed work should be delivered as reviewed migrations with RLS and SQL tests:
1. saved_products and seller_follows (owner-only CRUD, FK integrity, self-follow prevention, unique constraints).
2. Saved-search alert preference fields and append-only product_price_history.
3. Narrow trigger/RPC notification logic with opt-in, product ownership exclusion, price-decrease detection, idempotency/deduplication and bounded notification volume.
4. SQL tests for cross-user access, duplicate saves/follows, seller self-follow, inactive listings, price increases/decreases, and mixed currencies/countries.

Production guardrail: this review used read-only queries on the live database. No DDL, migration, notification backfill, or production data change was executed. No staging database is available; do not apply these migrations to production until the migration can be reviewed and a safe test/rollback plan is approved.

## Sources

- Amazon Shopping app features: https://play.google.com/store/apps/details?id=com.amazon.mShop.android.shopping
- eBay app features: https://pages.ebay.com/mobile-app/
- eBay app help: https://www.ebay.com/help/buying/getting-started-ebay/using-ebay-app?id=4032
- Etsy search and recommendation disclosures: https://www.etsy.com/uk/legal/policy/search-advertisement-recommendation/899478564529
- Vinted buying basics: https://www.vinted.com/help/25
- Vinted how it works: https://www.vinted.com/how_it_works
- Vinted safety: https://www.vinted.com/safety
- OfferUp reputation and follower/following features: https://help.offerup.com/hc/en-us/articles/360032336491-About-your-reputation
- OfferUp local transaction model: https://help.offerup.com/hc/en-us/articles/360031989092-What-is-OfferUp
- AliExpress app features: https://play.google.com/store/apps/details?id=com.alibaba.aliexpresshd
- Shopee seller marketing and bundle tools: https://cdngarenanow-a.akamaihd.net/shopee/seller/seller_cms/beec7c8bc7f99d7ea759cb8cec6cc6c4/%5BMY%5D%20Seller%20Coins%20User%20Guide_%20Livestream.pdf
- Jiji Tanzania app listing and recent version history: https://apps.apple.com/tz/app/jiji-tanzania/id1037699627
- Jiji Tanzania Google Play listing: https://play.google.com/store/apps/details?id=com.olx.ssa