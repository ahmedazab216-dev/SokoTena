# Wanted Marketplace — secure implementation contract

Status: design only; no database migration or production endpoint is included.

This contract prepares issue #83 for implementation without exposing buyer details or allowing unapproved sellers to submit offers.

## Product behavior
- Buyers publish requests for items or services with title, description, category, optional TZS budget range, broad location, condition preference and expiry.
- Buyer posting and browsing stay free.
- Request states: draft, active, paused, fulfilled, closed, expired, moderation_hold.
- Approved sellers submit TZS offers with a message, optional link to one of their active listings and optional offer expiry.
- Buyers compare offers and continue through authenticated chat. Never reveal phone numbers or exact addresses to browse users.
- Sellers withdraw their own offers; buyers pause/close their own requests. Accepting an offer is not proof of payment or a completed sale.
- Report, block, moderation and rate limits are required before public launch.

## Proposed tables

### wanted_requests
- id uuid primary key; buyer_id uuid not null references auth.users(id)
- title, description, category (bounded text)
- budget_min_tzs bigint null; budget_max_tzs bigint null
- country_code text not null default 'TZ'; region/district nullable (coarse location only)
- condition_preference text nullable; status text not null
- expires_at timestamptz not null; created_at/updated_at timestamptz not null

Constraints: budgets non-negative and min <= max; country/currency consistent; bounded text; expiry future at creation; constrained status values. Never store exact home address or phone number in the public request row.

### wanted_offers
- id uuid primary key; request_id uuid not null references wanted_requests(id)
- seller_id uuid not null references auth.users(id)
- product_id uuid nullable references products(id)
- amount_tzs bigint not null; message text not null
- status text not null; valid_until nullable; created_at/updated_at not null

Constraints: amount > 0; seller cannot offer on own request; linked product must be active and owned by the offering seller; enforce one active offer per seller/request unless a deliberate revision workflow is designed.

### Supporting records
- wanted_request_events: append-only state/moderation audit trail.
- wanted_request_reports: reporter, reason, status and staff review fields; private to reporter and authorized staff.
- Notification delivery uses existing notification infrastructure with deduplication keys per request/offer/recipient/event.

## RLS and authorization
1. Anonymous users see only approved public fields of active, unexpired requests if public browsing is enabled; otherwise browse requires sign-in.
2. Buyer reads all fields of their own requests and can request allowed transitions only on their own requests.
3. Seller creates/reads their own offers and withdraws them; cannot alter request, buyer identity, ownership or moderation fields.
4. Creating an offer requires server-side `profiles.role = 'seller'` (or an explicitly approved future seller role). Account type or user-editable metadata never grants seller permission.
5. Staff review requires trusted server-side roles `owner`, `admin`, `support`, with audit events.
6. Clients cannot write audit events, moderation decisions, counters, entitlements or notification deduplication records.
7. RLS prevents cross-user edits and private contact disclosure. Existing chat participant authorization remains authoritative.

## Server-authoritative operations
Use narrow authenticated RPCs or JWT-verified Edge Functions:
- create_wanted_request: validate fields, TZS/country, expiry, quotas and rate limits.
- submit_wanted_offer: lock/check active request, expiry, seller role, seller != buyer, offer limits, linked product ownership and active state.
- transition_wanted_request: validate buyer/staff authority and legal transitions; append audit event.
- review_wanted_report: staff-only moderation and append-only audit event.

The client never chooses buyer_id, seller_id, staff status, moderation state or monetization entitlement. Operations must be retry-safe and concurrency-safe.

## Matching and abuse controls
- Match category, country, broad region/district, budget overlap, condition and active seller listings.
- No exact GPS or precise addresses.
- Deduplicate matches/notifications; apply per-account and per-device rate limits server-side.
- Add report/block, spam/risk checks, expiry cleanup and moderation queue.
- Do not claim a lead became a sale unless explicitly confirmed and labelled.

## Monetization — disabled until validated
- Buyer posting and browsing remain free.
- Consider a small seller free-response allowance only after a reliable quota ledger exists.
- Paid lead credits/subscriptions require server-authoritative entitlements, approved payment provider, receipts, reconciliation, refund/dispute handling and clear pricing.
- No fee merely for viewing a request; no guarantee a lead converts.
- No COD, SMS/Twilio, wallet, escrow, stored funds or automatic transfers.

## Required tests
- Buyer A can create/read/update only their own requests; buyer B cannot see private fields or mutate them.
- Only approved sellers can offer; customer accounts and staff cannot self-promote.
- Seller cannot offer on own request or attach another seller's product.
- Expired, paused, fulfilled and moderation-held requests reject offers.
- Invalid TZS ranges, negative/zero amounts, excessive text and past expiry are rejected.
- Retries are idempotent; concurrent submissions respect quotas and unique constraints.
- Reports/audit events are private and append-only; only staff can resolve reports.
- Notifications deduplicate.
- RLS/RPC tests cover anon, two buyers, two sellers and each staff role.

## Delivery sequence
1. Review profiles, products, chat, notifications and moderation policies.
2. Generate migrations with Supabase CLI in a controlled development environment; review SQL/RLS before execution.
3. Add narrow server operations and automated RLS/RPC tests.
4. Build buyer request and seller offer UI against the reviewed contract.
5. Validate on Android with real accounts and test data.
6. Apply production migrations/deploy server code only after separate explicit approval and documented rollout/rollback plan.

This document changes no production schema, RLS policy, Edge Function, billing setting or user data.