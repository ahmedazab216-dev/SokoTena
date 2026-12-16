# SokoLink Trade-In — implementation contract

Status: product/security design only. No production schema, valuation model, partner integration or payment flow is enabled.

## Purpose
Let a customer describe an old device (initially phones/tablets only) and receive transparent upgrade or purchase offers from approved merchants. Trade-In is a distinct workflow, not a normal used listing and not a guaranteed buyback.

## Customer submission
- Device category, manufacturer/model, storage where applicable, approximate age, seller-reported condition, known faults, accessories and up to a limited number of photos.
- Coarse location only; never expose a home address or private phone number to merchants during public discovery.
- Customer may enter an expected TZS amount, clearly labelled as their expectation, not market value.
- Prominent disclosure: AI or form-based estimates are indicative only, not an appraisal, guaranteed resale price or binding offer.
- Customer can pause, withdraw or close their request.

## Merchant offers
- Only staff-approved merchants may quote.
- Offer states: draft, submitted, revised, withdrawn, expired, accepted_by_customer, declined, completed_confirmed, disputed.
- Each offer records TZS amount, inspection assumptions, excluded faults, expiry, pickup/meeting proposal and merchant identity.
- Merchant may revise/withdraw before acceptance; all revisions are auditable.
- Customer acceptance records intent to proceed, not payment, transfer of ownership or successful inspection.
- Completion requires separate acknowledgement by both parties; disputes and safety reports remain available.

## Proposed records
- `trade_in_requests`: customer_id, device attributes, seller-reported condition/faults, accessories, photo references, coarse area, expected_amount_tzs, status, expiry and timestamps.
- `trade_in_offers`: request_id, merchant_id, amount_tzs, inspection assumptions, exclusions, expiry, status and timestamps.
- `trade_in_offer_events`: append-only offer revisions/withdrawals/acceptance events.
- `trade_in_reports`: private reports, evidence references and staff resolution.
- `trade_in_partner_profiles`: public approved merchant profile; internal verification metadata private.

## Security and privacy
- Customer owns request content and controls its visibility/withdrawal.
- Merchant offers require server-side approved merchant entitlement; account_type or user metadata cannot grant it.
- Merchants see only the information needed to quote; no exact address or direct contact details until the customer chooses to share them through an approved contact path.
- Private device photos use restricted storage access; no public bucket listing or broad object access.
- Staff moderation and partner approval are server-side and audited.
- Prevent merchant self-offers, duplicate spam, request scraping, cross-user writes and offer tampering.
- All prices are TZS for Tanzania; no currency mixing.

## Monetization (not enabled)
- Potential merchant subscription or transparent completed-referral fee only after partner agreements, server-side entitlement/attribution, invoice/receipt and dispute/refund policy exist.
- Do not charge buyers to post or accept an offer initially.
- No automatic transfer of money, deposits, escrow, wallet, COD or held funds.
- Do not present indicative AI output as a guaranteed valuation.

## Required validation
Cover customer A/B isolation, approved/unapproved merchant access, private photo access, quote expiry/revision, customer withdrawal, double acceptance races, inaccurate condition disclosure, reports/appeals, TZS validation, rate limits and notification deduplication.

## Delivery order
1. Start with phones/tablets and a narrow set of approved merchants.
2. Review schema, RLS, storage policy and server-side offer lifecycle.
3. Build request and offer UI with clear seller-reported condition and indicative-value disclaimers.
4. Pilot with a small opt-in merchant group and manual moderation.
5. Enable monetization only after completed referrals can be reliably measured and partner terms are signed.
6. Production migration/deployment requires separate explicit approval and rollback plan.

This contract does not change production Supabase or activate a trade-in marketplace.
