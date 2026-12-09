# SokoTena Android marketplace

SokoTena is a Flutter Android marketplace project owned by **AUTOMAN BEY COMPANY LIMITED**. The current app is an MVP connected to a Supabase backend when built with the configured public Supabase URL and publishable key.

## Current app capabilities

- Android app identity: `com.automanbey.sokotena`.
- English, Kiswahili, French and Arabic interface options.
- Marketplace browsing, search, categories, saved items and shopping cart.
- Email/password account creation and sign-in through Supabase Auth.
- Online product listing and order retrieval through Supabase.
- Listing form supports up to 10 photos and an optional video up to 60 seconds.
- Listing publication requires an authenticated account with an approved `seller` or `admin` profile role.
- Orders use the database order-placement function and currently show **cash on delivery**; no live card/mobile-money payment gateway is integrated.
- Product and order media use Supabase Storage.

## Build with GitHub Actions

1. Open the repository's **Actions** tab.
2. Run **Build SokoTena Android APK and AAB**, or push a change to `main`.
3. Download the `SokoTena-Android-APK` artifact and extract `app-release.apk` for Android device testing.
4. The workflow now requires the persistent release keystore and verifies both APK and AAB signatures before uploading artifacts.

The workflow runs `flutter test`, verifies the Android application ID and namespace, builds both APK and AAB, and checks their release signatures. Its build number is derived from the GitHub Actions run number.

## Persistent release signing

The workflow requires all four GitHub Actions repository secrets and fails closed if any are missing. The APK and AAB signatures are verified before artifact upload:

- `ANDROID_KEYSTORE_BASE64`
- `ANDROID_KEYSTORE_PASSWORD`
- `ANDROID_KEY_ALIAS`
- `ANDROID_KEY_PASSWORD`

See [Android release signing setup](docs/ANDROID_SIGNING_SETUP.md). Keep the keystore and passwords private and backed up. The same persistent signing key must be used for future updates.

## Backend and production limitations

The app uses the configured Supabase project for authentication, product data, order data and media storage. A successful build does **not** prove that production authentication, database policies, storage policies, seller approval, or order processing have been verified against live accounts. These need an end-to-end test.

The current checkout supports cash on delivery only. A mobile-money/card payment provider, escrow, delivery partner integration, live chat, customer-facing seller approval flow, and full admin/moderation dashboard are not yet implemented. Legal, payment-provider and operational approvals must be completed before processing real payments.

The CI workflow does not apply database migrations or change the Supabase database.
