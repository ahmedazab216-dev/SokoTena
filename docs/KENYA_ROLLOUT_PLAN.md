# SokoTena Kenya rollout — preparation only

Status: preparation document only. No application behavior or Supabase database schema is changed by this file.

## Launch decision

Keep the existing SokoTena brand and continue operating Tanzania as the live market. Kenya is a planned second market, not yet enabled for publishing or checkout. Do not accept Kenyan-shilling listings while the current database and order flow store Tanzanian shillings.

## Verified current implementation

- Product prices are stored in `products.price_tzs`.
- Orders store `subtotal_tzs`, `delivery_fee_tzs`, and `total_tzs`.
- Order items store `unit_price_tzs` and `line_total_tzs`.
- The `place_marketplace_order(...)` database function reads `price_tzs` and writes TZS-denominated order totals.
- The Flutter product model has no country or currency field.
- Product queries do not filter by country.
- The listing form has a Tanzania-only region list and labels the price input as TZS.
- The app header and company location currently identify Tanzania.
- Currency formatting currently adds thousands separators but does not show a currency code.

## Safe preparation choices

1. Keep Tanzania as the only active marketplace until the data model is ready.
2. Do not relabel TZS as KES, convert prices silently, or mix both markets in one cart.
3. Keep the existing TZS data and order history unchanged.
4. Treat Kenya as a separate market configuration: country code `KE`, currency code `KES`, Kenyan counties/locations, and a separate checkout currency context.
5. Keep Tanzania configuration as `TZ` / `TZS`; Swahili can be shared, but currency, geography, delivery, and payment rules cannot be assumed identical.

## Required implementation before Kenya can go live

- Add explicit country and currency identity to listings and orders, with safe defaults/backfill for existing Tanzania records.
- Update the order RPC to reject mixed-country carts and calculate totals in the listing's currency.
- Add country-aware product queries and filters so Kenyan users do not see Tanzanian-only inventory by default (and vice versa).
- Add Kenyan counties/locations and country-specific listing validation.
- Show currency codes on every price, cart, and order total.
- Add Kenya-specific payment/delivery integrations only after provider eligibility and operational details are verified.
- Test old Tanzania listings, orders, and seller workflows against the migration before release.

## Release gates

Kenya must remain disabled until a reviewed database migration, updated app, and tests confirm:
- Existing Tanzania products and orders remain unchanged and display as TZS.
- Kenya listings save and display as KES.
- A cart cannot contain products from both countries.
- Order totals are calculated server-side in the correct currency.
- Country filtering and seller permissions work without weakening row-level security.

## Explicit non-actions in this preparation

No SQL has been run against Supabase. No database migration has been added or applied. No Kenya listing or checkout feature has been switched on. No payment provider has been connected.
