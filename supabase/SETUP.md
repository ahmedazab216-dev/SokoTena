# SokoTena Supabase setup

This project uses Supabase for customer/seller authentication, shared listings, product photos, orders and private order-photo attachments.

## 1. Create the project
Create a Supabase project for SokoTena in the Supabase dashboard. Keep the database password private; the mobile app does not need it.

## 2. Create the database
Open **SQL Editor**, create a new query, paste the complete contents of `migrations/202612070001_initial_marketplace.sql`, and run it.

The migration creates profiles, products, orders and order items, row-level security policies, product-photo and private order-photo buckets, and a database function that calculates order totals from current database prices.

## 3. Enable phone sign-in
In **Authentication → Providers → Phone**, enable Phone. Configure an SMS provider supported by Supabase and verify its sender settings. Test SMS delivery before enabling real customer registration. SMS provider charges may apply.

New sign-ups receive the customer role by default. Seller/admin roles must be assigned by the company through a trusted administrative process. A public mobile client must never promote its own account.

## 4. App connection values
In **Project Settings → API**, copy the Project URL and anon/publishable public key. These are intended for the mobile client. Never put the database password, service_role key, or secret API keys in the app or GitHub source.

The Flutter app accepts `--dart-define=SUPABASE_URL=...` and `--dart-define=SUPABASE_ANON_KEY=...`.

## Current status
The database migration and Flutter connection foundation are prepared in GitHub, but they are not active until the migration is run in a real Supabase project and its Project URL/public key are supplied to the Android build. Phone OTP requires SMS provider setup. Payment gateways and delivery integrations are separate later steps.
