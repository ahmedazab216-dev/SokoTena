# SokoTena Supabase setup

This project uses Supabase for customer/seller authentication, shared listings, product photos, orders and private order-photo attachments.

## 1. Create the project
Create a Supabase project for SokoTena in the Supabase dashboard. Keep the database password private; the mobile app does not need it.

## 2. Create the database (mobile-friendly links)
Open the [SokoTena Supabase SQL Editor](https://supabase.com/dashboard/project/iwduulyrenqssxxiseix/sql/new) while signed in to the project. Open the [complete migration SQL file](https://raw.githubusercontent.com/ahmedazab216-dev/SokoTena/main/supabase/migrations/202612070001_initial_marketplace.sql), copy all of its contents, paste into a new SQL Editor query, and tap **Run**. This is a required one-time activation step; a GitHub APK build cannot execute SQL inside the user's private Supabase project.

The migration creates profiles, products, orders and order items, row-level security policies, product-photo and private order-photo buckets, and a database function that calculates order totals from current database prices.

## 2A. Apply the security hardening migration

After the initial migration, open the [Supabase SQL Editor](https://supabase.com/dashboard/project/iwduulyrenqssxxiseix/sql/new) and run the complete contents of [202612070002_security_hardening.sql](https://raw.githubusercontent.com/ahmedazab216-dev/SokoTena/main/supabase/migrations/202612070002_security_hardening.sql). This removes broad seller order-row updates and blocks direct client insertion of both order headers and order items; all order creation remains through the trusted database function.

## 2B. Enable multiple listing photos and videos

After migrations 001 and 002, run the complete contents of [202612070003_listing_media.sql](https://raw.githubusercontent.com/ahmedazab216-dev/SokoTena/main/supabase/migrations/202612070003_listing_media.sql) in the same SQL Editor. This adds the listing photo array, optional video URL, item condition, and the Storage size/type limits used by the current listing screen.

## 3. Enable email sign-in
In [Supabase Authentication settings](https://supabase.com/dashboard/project/iwduulyrenqssxxiseix/auth/providers), make sure **Email** sign-in is enabled. The Android app now uses email address + password; it no longer sends SMS codes and does not require Twilio.

For initial testing, email confirmation may be disabled in the Email provider settings so a new account can sign in immediately. For public launch, use a properly configured SMTP service and enable email confirmation so customers can verify their addresses. Do not place SMTP credentials in the app or GitHub.

New sign-ups receive the customer role by default. Seller/admin roles must be assigned by the company through a trusted administrative process. A public mobile client must never promote its own account.

After the owner has signed in once, approve the company's seller account from the Supabase SQL Editor using the owner's exact email address:

```sql
update public.profiles p
set role = 'seller'
from auth.users u
where p.id = u.id
  and lower(u.email) = lower('OWNER_EMAIL@example.com');
```

Replace the example with the verified company email address. Do not grant `admin` to ordinary sellers.

## 4. App connection values
In **Project Settings → API**, copy the Project URL and anon/publishable public key. These are intended for the mobile client. Never put the database password, service_role key, or secret API keys in the app or GitHub source.

The Flutter app accepts `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_ANON_KEY=...`.

## Current status
The Flutter app uses Supabase email/password sign-in and account creation; SMS/Twilio OTP methods are not part of the app login flow. Password recovery and email-confirmation callbacks use the `sokolink://login-callback/` deep link. Listing creation requires at least one real photo, supports up to 10 photos and one optional video (up to 60 seconds), and retries media uploads up to three times. Each uploaded media file must be 15 MB or smaller, matching the current Supabase Storage bucket limit. Shared product publishing remains inactive until migrations 001, 002 and 003 have been applied to the Supabase project and Email Auth is enabled. The Android build receives the Project URL and public publishable key from the GitHub Actions workflow. Payment gateways and delivery integrations are separate later steps.

## Marketplace AI features

The authenticated `sokolink-marketplace-ai` Edge Function supports photo-based listing drafts and natural-language search parsing. Configure the Edge Function secrets `OPENAI_API_KEY` and, optionally, `OPENAI_MODEL` (default: `gpt-6.3-astra`). The function requires a valid signed-in user JWT. It does not publish listings or change prices: sellers review and edit AI drafts before publishing. AI photo drafting currently accepts up to three JPG, PNG or WebP photos, each under 4 MiB. Search parsing returns filters for the existing Tanzania marketplace search UI.

The app also runs conservative on-device scam-warning heuristics for listing text and chat messages. These warnings are not fraud determinations and never automatically ban users or remove content. Existing phone/email/external-link chat restrictions remain in place.

The seller reply assistant and buyer question drafting use the existing `sokotena-ai-assistant` function and require the same `OPENAI_API_KEY` secret.

Bundle discounts across multiple products from one seller are not yet enabled: the current order RPC calculates totals from stored product prices and has no trusted bundle-discount contract. A database migration and server-side atomic price validation are required before this can be enabled safely. Do not apply any migration to the live project until it has been reviewed and tested in a staging database.
