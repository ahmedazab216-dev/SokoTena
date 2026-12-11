# SokoLink Android marketplace

SokoLink is a Tanzania-focused Flutter marketplace owned by **AUTOMAN BEY COMPANY LIMITED**.

## App capabilities

- Android application ID: `com.automanbey.sokotena`.
- English, Kiswahili, French and Arabic interface options.
- Browse, search, categories, saved items and shopping cart.
- Email/password registration and sign-in through Supabase Auth.
- Shared product listings, seller profiles, orders and Supabase Storage media.
- Listing form supports up to 10 photos and an optional video (the app picker targets a maximum of 60 seconds).
- Publishing requires an authenticated account whose profile role is `seller`, `admin` or `owner`.
- Tanzania-only listings and TZS prices.
- Checkout methods: cash on delivery, NMB transfer, Vodacom Lipa and Mixx by Yas. Manual-transfer references are submitted for review; they are **not** automatically verified by a payment gateway.

## Public Android download

After the next successful main-branch release, customers can install SokoLink using this stable link:

[Download SokoLink for Android](https://github.com/ahmedazab216-dev/SokoTena/releases/latest/download/app-release.apk)

## Seller commission

The approved seller commission is **5% of the product subtotal**, excluding delivery. The app records the commission in the seller-commission ledger when an eligible order is completed; administrators reconcile collection manually only after the company has actually received the money. This is **not** an automatic payment-gateway deduction or an escrow service. Apply the commission migration only if it is not already recorded in Supabase migration history.

## Database setup

Supabase SQL migrations are stored in `supabase/migrations/`. Apply only the migrations that are not already recorded in Supabase migration history, in chronological order. The latest checkout and commission proposal is `202612110001_final_commission_and_checkout_hardening.sql`. GitHub Actions builds the app but does not apply database migrations.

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
