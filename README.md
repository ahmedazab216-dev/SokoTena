# SokoLink Android marketplace

SokoLink is a Tanzania-focused Flutter marketplace owned by **AUTOMAN BEY COMPANY LIMITED**.

## App capabilities

- Android application ID: `com.automanbey.sokotena`.
- English, Kiswahili, French and Arabic interface options.
- Browse, search, categories, saved items and shopping cart.
- Email/password registration and sign-in through Supabase Auth.
- Shared product listings, seller profiles, orders and Supabase Storage media.
- Notification inbox and realtime Android alerts for new customer registrations, orders, seller sales, order/payment status changes, seller applications, commission events and customer support updates (requires the notification SQL migration).
- Listing form supports up to 10 photos and an optional video (the app picker targets a maximum of 60 seconds).
- Customers can publish a one-time listing without becoming permanent sellers; ongoing seller tools remain subject to the app's seller-role and approval rules.
- Tanzania-only listings and TZS prices.
- Cash on delivery is **not offered**. Checkout displays only the manual payment methods configured in the app. Payment references, where requested, are reviewed manually and are **not** automatically verified by a payment gateway; SokoLink does not hold customer funds.

## Public Android download

After the next successful main-branch release, customers can install SokoLink using this stable link:

[Download SokoLink for Android](https://github.com/ahmedazab216-dev/SokoTena/releases/latest/download/app-release.apk)

## Seller commission

The approved seller commission is **5% of the product subtotal**, excluding delivery. The app records the commission in the seller-commission ledger when an eligible order is completed; administrators reconcile collection manually only after the company has actually received the money. This is **not** an automatic payment-gateway deduction or an escrow service. Apply the commission migration only if it is not already recorded in Supabase migration history.

## Notifications setup

Apply `supabase/migrations/202612120003_notifications_inbox_realtime.sql` in the Supabase SQL Editor after the existing migrations. It creates a private per-user notification inbox and database triggers for orders, seller applications and customer reports. The app shows saved notifications in its inbox and posts Android notifications while it is running and connected to Supabase Realtime. Android 13+ notification permission is requested by the app. **Background push while the app is force-closed is not confirmed as operational** until the Firebase service-account secret, webhook secret and Database Webhook are configured and delivery is tested. Never place an FCM service-account key in the mobile app or repository.

## Database setup

Supabase SQL migrations are stored in `supabase/migrations/`. Apply only the migrations that are not already recorded in Supabase migration history, in chronological order. The latest checkout and commission proposal is `202612110001_final_commission_and_checkout_hardening.sql`. GitHub Actions builds the app but does not apply database migrations.

## Build and signing

The GitHub Actions workflow builds both a signed Android APK and AAB, runs `flutter test`, verifies the package identity and validates both signatures. It runs only when manually dispatched from GitHub Actions. The release workflow does not start on ordinary pushes or pull requests.

Required repository secrets:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

See [Android release signing setup](docs/ANDROID_SIGNING_SETUP.md). Preserve the same keystore for every future app update.

## Not yet production-complete

A successful build is not proof of a live production system. Before public launch, perform end-to-end tests using real buyer and seller accounts and verify Supabase Auth, RLS, Storage upload/read policies, seller approval, order status transitions and commission reconciliation.

There is no automated mobile-money gateway, escrow, payment split settlement, delivery-partner integration, or live chat. Notification delivery while the app is open uses Supabase Realtime and Android local notifications. Push delivery while the app is fully closed requires a configured Firebase project/FCM credentials and server-side sender; it is not enabled by this source-only change. Paid featured ads and charging for listings after the first five free posts are not yet activated. Do not advertise these as live features until implemented and tested.

The workflow does not change Supabase data or apply migrations.
