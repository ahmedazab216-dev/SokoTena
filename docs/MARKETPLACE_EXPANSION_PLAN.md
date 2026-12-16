# SokoLink marketplace expansion — implementation plan

This plan tracks approved improvements for a Tanzania-first C2C marketplace. Status means merged source code or documented scope, not a claim of production readiness or successful Android-device validation.

## Implemented in `main`

1. **Condition grading:** category-specific seller inspection prompts, with seller-reported/not independently verified disclosure (PR #73).
2. **Seller trust context:** seller profile, ratings and staff-awarded verification badge. Shop-profile creation month/year is shown as shop tenure, not account age. Public completed-order totals and response metrics remain gated on a privacy-safe data contract (PR #77).
3. **Sharing and QR:** native share, app deep link and QR code; there is no verified public web listing route/domain yet (PR #73–75).
4. **Saved searches:** existing saved-search and matching-notification foundation. Explicit price-drop preferences and price history remain pending reviewed database work.
5. **Seller inbox:** All / Needs my reply / Waiting for buyer filters (PR #73–74).
6. **Visual search:** app-side image picker/consent and parsing handler; production `sokolink-marketplace-ai` Edge Function v3 is deployed with JWT verification. Signed-in end-to-end and device tests remain pending.
7. **Seller analytics:** recorded views, received messages and top listings; no unsupported paid-ad ROI claim.
8. **Seller account and buyer protection actions:** order records, receipt confirmation and issue reporting foundations (PR #67); not a wallet, escrow or payment guarantee.
9. **Recently viewed:** surfaced in Saved tab using device-local history (PR #81).
10. **Listing comparison:** compare two or three listings using existing seller-supplied facts; condition/authenticity are not independently verified (PR #82).
11. **AI marketplace tools:** AI-assisted listing, smart search/price guidance and scam warnings (PR #71).
12. **Media upload:** at least one listing photo, up to ten photos, optional video, retry handling and file-size checks (PR #66).
13. **Account type selector foundation:** five distinct account intents with EN/SW/FR/AR labels and Arabic RTL; selector does not grant seller authorization (PR #92, merged via PR #95). Registration/settings wiring and persistence are still pending.
14. **SokoLink Business inventory foundation:** seller dashboard reads the signed-in seller's own listings, shows active/paused/featured counts and filters inventory (PR #93). Read-only inventory visibility; bulk publishing, lead management and subscriptions are not active.
15. **Seller account localization:** seller dashboard, financial-record disclosures, order metrics, reward-point labels, protection-case entry and featured status are localized in EN/SW/FR/AR (PR #100).
16. **Seller analytics date ranges:** 7/30/90-day and all-time engagement filters, using recorded view/message timestamps; active listing counts remain current and completed sales remain lifetime totals (PR #97).
17. **Final Android validation checklist:** consolidated release-gate checklist for startup, auth, listings/media, discovery, QR/share, visual search, seller tools, analytics, checkout, buyer protection, AI, languages and accessibility (PR #101). Checklist items remain unpassed until actually tested.
18. **Local Services and Trade-In contracts:** documented separate provider/request/quote and approved-merchant/device-offer workflows, including privacy, RLS, moderation and no-wallet safeguards. Design only; no backend or user-facing workflows are enabled.
19. **Business Advertising contract:** documented sponsored campaign approvals, TZS budgets/caps, labels, frequency limits and aggregate reporting. Design only; no ad delivery or billing is enabled.

## Approved expansion backlog

### Discovery and retention
- **Cloud watchlist, seller follows and opt-in price-drop alerts:** issue [#80](https://github.com/ahmedazab216-dev/SokoTena/issues/80). Requires owner-only RLS, seller self-follow prevention, append-only price history, genuine price-change detection, opt-in and deduplicated notifications.
- **Public web fallback and branded share image:** wait until a real public listing URL/domain and hosting route exist.
- **Saved-search alert controls:** distinguish new-match alerts from real price decreases; never alert on initial listing or unchanged price.

### Revenue and merchant growth
- **Wanted Marketplace:** issue [#83](https://github.com/ahmedazab216-dev/SokoTena/issues/83); secure data/RLS/RPC contract documented in PR #94. Buyer request UI, seller offers and database implementation remain pending. Buyer posting stays free; test seller lead credits/subscription only after qualified-lead measurement.
- **SokoLink Business:** issue [#84](https://github.com/ahmedazab216-dev/SokoTena/issues/84). Inventory visibility foundation is merged (PR #93); leads, bulk listing and deeper analytics remain pending. Proposed 5,000 / 15,000 / 35,000 TZS monthly tiers are hypotheses only, not live prices or active charges. Keep first five listings free.
- **Local Services:** issue [#85](https://github.com/ahmedazab216-dev/SokoTena/issues/85); secure provider/request/quote contract documented. UI and backend remain pending.
- **Trade-In:** issue [#86](https://github.com/ahmedazab216-dev/SokoTena/issues/86); secure phone/tablet request and approved-merchant offer contract documented. UI, backend and partner pilot remain pending.
- **Price Radar:** issue [#87](https://github.com/ahmedazab216-dev/SokoTena/issues/87). A read-only production check found only 17 active TZ listings across six category labels; largest group has 8 listings in one location. This is insufficient for reliable price ranges. Normalize categories and wait for at least 20 active listings per category/location segment; label all values as asking prices, never confirmed sale prices.
- **Local business advertising:** issue [#88](https://github.com/ahmedazab216-dev/SokoTena/issues/88); campaign security/monetization contract merged in PR #98. Sponsored placements, payment and billing are not active.
- **Same-seller bundle discounts:** issue [#70](https://github.com/ahmedazab216-dev/SokoTena/issues/70). Trusted checkout RPC must calculate and persist discounts server-side under locks; never trust client totals.

## Implementation order

1. Extend SokoLink Business inventory with seller lead inbox and bulk-listing preparation without charging or claiming unbuilt billing.
2. Build Wanted Marketplace data contract and UI together, with moderation, ownership RLS, offer lifecycle and anti-spam controls.
3. Add Local Services and Trade-In only after clear separation from used-goods checkout and privacy controls.
4. Build Price Radar only after reliable data volume and transparent sample thresholds are available.
5. Add monetization after provider-backed billing, reconciliation, receipts, refunds/disputes policy and server-side entitlements are ready.
6. Return to cloud watchlist, seller follows, price-drop alerts and secure bundle discounts when migration tooling and a safe test/rollback plan are available.

## Monetization principles

- Keep buyer browsing and Wanted request creation free to encourage liquidity.
- Preserve the first five free product listings.
- Prioritize seller subscriptions, qualified lead credits and clearly labelled sponsored placements as revenue hypotheses.
- Validate willingness to pay with Tanzanian sellers before publishing or charging the proposed plan prices.
- Never charge for an unqualified or fabricated lead; measure delivery, buyer response and seller outcomes.
- Do not claim completed sales unless a reliable confirmation source exists.

## Safety, database and release constraints

- No COD, SMS/Twilio authentication, wallet, escrow, or SokoLink-held customer funds.
- No automatic payment confirmation without an authorized provider integration.
- Delivery remains buyer/seller arranged unless a real courier integration is approved.
- Never label a seller verified unless staff completed the verification process.
- Never expose buyer identities, private phone numbers or precise addresses in analytics or public profiles.
- No live Supabase migration, schema change or production data change is included. Review migrations, RLS, SQL tests and rollback strategy first; separate explicit approval is required before applying to production.
- No APK/AAB build or release is included. These require separate explicit approval.
- Android device checks, live email delivery, visual-search JWT end-to-end, media upload and QR/native sharing checks remain on the consolidated final validation list. CI success is not a substitute for device validation.
