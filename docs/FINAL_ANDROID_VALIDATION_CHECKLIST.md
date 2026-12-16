# SokoLink final Android validation checklist

Purpose: one consolidated manual/device pass after the current implementation work. This is a checklist, not a claim that any item has passed. CI analyzer/tests do not replace real Android, live-auth or live-backend validation.

## A. Install and startup
- [ ] Install the currently approved test APK on a clean Android device.
- [ ] Confirm app launches without crash and the SokoLink coin intro appears on every launch as specified.
- [ ] Confirm home navigation, back behavior, loading/error states and refresh behavior.
- [ ] Confirm Tanzania branding, TZS currency formatting and no KES labels.

## B. Authentication and account types
- [ ] Register with email/password; verify email delivery and callback deep link.
- [ ] Sign in with email/password; sign out and sign back in.
- [ ] Request password reset and complete the reset link.
- [ ] Confirm phone OTP/Twilio is not required or invoked.
- [ ] Review the five account-intent options: Individual, Individual Seller, Shop/Business, Wholesale Buyer and Wholesale Seller.
- [ ] Confirm choosing seller/shop/wholesale intent does not grant seller, staff or admin permissions.
- [ ] Verify existing listings, orders, chats and reviews remain attached to the same user when account switching is eventually enabled.

## C. Listing creation and media
- [ ] Confirm listing cannot be published without at least one photo.
- [ ] Upload 1 photo, then up to 10 photos; inspect ordering, previews and remove/retry behavior.
- [ ] Test allowed image formats and the 15 MiB per-file limit.
- [ ] Upload an optional video up to 60 seconds; test an over-limit video rejection.
- [ ] Simulate network interruption and verify retry behavior without duplicate objects.
- [ ] Save a draft, close/reopen the app, and confirm text and selected local media references recover.
- [ ] Confirm condition checklist and seller-reported/not independently verified disclosure.

## D. Buyer discovery and sharing
- [ ] Search by text/category/location and apply maximum TZS budget.
- [ ] Save a search and confirm currently supported filters persist.
- [ ] Review Saved and recently viewed behavior on the same device.
- [ ] Compare up to three products and verify seller-reported facts are labelled correctly.
- [ ] Open listing QR, scan it from another device and confirm the app deep link opens the correct listing.
- [ ] Share a listing through Android native share sheet and verify destination content.
- [ ] Test visual search using an authenticated session, allowed image format and size; confirm graceful text-search fallback.
- [ ] Verify Arabic RTL and EN/SW/FR localization on these screens.

## E. Messaging and seller tools
- [ ] Start a buyer/seller product chat and send/receive messages.
- [ ] Confirm seller inbox All / Needs my reply / Waiting for buyer filters reflect the latest message direction.
- [ ] Confirm no false read receipts or unsupported response-rate claims.
- [ ] Open Seller account and confirm only the signed-in seller's inventory and records appear.
- [ ] Verify active/paused/featured inventory counts and filters.
- [ ] Verify pending order value, recorded completed sales, points and protection-case availability disclosures.
- [ ] Open seller analytics and test 7/30/90-day/all-time filters; views/messages are period-based, active listings current and completed sales lifetime.
- [ ] Confirm EN/SW/FR/AR copy and Arabic RTL in seller tools.

## F. Checkout and buyer protection
- [ ] Confirm COD is absent.
- [ ] Test only configured manual payment options and transaction-reference validation.
- [ ] Verify order totals are server-authoritative and seller cannot buy their own listing.
- [ ] Confirm payment reference is not represented as proof of bank/mobile-money settlement.
- [ ] Review outside-payment warning and acknowledgment.
- [ ] Confirm buyer receipt confirmation updates the order record only.
- [ ] Submit a protection report and verify participant/staff visibility and status workflow.
- [ ] Confirm no wallet, escrow, held funds, automatic refunds or payment guarantees are implied.

## G. AI and backend integrations
- [ ] Verify signed-in JWT request to `sokolink-marketplace-ai` v3 visual-search handler.
- [ ] Verify OpenAI secret is present and valid without exposing its value.
- [ ] Test AI listing assist, smart search, price guidance and scam warnings.
- [ ] Verify graceful error messages for expired token, missing secret, rate limits and provider failures.
- [ ] Test live email delivery, Storage upload and public image URL rendering.
- [ ] Confirm production RLS prevents cross-user access to private rows and objects.

## H. Language, accessibility and final release gate
- [ ] Review all primary flows in English, Kiswahili, French and Arabic.
- [ ] Check Arabic RTL alignment, text overflow, small-screen layout and keyboard visibility.
- [ ] Check screen reader labels, contrast, touch targets and loading/error messages.
- [ ] Record device model, Android version, build SHA, test account role, pass/fail and reproducible defects.
- [ ] Resolve all blocker/high-severity defects and rerun affected tests.
- [ ] Only after explicit release approval: create signed APK/AAB, verify package/version/signature, install cleanly, test upgrade path, and publish the approved customer download link.

## Current known validation gaps
- Real Android device testing has not been completed by CI.
- Live email delivery and real-user sign-in have not been end-to-end verified.
- Visual-search JWT and OpenAI secret behavior have not been end-to-end verified.
- Live Storage upload and QR/native share behavior need device validation.
- Some approved roadmap items (Wanted Marketplace, Local Services, Trade-In, Price Radar, bundle discounts, account-type persistence and paid subscriptions/ads) remain design-only or blocked by the absence of reviewed production schema/billing contracts. Do not present them as launched features.

## Release guardrails
No APK/AAB build, store release, production database migration, payment-provider change or production Edge Function update is authorized by this checklist. Each requires its own explicit approval and a documented rollback/test plan.
