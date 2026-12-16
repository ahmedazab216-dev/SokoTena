# SokoLink Local Services — implementation contract

Status: product/security design only. No production tables, RPCs, billing or service-provider permissions are created by this document.

## Product scope
A separate local-services directory for repair, installation, cleaning, moving/transport and other approved service categories. It is not a used-goods product listing and must not enter the goods checkout flow by default.

### Provider profile
- Provider display name/business name, service categories, short description, service area at region/district/ward granularity, working hours, languages and public contact/chat preference.
- Optional portfolio photos and indicative starting price in TZS, clearly labelled as provider-entered estimates.
- Staff-reviewed provider badge only after an explicit verification process; never infer verification from account type or uploaded documents.
- Providers may pause or close a service profile without deleting their user account, goods listings or order history.

### Service request and quote flow
- Customer selects service category, coarse location, preferred date/time window, description and optional photos.
- Provider replies with a quote: scope, TZS amount or range, exclusions, validity period and proposed schedule.
- Customer may accept a quote to open/continue an authenticated conversation and record the agreed scope.
- Acceptance is not proof of payment, job completion, insurance or provider endorsement.
- Completion feedback is available only to participants in a recorded service interaction; public reviews must be abuse-resistant and appealable.

## Proposed data model
- `service_categories`: curated, staff-managed category taxonomy and localized labels.
- `service_provider_profiles`: owner_id, public business details, service areas, availability, status, moderation state, created/updated timestamps.
- `service_provider_categories`: provider/category join table.
- `service_requests`: customer_id, category_id, coarse location, description, preferred time window, status, expiry.
- `service_quotes`: request_id, provider_id, scope, amount_tzs/range, validity, schedule proposal, status.
- `service_interaction_events`: append-only quote acceptance, cancellation and completion acknowledgements.
- `service_reports`: private abuse/safety reports and staff resolution records.

## Privacy and authorization
- Public discovery exposes only provider-approved public fields and coarse service areas; no private phone, exact address or personal documents.
- Customer controls their request; provider controls their profile and quotes; neither may alter the other party's records.
- Provider publishing requires a trusted server-side provider entitlement/approval, not user-editable metadata or the account-type selector.
- Staff moderation is restricted to trusted server-side roles and audited.
- RLS must separate provider documents and internal moderation fields from public profile reads.
- Rate limits, block/report, spam detection and request expiry are mandatory before launch.

## Monetization (not enabled)
- Keep customer browsing and request creation free initially.
- Potential provider subscription, promoted placement or qualified quote credits only after provider billing, receipts, entitlement enforcement, refunds/disputes and clear pricing are implemented.
- Never charge for an unqualified lead or promise a job.
- Do not process deposits, hold funds, provide insurance guarantees or imply payment protection.
- No COD, SMS/Twilio, wallet, escrow or stored funds.

## Required validation
Test RLS as anonymous user, customer A/B, provider A/B and staff roles; cross-user request/quote edits; private data leakage; expired requests; provider approval; spam/rate limits; report resolution; notification deduplication; and localization EN/SW/FR/AR including RTL.

## Delivery order
1. Finalize service categories and moderation policy.
2. Generate/review migrations and narrow server operations in a controlled development environment.
3. Add customer request/provider quote UI against the reviewed contract.
4. Add provider discovery and coarse-area filters.
5. Validate with real providers/customers on Android.
6. Apply production schema or deploy endpoints only after separate explicit approval and a rollback plan.

This contract does not change production Supabase or enable paid service listings.
