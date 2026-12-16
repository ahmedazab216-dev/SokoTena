# SokoLink Business Advertising — implementation contract

Status: design only. Sponsored placements, advertiser billing and campaign delivery are not enabled by this document.

## Goals and boundaries
Allow local Tanzanian shops and service providers to promote relevant offers while keeping ordinary marketplace search trustworthy. Paid placements must be visibly labelled and must never masquerade as organic ranking.

## Advertiser onboarding
- Advertiser must have an approved shop/business or service-provider profile.
- Business identity and contact details are reviewed through a documented staff process; do not display a verified badge until review is complete.
- Account type is intent only and cannot grant advertising permissions.
- Staff approval, ad account suspension and appeal are server-controlled and audited.

## Campaign model
A campaign includes:
- advertiser_id, campaign name, destination type (approved listing, shop profile or service profile), destination_id;
- placement (category feed, coarse-area feed or clearly separated sponsored card);
- budget_tzs, daily_cap_tzs, start_at, end_at, status;
- targeting limited to category and broad region/district, with frequency cap;
- creative text/image, moderation status, rejection reason and review timestamps.
All money fields are integer TZS. Campaigns cannot target sensitive personal traits or use private buyer messages, contact lists, exact GPS, health, religion, political beliefs or other sensitive data.

## Delivery and reporting
- Label each paid item “Sponsored”/localized equivalent in every placement.
- Clearly separate paid ranking from organic ranking; do not let payment silently improve organic relevance.
- Use deduplicated impression and click events with bot/fraud filtering and frequency caps.
- Report only aggregate campaign impressions, clicks and spend; never expose individual viewer identities.
- Define billing event (impression, click or fixed placement) and charge calculation before taking money. Do not claim ROI or conversions without reliable conversion attribution.
- Pause delivery when campaign budget/cap is reached, campaign expires, payment fails or moderation suspends it.
- Provide advertiser access to invoices/receipts, campaign history and a dispute/appeal path.

## Security and RLS
- Advertisers can read/manage only their own campaign drafts and reports.
- Clients cannot set approved status, actual spend, click/impression counters, payment status or entitlements.
- Campaign activation and spend accounting are server-authoritative, idempotent and concurrency-safe.
- Staff moderation is restricted to trusted server-side roles and append-only audit records.
- Public ad delivery exposes only approved creative and public destination fields.
- Rate-limit campaign creation and event ingestion; reject forged or replayed tracking events.

## Monetization rollout
1. Pilot a small set of local shops with manual invoicing and no automatic charging.
2. Validate placement quality, advertiser retention and user complaint rates.
3. Integrate an approved payment provider with receipts, reconciliation, refunds and clear terms.
4. Enable self-serve budgets only after server-side ledger, caps and fraud controls pass tests.
5. Publish price card only after pilot data supports it; no assumed CPM/CPC prices are active.

## Required tests
Cover unauthorized advertiser activation, cross-account campaign access, approval bypass, campaign expiry/budget caps, double-spend races, replayed clicks, frequency caps, bot filtering, moderation and appeals, localization, TZS integer arithmetic and privacy-safe aggregate reporting.

## Exclusions
No COD, SMS/Twilio, wallet, escrow, stored funds or SokoLink-held customer purchase money. No targeting from private customer messages or sensitive personal data. No production schema, billing or ad delivery changes are included.
