# SokoLink Android marketplace

SokoLink is a Tanzania-focused Flutter marketplace owned by **AUTOMAN BEY COMPANY LIMITED**.

## App capabilities

- Android application ID: `com.automanbey.sokotena`.
- English, Kiswahili, French and Arabic interface options.
- Browse, search, categories, saved items and shopping cart.
- Email/password registration and sign-in through Supabase Auth.
- Shared product listings, seller profiles, orders and Supabase Storage media.
- Listing form supports up to 10 photos and an optional video (the app picker targets a maximum of 60 seconds).
- Publishing requires an authenticated account whose profile role is `seller` or `admin`.
- Tanzania-only listings and TZS prices.
- Checkout methods: cash on delivery, NMB transfer, Vodacom Lipa and Mixx by Yas. Manual-transfer references are submitted for review; they are **not** automatically verified by a payment gateway.

## Seller commission

The final-hardening migration adds a **5% seller-paid commission** on each completed order item, calculated from the item subtotal and excluding delivery fees. It records commission as payable only after an order is completed and reverses it when the order is cancelled, returned or refunded. Admin reconciliation is manual; this does not implement automatic payment splitting or collection.

Apply `supabase/migrations/202612110001_final_commission_and_checkout_hardening.sql` in the Supabase SQL Editor **after the existing migrations through `202612100005_tanzania_only.sql`**. Review the SQL and confirm the deployed schema first. GitHub Actions does not apply database migrations.

## Build and signing

The GitHub Actions workflow builds both a signed Android APK and AAB, runs `flutter test`, verifies the package identity and validates both signatures. It builds on pushes to `main` and `release/**` branches, or by manual dispatch.

Required repository secrets:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

See [Android release signing setup](docs/ANDROID_SIGNING_SETUP.md). Preserve the same keystore for every future app update.

## Not yet production-complete

A successful build is not proof of a live production system. Before public launch, perform end-to-end tests using real buyer and seller accounts and verify Supabase Auth, RLS, Storage upload/read policies, seller approval, order status transitions and commission reconciliation.

There is no automated AzamPay/Pesapal/mobile-money gateway, escrow, payment split settlement, delivery-partner integration, live chat or complete in-app admin/moderation dashboard. Paid featured ads and charging for listings after the first five free posts are not yet activated. Do not advertise these as live features until implemented and tested.

The workflow does not change Supabase data or apply migrations.
