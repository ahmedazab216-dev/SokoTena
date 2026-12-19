# SokoLink owner, store, location and security audit

**Audit date:** 2026-12-20  
**Scope:** Read-only inspection of the current `main` Flutter code and live Supabase schema/data/advisors. No production data or schema was changed by this audit.

## Executive result

- Owner/admin authorization is present in the dashboard and backed by RLS for listings, seller business profiles, departments and shelves.
- The seller/shop relationship is consistently keyed by the authenticated profile UUID. The database foreign keys confirm `products.seller_id`, `seller_business_profiles.id`, `seller_shop_departments.seller_id` and `seller_shop_shelves.seller_id` refer to `profiles.id`; shelf department references are also constrained.
- The owner UI is not yet a complete shop-control surface: it can hide/show a shop and inspect its departments/shelves, while listing controls are in a separate tab. It does not provide inline price editing or a shop delete workflow, and it does not show a shop's linked product list/count on the shop card.
- The live project has **0 seller business profiles, 2 departments, 0 shelves and 14 products**. This prevents a meaningful end-to-end test of the owner shop controls and storefront/department joins. The two departments currently have no shop row to appear under.
- The map picker accepts any map tap or GPS coordinate. Database checks only enforce global latitude/longitude ranges; there is no Tanzania polygon/geofence in the picker or the private-location table.
- Verified seller ratings are private at row level and the public projection contains only average/count. There are currently **0 seller rating rows and 0 public rating-summary rows**. No written-review summary or insufficient-sample UI exists.
- Current Supabase security warnings: 2 anon-callable SECURITY DEFINER aggregate RPCs, 22 authenticated-callable SECURITY DEFINER RPCs, and leaked-password protection disabled. The reviewed RPC definitions use caller/role/ownership checks or are intentionally service/trigger-only; the public aggregate RPCs return only approved Tanzania listing view counts. Do not revoke them blindly because browse/trending currently calls the public API.
- Performance advisors report 18 multiple-permissive-policy cases, 35 unused-index candidates, and one unindexed foreign key (`orders.payment_reviewed_by`). These are not all security vulnerabilities and should be addressed selectively after query-plan and behavior tests.

## 1. Owner/admin dashboard and authorization

### Confirmed controls

- `OwnerMarketplaceControlPage._load()` requires an authenticated profile with role `owner` or `admin`.
- Listing RLS includes owner/admin read, update and delete policies; seller-owned listing policies also constrain `seller_id = auth.uid()`.
- `seller_business_profiles`, `seller_shop_departments` and `seller_shop_shelves` have owner/admin management policies.
- Shop profile `id` and product/department/shelf seller IDs all map to `profiles.id`. The app's owner page joins shop departments and shelves by that same seller UUID.
- The profile account-type update is column-granted only for `account_type`; a database trigger blocks direct changes to `profiles.role` except trusted `postgres`/service-role workflows. This closes the apparent role-escalation path from the broad-looking account-type RLS policy.

### Remaining product gaps

1. Shop card only toggles `is_public`; there is no safe shop removal/archive workflow.
2. Listing controls are in a separate global listings tab. Shop cards show departments and shelf displays, not the shop's products.
3. No inline owner price-edit action is present.
4. Dashboard metrics explicitly count only loaded pages, not marketplace-wide totals; this is correctly disclosed in the UI but must not be treated as a full-marketplace KPI.
5. With zero live shop profiles, no owner shop action could be exercised against a real shop record. Seeded test records in a non-production environment are required before sign-off.

**Recommended implementation:** add per-shop linked listing count/list (query by the shared seller UUID), safe owner price-edit validation, and a reversible shop archive/visibility workflow before considering hard deletion. Keep order, offer, chat and points history intact. Add role-matrix tests for owner, admin, support, seller and customer.

## 2. Store, departments, shelves and products

The database identity model is coherent: shop and product ownership share the profile UUID. A shelf can optionally reference a department, and the seller shelf policy checks that a selected department belongs to the same seller. Public department/shelf policies additionally require an active item and a public shop.

Live read-only counts:
- seller_business_profiles: 0
- seller_shop_departments: 2
- seller_shop_shelves: 0
- products: 14

The 2 department rows cannot currently be verified through a public storefront because no public shop profile exists. Product-to-shop association is implicit through `seller_id`; there is no separate `shop_id` column, which is acceptable only while each seller has one shop per profile. If multi-shop-per-account is ever introduced, this data model will need an explicit shop identifier and migration.\n\n**Additional integrity gap:** the shelf table has separate foreign keys for `seller_id -> profiles.id` and `department_id -> seller_shop_departments.id`, but no composite constraint requiring both values to belong to the same seller. Seller-side RLS checks this pairing on writes; the broader owner/admin policy does not. An owner/admin API write could therefore attach a shelf to another seller's department by mistake. Add a composite unique key on `seller_shop_departments(id, seller_id)` and a matching composite foreign key from `seller_shop_shelves(department_id, seller_id)`, preserving nullable departments and existing delete behavior. Test both valid and cross-seller inserts before applying the migration. There are currently 0 shelves, so no existing rows were available to validate.

## 3. Tanzania-only location boundary

### Confirmed

- `SellerLocationPickerPage` supports map tap and GPS, with permission/service checks.
- `seller_private_locations` is RLS-protected; authenticated users can read/write/delete only their own pin. No anon policy exists.
- Precise coordinates are not exposed through the public storefront projection.
- The database currently validates only WGS84 global ranges (latitude -90..90, longitude -180..180).

### Missing

- No point-in-polygon check prevents a pin outside Tanzania.
- The picker has no boundary overlay or invalid-location feedback.
- GPS coordinates are not checked against Tanzania before returning/persisting them.
- A Tanzania country code on products/checkout does not prove the seller's private pin lies inside Tanzania.

**Do not use a rectangular latitude/longitude approximation.** Use a maintained Tanzania ADM0 polygon for point-in-polygon checks on both client and server. Prefer a current National Bureau of Statistics dataset for operational boundary selection; confirm its redistribution terms and update date before packaging. The NBS GIS page documents national administrative polygon/shapefile resources, and its 2022 census data archive provides newer ward-boundary metadata. A generalized Natural Earth polygon is public domain but is not survey/legal-grade and should not be the sole production geofence.

Source references:
- Tanzania National Bureau of Statistics GIS/shapefile resources: https://www.nbs.go.tz/index.php/statistics/topic/gis
- NBS Tanzania data archive, 2022 census region shapefile metadata: https://microdata.nbs.go.tz/index.php/catalog/49
- geoBoundaries dataset catalogue for Tanzania: https://data.humdata.org/dataset/geoboundaries-admin-boundaries-for-united-republic-of-tanzania

Acceptance tests must include mainland, Zanzibar, near-border points, outside-country points, and GPS/map-tap parity. The server must reject out-of-country coordinates even if a modified client bypasses the UI.

## 4. Verified seller ratings and private review summaries

- Rating trigger checks that the reviewer is the authenticated user and that the order is completed and contains the seller's product.
- Unique key prevents duplicate seller ratings for the same order/reviewer/seller.
- Public clients can read only the narrow aggregate projection (`average_stars`, `rating_count`); raw `seller_ratings.review_text` and reviewer identity remain behind owner/reviewer RLS.
- Storefront currently renders only average stars and rating count.
- Live database currently contains 0 raw ratings and 0 summary rows.

There is no review-text summary implementation yet. If added, it must run in a trusted server-side function, never expose raw reviews/reviewer IDs publicly, sanitize and bound review text, treat review content as untrusted input, suppress summaries below an explicitly chosen minimum sample size, and generate only multi-review themes supported by evidence. Add a clear “not enough verified reviews yet” state. Do not create public SELECT access to raw review text.

## 5. Current Supabase warnings

### Security

1. `get_product_view_counts(uuid[], text)` and `get_trending_products(text, integer)` are callable by anon and authenticated because they are SECURITY DEFINER. Their inspected definitions return aggregate view counts only for active, approved Tanzania listings; they do not return reviewer, buyer, seller-contact or other private data. Keep their output narrow. Add a bounded input-array size to `get_product_view_counts` and rate/abuse monitoring. Do not revoke anon until guest browsing behavior is deliberately changed and tested.
2. 22 SECURITY DEFINER functions are callable by authenticated users. The reviewed functions enforce caller identity, order ownership, seller ownership, or explicit owner/admin/support role checks. Trigger-only and delivery-claim functions are restricted to postgres/service_role. Continue automated negative tests for every RPC; do not blanket-revoke the set because core order, chat, notification and support flows depend on them.
3. Leaked-password protection is disabled in Supabase Auth. This is an Auth dashboard setting, not a SQL migration. Enable it after confirming the current password-reset/signup UX and monitoring expected rejected-password behavior.

### Performance

- 18 multiple-permissive-policy findings include products, profiles, seller business profiles, shop departments/shelves, and offers. They increase policy evaluation work but do not, by themselves, prove an access-control bypass. Consolidate only after truth-table tests prove the combined predicates preserve owner/admin, seller, public and customer access.
- One unindexed foreign key: `orders.payment_reviewed_by`. Add a supporting index in a reviewed migration if payment-reviewer lookups/joins warrant it.
- 35 unused-index candidates. Do not drop them solely because they are currently unused; some may support rare writes, FK checks, moderation or future launch traffic. Check query plans and workload history first.

## 6. Required next tests before release

- Seed a non-production seller profile with one public shop, at least two departments, two shelves, and listings; test owner/admin show-hide, product hide/remove, price update, and seller isolation.
- Attempt every owner action as support, seller and customer; all must fail at the database boundary.
- Attempt profile.role self-change directly as an authenticated user; it must fail. Account-type preference update must continue to work.
- Test Tanzania polygon membership on both client and server, including Zanzibar and border cases.
- Insert verified ratings through completed test orders; verify duplicate prevention, private raw text, aggregate projection updates, and the minimum-review summary state.
- Run Supabase security/performance advisors again after any migration and rerun all RPC negative tests.

**Audit disposition:** no production schema or data changes were made. The highest-priority missing behavior is the Tanzania polygon geofence; the highest-priority owner UI gap is per-shop listing/price control with test data. Written-review summaries are not implemented; defer them until there are verified reviews and a privacy-safe server-side path.
