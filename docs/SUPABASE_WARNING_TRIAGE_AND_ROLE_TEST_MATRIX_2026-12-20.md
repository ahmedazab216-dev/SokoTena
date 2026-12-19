# Supabase warning triage and role authorization test matrix

## Intentional RLS-deny tables
- `public.push_delivery_attempts`: RLS enabled with no client policies. This is service/backend-owned delivery bookkeeping; clients must not read or write it.
- `private.legacy_cod_order_allowlist`: private legacy compatibility data with no client policies. Do not add client policies or delete historical rows as part of warning cleanup.

## Public SECURITY DEFINER aggregate RPCs
- `get_trending_products(text, integer)` remains callable by anon/authenticated for guest trending cards. It clamps the result limit to 1..100 and returns only product IDs and aggregate view counts for active, approved TZ products.
- `get_product_view_counts(uuid[], text)` remains callable by anon/authenticated for guest listing cards. Migration `202612200003_bound_public_product_view_rpc.sql` caps requests at 100 IDs, rejects larger requests with SQLSTATE 22023, and keeps output aggregate-only and TZ-scoped.
- Do not blanket-revoke the 22 authenticated SECURITY DEFINER RPC grants: these power order, cancellation/return, chat, support, seller, notification and owner workflows. Each function requires individual caller/ownership/role review and negative tests.

## Required authorization matrix (run in isolated non-production project)
Use dedicated fixture accounts for each role and disposable rows. Never use production customer data as test fixtures.

| Operation | owner | admin | support | seller A | seller B | customer |
|---|---:|---:|---:|---:|---:|---:|
| Read/manage all shops | allow | allow | deny | own only | own only | deny |
| Edit listing price | allow | allow | deny | own only | own only | deny |
| Archive/restore shop | allow | allow | deny | deny | deny | deny |
| Change another seller's product | allow | allow | deny | deny | deny | deny |
| Attach shelf to another seller's department | FK reject | FK reject | FK reject | FK reject | FK reject | FK reject |
| Change profiles.role directly | trusted only | deny | deny | deny | deny | deny |
| Read raw seller review text | owner policy only if explicitly granted | same | deny | reviewer-only | reviewer-only | reviewer-only |
| Read public rating aggregate | allow | allow | allow | allow | allow | allow |
| Read push delivery attempts | backend only | backend only | backend only | deny | deny | deny |

## Test cases
1. For each role, attempt allowed and denied operations using a real authenticated JWT in a staging project; assert both HTTP result and persisted row state.
2. Verify a seller cannot update a different seller's product even by supplying its UUID.
3. Verify an owner/admin cannot create a shelf whose `seller_id` differs from the referenced department's seller; the composite FK must reject it.
4. Verify archive sets `archived_at` and `is_public=false`; restore clears `archived_at` but leaves `is_public=false` until an explicit publish action.
5. Verify anon can call the two aggregate RPCs but receives no raw view-event data, personal data, review text, or non-TZ listings.
6. Verify `get_product_view_counts` accepts 0..100 IDs and rejects 101 IDs with SQLSTATE 22023.
7. Verify the owner dashboard can edit only TZS integer prices and keeps `price_tzs`, `price_amount`, and `price_currency` aligned.
8. Keep the leaked-password protection dashboard setting pending until signup/reset behavior is exercised in staging; do not silently change production Auth behavior.
9. Review the 18 multiple-permissive-policy findings one table at a time with a truth table before consolidating. Review the 35 unused-index candidates against query plans/workload before dropping anything. Evaluate `orders.payment_reviewed_by` index with payment-review query plans.

## Current validation boundary
This repository change does not apply migrations to production or create/modify user accounts. Live production currently has zero shop rows and zero seller ratings, so UI/rating end-to-end tests require isolated non-production fixtures.
