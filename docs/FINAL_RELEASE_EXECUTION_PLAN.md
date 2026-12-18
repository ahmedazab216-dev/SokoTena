# SokoLink — Final Release Execution Plan

**Owner:** Product owner / repository maintainer  
**Market:** Tanzania only  
**Target:** Android APK + AAB  
**Policy:** No feature is complete until database, UI, authorization, automated tests, and device acceptance are all verified.

## Work tracking

- [P0 — Repair PR #130 and restore green CI](https://github.com/ahmedazab216-dev/SokoTena/issues/131)
- [P0 — Complete Phase 0 release-readiness gates](https://github.com/ahmedazab216-dev/SokoTena/issues/132)
- [P1 — Implement post-release marketplace engagement backlog](https://github.com/ahmedazab216-dev/SokoTena/issues/133)
- Current integration PR: [#130](https://github.com/ahmedazab216-dev/SokoTena/pull/130)

## Execution order

### Gate 0 — Repair the integration branch

- [ ] Fix syntax/parser failures in `lib/main.dart`; remove duplicate declarations and malformed string literals.
- [ ] Run `flutter analyze --no-pub --no-fatal-infos --no-fatal-warnings` and require exit code 0.
- [ ] Run `flutter test --no-pub` and require exit code 0.
- [ ] Build Android debug APK.
- [ ] Configure release-only GitHub secrets: `GOOGLE_MAPS_API_KEY`, `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD`.
- [ ] Build signed APK and AAB; verify package ID, signature, and artifacts.
- [ ] Test owner controls and visual transitions on a physical Android device.
- [ ] Confirm the original gold coin splash sequence is retained/restored exactly as approved.

**Known initial CI failure (run 50232693305, commit 8d03565):** malformed raw RegExp literals around lines 1638 and 7184, duplicated code/classes in `lib/main.dart`, Flutter analysis failure, and a test run blocked by compile errors (44 passed / 1 failed). Android release job also reported missing Maps/signing secrets.

**Repair commit:** `4705b08c3acf1549e2ef08252b3e566d70376f21` restores `lib/main.dart` from the last `main` baseline and reapplies the owner-control entry point and the vehicle/property image cards with a minimal patch. This commit is not considered validated until new CI runs pass.

### Gate 1 — Phase 0 marketplace functionality

| Task | Database / service | Screens | Required tests |
|---|---|---|---|
| Tanzania-only onboarding | Existing profile/location schema; enforce TZ server-side | Registration, seller onboarding, location picker | No Kenya/Nairobi values; all 31 regions; city/council suggestions; persistence |
| Map pin and address | Existing coordinates/address columns; privacy-safe precision | Seller location picker, listing details | Permission denied, GPS off, pin update, coordinate accuracy, public-location masking |
| Vehicles and Property taxonomy | Existing categories, subcategories, attribute definitions | Home cards, Add Listing, Browse, Search, Filters | Each branch traverses all screens; DB slugs; filters and pagination |
| Listing media | Existing product/media schema and Storage buckets | Add Listing, edit listing, details | At least one image; multiple images; optional video; upload limits; ownership policies |
| Orders/cancel/returns | Existing orders and cancellation/return RPCs | Buyer orders, order details, seller orders | Pending/confirmed allowed states; paid/preparing/completed blocked; concurrent requests |
| Owner marketplace control | Products, seller shops, departments, shelves; existing owner RLS migration | Owner dashboard, all listings, all shops | Owner sees all; admin scope as intended; seller/support denied; hide/publish/delete confirmation; FK correctness |
| Original intro | Existing splash assets/animation | App launch | Coin exits phone, rotates around it, re-enters screen; logo/home transition; sound/mute behavior |
| Smooth media transitions | `marketplace_motion.dart` | Home hero, product showcase, category carousels | No jitter/bobbing; stable transition; rapid screen navigation; reduced-motion/performance sanity |
| Authentication | Supabase Auth and profile role | Login, registration, recovery, session restore | Email and supported login paths; invalid credentials; expired link; role never user-editable |
| Database security | Existing RLS, grants, functions, Storage | No UI-only enforcement | Customer/seller/admin/owner negative authorization tests; function grants; Storage object ownership |

### Gate 2 — Security and database review

- [ ] Enumerate all public tables and confirm RLS is enabled where required.
- [ ] Review each permissive policy separately; never bulk-remove policies based only on overlap.
- [ ] Review all `SECURITY DEFINER` functions for fixed `search_path`, explicit identity checks, role checks, and minimal execute grants.
- [ ] Verify anonymous/authenticated/service-role grants are least-privilege.
- [ ] Review Storage policies for photos, videos, avatars, and private documents.
- [ ] Review foreign keys, unique constraints, indexes, orphan records, and query plans.
- [ ] Run Supabase security/performance advisors and record each warning as fixed, accepted with rationale, or blocked.
- [ ] Test migrations on a clean schema and verify no production records are deleted or rewritten.
- [ ] Keep secrets, payment credentials, and service-role keys out of Flutter assets, logs, and client config.

### Gate 3 — Release candidate

- [ ] All required GitHub checks green on the exact release commit.
- [ ] Physical-device smoke test: install, login, browse, search, add listing, upload photos, seller shop, chat, order, cancel, notifications, logout/re-login.
- [ ] Arabic RTL, Swahili, English, and French critical flows verified.
- [ ] APK and AAB generated from the same release commit.
- [ ] APK signature and AAB artifact verified.
- [ ] Public APK URL tested from a signed-out browser.
- [ ] Release notes and known limitations published.

## Post-release feature backlog (do not start until Gates 0–3 pass)

| Priority | Feature | Database plan | Screens | Acceptance tests |
|---|---|---|---|---|
| P1 | Saved searches & alerts | Reuse search history or add saved-search rows; alert deduplication | Search results, saved searches, notifications | Matching only; dedupe; unsubscribe; cross-account isolation |
| P1 | Similar listings & price comparison | Reuse taxonomy/attributes; price history only if absent | Similar items, compare tray, compare page | Comparable category/specs; missing prices; hidden listings excluded |
| P1 | Verified seller ratings | Reuse ratings; enforce completed-order relation and unique order review | Post-order rating, seller profile, moderation | Non-buyer rejected; incomplete order rejected; duplicate rejected |
| P1 | Follow shops | Add `followed_shops` only if no equivalent relation exists | Shop profile, followed shops, alerts | Unique follow; unfollow; private data isolation |
| P2 | Buyer request / RFQ | `buyer_requests`, `buyer_request_quotes` only after schema audit | Create request, seller opportunities, quote list/detail | Ownership, quote dedupe, expiry, accept-to-order flow |
| P2 | Price negotiation | Extend existing offers state machine | Offer composer, buyer/seller offers, counter-offer thread | Valid transitions; expiry; race conditions; no duplicate order |
| P2 | Map-based search | Reuse geodata; PostGIS only if absent | Map results, distance filters, listing pins | Distance accuracy; privacy; GPS denied; slow network |
| P2 | Short product videos | Reuse media model and Storage | Add/edit listing, listing viewer | MIME/size/duration limits; ownership; streaming fallback |
| P2 | Personalized home | Reuse views/favorites/categories; add preferences only if needed | Recommended, nearby, recently viewed, reset | New-user fallback; opt-out; hidden items excluded; no sensitive profiling |
| P1 | Trust & safety | Reuse reports; ensure audit trail is complete | Report, block, staff queue, owner audit | Role separation; audit every moderation action; abuse throttling |
| P1 | Tanzania local UX | Reuse locale/currency/location; optional recently-viewed table | Swahili voice search, low-data mode, WhatsApp share, history | TZS formatting; RTL; link correctness; low-data; no Kenya |
| P1 | Owner analytics | Secure views/RPCs; reuse orders/listings/shops | Owner dashboard, shop/listing performance, disputes, staff roles | Aggregate privacy; owner-only access; scale and query performance |

## Definition of done for every feature

1. Existing schema and UI inspected; reuse-versus-new decision documented.
2. Migration is additive, reversible where practical, and safe for production data.
3. RLS and Storage authorization tested with customer, seller, support, admin, and owner accounts.
4. UI is connected to real services and includes loading, empty, error, and success states.
5. Unit/widget/integration tests pass, including unauthorized and invalid-state cases.
6. Android device test passes.
7. Documentation, changelog, and release evidence are updated.

**Release rule:** no APK/AAB is declared final while a Gate 0–3 checkbox remains unverified.
