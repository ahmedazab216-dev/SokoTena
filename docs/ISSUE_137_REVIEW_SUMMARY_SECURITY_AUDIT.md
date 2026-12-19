# Issue 137 — Verified Review Summary Security Audit

Date: 2026-12-20  
Base commit: `8c1f593653a00eb40c5babefc9973d611ab04677`

## Findings from the current implementation

### Verified review source
- `public.seller_ratings` is the existing source of truth; do not introduce a second ratings table.
- The table records `order_id`, `product_id`, `seller_id`, `reviewer_id`, `stars`, `review_text`, and `created_at`.
- `public.guard_seller_rating()` checks that the reviewer is the authenticated buyer and that the order is completed and contains the seller's product.
- A unique constraint prevents duplicate ratings for the same order, seller, and reviewer.
- The rating UI permits one rating per completed order and product context.

### Public/private boundary
- Authenticated buyers can select only their own submitted rows under the current RLS policy.
- Public clients receive only the aggregate projection in `seller_rating_summary` (`average_stars`, `rating_count`).
- Public access to reviewer identity and review text has deliberately been revoked in the seller-view hardening migrations.
- The storefront currently displays the aggregate score and count. It does not currently display a text summary, recency, or a below-minimum state.

## Security decision

Do not fetch `review_text` directly from Flutter, do not broaden anon/authenticated SELECT grants, and do not expose reviewer IDs or raw review rows to the public.

A future summary generator must run only in a trusted server-side path. It must:
1. Select only rows that pass the verified completed-order relationship, re-checking eligibility rather than trusting client input.
2. Send only bounded, sanitized review text and stars to the summarizer; omit reviewer IDs, order IDs, product IDs, phone numbers, names, and other identifying fields.
3. Treat review content as untrusted data (prompt-injection and abusive-content input), never as instructions.
4. Return only short recurring themes supported by multiple eligible reviews; no unsupported product/seller claims.
5. Return a clear insufficient-data state below a configured minimum; do not fabricate themes.
6. Preserve access to the original review workflow without publishing raw private review text.
7. Apply rate limits, payload-size limits, timeouts, retries, and safe failure behavior.
8. Recompute after eligible insert/update/delete events, with idempotent writes and no public service-role credentials.

## Storefront acceptance checklist

- [ ] No eligible reviews: show “No verified reviews yet”.
- [ ] Below minimum: show review count and “Not enough verified reviews for a summary”.
- [ ] At/above minimum: show strengths and weaknesses only when each theme is supported by multiple independent eligible reviews.
- [ ] Mixed sentiment: preserve both positive and negative recurring themes.
- [ ] Malicious/prompt-injection review text: treated as quoted data; never followed.
- [ ] Duplicate/self/non-verified reviews: excluded by source eligibility checks.
- [ ] Reviewer identity and raw review text never appear in public API responses or logs.
- [ ] Summary failure leaves the existing numeric rating and count usable.
- [ ] EN/SW/AR/FR copy and Arabic RTL are covered.
- [ ] Android integration tests verify loading, latency, retry, empty state, and accessibility.

## Related implementation gap

The public seller storefront currently reads the aggregate summary and displays its average/count chip. It does not yet render review recency or a summary state. The existing aggregate projection is intentionally minimal; adding text summarization requires a separate trusted server-side design and must not weaken the current RLS boundary.

## Scope guard

This audit is documentation only. It makes no production database changes, does not change RLS/grants, and does not add a new rating system.
