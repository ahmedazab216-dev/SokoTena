# SokoLink marketplace expansion — implementation plan

This plan covers the ten approved marketplace improvements for Tanzania. Work is kept on a feature branch and is not a production release.

## Existing foundations verified in `main`

1. **Condition grading:** listing creation already offers New, Like new, Excellent, Good, Fair, and Needs repair. Next improvement: category-specific inspection prompts and clearer condition evidence on listing cards/details.
2. **Seller trust profile:** public seller name/business details, seller ratings, rating count, and staff-awarded verified badge are already displayed. Next improvement: add trustworthy platform-derived account age, completed-order history, and response metrics only where source data is reliable.
3. **Social sharing:** product sharing already uses the native share sheet and includes a product deep link and photo when available. Next improvement: make links reliably open the product from outside the app and add a branded share image.
4. **Saved searches and alerts:** saved-search UI, save action, and database matching/notification migrations already exist. Next improvement: add explicit alert preferences and price-drop/new-match controls after confirming the deployed schema.
5. **Unanswered chat center:** a seller inbox exists and groups conversations by product and conversation partner. Next improvement: unread/unanswered/waiting filters, last-message timestamps, and quick-reply entry points, without inventing read receipts.
6. **Visual search:** not implemented. Add opt-in image-based similar-listing discovery, with clear photo-upload disclosure, size/type limits, and a text-search fallback.
7. **Delivery evidence:** checkout already distinguishes buyer pickup from delivery-address selection, but there is no carrier integration or proof-of-delivery workflow. Add an optional buyer/seller-agreed delivery record and evidence timeline; do not imply SokoLink operates or guarantees delivery.
8. **Same-seller bundle discounts:** tracked in [issue #70](https://github.com/ahmedazab216-dev/SokoTena/issues/70). Must calculate and persist discounts in a trusted server-side checkout RPC; never trust client totals.
9. **Listing QR codes:** not implemented. Add a QR code that resolves to a shareable listing link, with a print/share action.
10. **Seller analytics:** a dashboard already shows views, messages, active listings, sold item count, and featured-listing views. Next improvement: top listings, saved/favourite counts, and date ranges only where reliable source data exists.

## Delivery sequence

### Phase A — low-risk app-only improvements
- Improve condition prompts and display.
- Improve share payload and listing QR code.
- Improve seller inbox grouping and unanswered conversation filters.
- Extend seller analytics using existing data only.

### Phase B — data-backed trust and discovery
- Add seller trust metrics using verified platform records only.
- Improve saved-search alert controls after checking the live schema.
- Add visual search using authenticated requests and privacy disclosure.

### Phase C — database-backed transaction workflows
- Secure same-seller bundle discounts (issue #70).
- Optional delivery evidence timeline and buyer/seller confirmation.
- Add reviewed migrations, RLS policies, RPCs, and tests.

## Safety and release constraints

- No cash on delivery, SMS/Twilio authentication, wallet, escrow, or SokoLink-held funds.
- No automatic payment confirmation without an authorized provider integration.
- Delivery is buyer/seller arranged unless a real courier integration is later approved.
- Never label a seller verified unless staff completed the verification process.
- Never expose buyer/viewer identities in analytics.
- No live Supabase migration or schema change is included in this planning commit. Production DB changes require a separate review and explicit approval.
- No APK/AAB build or release is included.