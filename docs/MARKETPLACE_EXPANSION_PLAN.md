# SokoLink marketplace expansion — implementation plan

This plan tracks the approved marketplace improvements for Tanzania. It describes implementation status, not a production release or a claim that every feature has passed real-device testing.

## Implemented in `main`

1. **Condition grading:** listing creation offers New, Like new, Excellent, Good, Fair, and Needs repair. Category-specific inspection prompts are localized, and seller-selected checks are disclosed as seller-reported, not independently verified (PR #73).
2. **Seller trust profile:** public seller name/business details, seller ratings, rating count, and staff-awarded verified badge are displayed. Account age, completed-order totals on public profiles, and response metrics remain pending a reviewed privacy-safe data contract.
3. **Social sharing and QR:** product sharing uses the native share sheet, app deep link, and product photo when available. Listing QR codes encode the app deep link and clearly disclose that it is not a public web page (PR #73; localization in PR #74/#75). A verified public web fallback and branded share image remain pending.
4. **Saved searches and alerts:** saved-search UI, save action, and existing database matching/notification foundations are present. Explicit new-match and price-drop preferences remain pending confirmation of the deployed schema and notification contract.
5. **Unanswered chat center:** seller inbox groups conversations and provides All / Needs my reply / Waiting for buyer filters based on the latest message. It does not claim read receipts or unread state (PR #73; localization in PR #74).
6. **Visual search:** app-side photo selection, consent, validation and authenticated visual-search parsing are in `main` (PR #73). The `sokolink-marketplace-ai` Edge Function was separately deployed to production as version 3 with `verify_jwt=true`; signed-in end-to-end behavior and real-device photo selection still require final validation.
7. **Delivery evidence:** no carrier integration or proof-of-delivery workflow is active. A future optional buyer/seller-agreed delivery record must not imply SokoLink operates or guarantees delivery.
8. **Same-seller bundle discounts:** tracked in [issue #70](https://github.com/ahmedazab216-dev/SokoTena/issues/70). Discounts must be calculated and persisted in a trusted server-side checkout RPC; client totals must never be trusted.
9. **Seller analytics:** dashboard shows recorded views, received messages, active listings, completed item quantities, featured-listing views and top listings. Paid promotion ROI is not available until payment/ad-spend tracking is implemented.

10. **Global marketplace benchmark:** reviewed Amazon, eBay, Etsy, Vinted and Jiji Tanzania; findings and Tanzania-fit priorities are recorded in [GLOBAL_MARKETPLACE_BENCHMARK_2026-12-16.md](GLOBAL_MARKETPLACE_BENCHMARK_2026-12-16.md). Recently viewed history was already stored locally; PR in progress surfaces it in the Saved tab.
11. **Cloud watchlist and price-drop alerts:** not yet implemented. Current saved products are device-local; cloud saved-products, seller follows, alert preferences and price history are tracked in [issue #80](https://github.com/ahmedazab216-dev/SokoTena/issues/80).

## Remaining delivery sequence

### Low-risk app and presentation work
- Complete the public web fallback and branded share image only after a real public listing URL/domain and hosting route are established.
- Continue language review for English, Kiswahili, French and Arabic/RTL.
- Keep QR scanning, native sharing, visual-search photo picker, and listing media upload on the consolidated real-device validation checklist.

### Data-backed trust and discovery
- Add public seller account age and completed-order metrics only through a reviewed privacy-safe database contract.
- Confirm deployed saved-search schema before adding alert preferences for new matches and price drops.
- Validate visual search end-to-end with an authenticated account; the production Edge Function is deployed but has not yet been verified with a real user JWT in this workflow.

### Transaction and delivery workflows
- Secure same-seller bundle discounts (issue #70) with server-side calculation, row locking, idempotency and SQL tests.
- Design optional delivery evidence timeline for buyer/seller-arranged delivery, with reviewed schema/storage policies and clear non-courier disclaimers.

## Safety and release constraints

- No cash on delivery, SMS/Twilio authentication, wallet, escrow, or SokoLink-held funds.
- No automatic payment confirmation without an authorized provider integration.
- Delivery remains buyer/seller arranged unless a real courier integration is later approved.
- Never label a seller verified unless staff completed the verification process.
- Never expose buyer/viewer identities in analytics.
- No live Supabase migration or schema change is included. Production DB changes require separate review and explicit approval; do not assume a staging environment exists.
- No APK/AAB build or release is included.
- Android real-device checks remain pending until the consolidated final review; CI success is not a substitute for device validation.
