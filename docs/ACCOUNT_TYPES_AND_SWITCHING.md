# Account types and safe account switching

Status: implementation contract for issue #90. The reusable five-type selector foundation is merged in PR #92; registration/settings wiring and persistence are still pending. The live `profiles` table currently has no `account_type` field. This document does not change authorization, database schema, or production behavior.

## Separate account intent from authorization

Keep `profiles.role` as the security/authorization field. Existing values such as `customer`, `seller`, `admin`, `owner`, and `support` must never be replaced by a user-selected account type.

Introduce a separately controlled `account_type` with these values:

| Account type | Meaning | Seller permissions |
|---|---|---|
| `individual` | Personal buyer; may request to sell | No, until approved |
| `individual_seller` | Individual who sells | Only when existing seller role is approved |
| `shop_business` | Shop/company seller | Only when existing seller role is approved |
| `wholesale_buyer` | Buyer purchasing in bulk | No |
| `wholesale_seller` | Wholesaler offering bulk goods | Only when existing seller role is approved |

Do not use a vague single `wholesale` value: buying wholesale and selling wholesale are different workflows.

## Registration and sign-in

1. Email/password sign-up asks the person to choose an account type using localized cards (EN/SW/FR/AR).
2. Sign-in remains email/password and never asks the person to choose again.
3. Existing accounts are assigned a safe compatibility default of `individual` for customer role, and a seller-oriented type for existing seller role only after an explicit onboarding confirmation. Staff roles remain staff roles and are not converted.
4. Business details (shop name, business category, location) are collected only for shop/business and wholesale seller onboarding.
5. A seller-intending user can browse immediately, but selling access remains pending until the existing trusted seller approval process completes.

## Account switching

- Add Account settings → Account type → Change.
- Individual/wholesale buyer → seller/shop/wholesale seller creates a seller-access request; it does not write `profiles.role`.
- Seller → individual/wholesale buyer changes the account intent but does not delete or transfer listings, orders, reviews, chat, receipts, disputes, or audit records.
- Existing listings remain owned by the same account. If the user elects to stop selling, provide an explicit pause/manage-listings choice; never silently delete or hide records.
- A pending seller request can be cancelled by its owner; only staff can approve or reject it.
- Staff account types and roles are immutable from the public client.

## Data and security contract

- Dedicated profile column/table for account type; do not store authorization in editable Auth user metadata.
- Narrow authenticated RPC validates allowed values/transitions and updates only the caller's account type.
- Separate seller-access request workflow; staff approval is the only path to seller authorization.
- RLS: users read/update only their own account-type preference; staff access is narrowly scoped for support.
- Append-only audit event for every type change and seller request decision.
- Never expose private business/contact fields as part of public profile by default.
- Preserve backward compatibility for existing role checks and existing seller dashboards.

## Acceptance tests

- New individual, individual seller, shop/business, wholesale buyer and wholesale seller registration.
- Sign-in does not prompt for account type.
- Existing customer/seller/staff accounts retain their authorization role.
- Customer selecting seller cannot create listings or access seller-only tools before approval.
- Seller switching to individual retains all historical records and does not erase listings.
- Wholesale buyer and wholesale seller receive distinct labels and flows.
- Cross-user update denied; client cannot set `profiles.role` or staff roles.
- Invalid transitions, duplicate requests and concurrent requests are safely rejected.
- All labels and validation messages localized in EN/SW/FR/AR, with Arabic RTL.

## Delivery sequence

1. UI registration selection and account settings, behind compatibility-safe reads.
2. Reviewed migration + RLS + narrow RPC + audit table.
3. SQL authorization/transition tests and Flutter tests.
4. Only after explicit production approval: migration rollout with backup/rollback plan.
5. Consolidated Android device validation before any APK/AAB release.

## Explicit exclusions

No phone OTP/SMS/Twilio, no self-assigned seller/admin permissions, no COD, wallet, escrow or held funds. No production migration or release is authorized by this document.
