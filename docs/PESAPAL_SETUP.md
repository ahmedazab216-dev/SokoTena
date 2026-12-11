# Enable Pesapal checkout for SokoLink

The app integration is prepared for Pesapal's hosted checkout. It does not collect real money until the database migration, Edge Functions, and merchant credentials are configured.

## 1. Apply the database migration

In the Supabase project used by SokoLink, open **SQL Editor** and run the complete file:

`supabase/migrations/202612110001_pesapal_checkout.sql`

This adds the Pesapal order method, private transaction record, and a database guard that rejects attempts by app clients to mark orders paid.

## 2. Deploy the Edge Functions

Install and sign in to the Supabase CLI, link the project, then from the repository root run:

```sh
supabase link --project-ref iwduulyrenqssxxiseix
supabase functions deploy pesapal-checkout
supabase functions deploy pesapal-notify --no-verify-jwt
```

The notify endpoint must be publicly reachable because Pesapal calls it. It independently verifies each transaction with Pesapal before updating the order.

## 3. Get a Pesapal merchant account and configure credentials

Complete Pesapal Tanzania's business onboarding and obtain API credentials. Keep the consumer key and secret private; enter them only as Supabase function secrets, never in the app or a chat:

```sh
supabase secrets set PESAPAL_CONSUMER_KEY='your-key' PESAPAL_CONSUMER_SECRET='your-secret' PESAPAL_BASE_URL='https://cybqa.pesapal.com/pesapalv3'
```

Use the sandbox URL first. After Pesapal approves the merchant account for live collections, change `PESAPAL_BASE_URL` to `https://pay.pesapal.com/v3` and set the live credentials.

## 4. Register the Pesapal IPN URL

Register this URL with Pesapal as an IPN endpoint:

`https://iwduulyrenqssxxiseix.supabase.co/functions/v1/pesapal-notify`

Save the IPN ID returned by Pesapal as the Supabase secret:

```sh
supabase secrets set PESAPAL_IPN_ID='the-ipn-id-returned-by-pesapal'
```

The app's payment-return URL is handled separately by the same function and returns to the SokoLink Android app after Pesapal's hosted checkout.

## 5. Build and publish a new APK

Build a new Android release from the branch after merging it into the release branch. The APK currently shared to customers will not gain this payment flow by itself. Start with a sandbox transaction, confirm the order changes only after Pesapal verification, and switch to live credentials only after merchant approval.

## What the owner needs to provide/do

- Complete Pesapal Tanzania merchant onboarding and supply company verification documents directly to Pesapal.
- Obtain sandbox credentials and the registered IPN ID, then add them to Supabase secrets as above.
- Apply the SQL migration and deploy both functions with the Supabase CLI.
- After sandbox verification and Pesapal live approval, replace the sandbox credentials/base URL with live values and build/publish the updated APK.

Never paste payment-provider secrets into source code, GitHub issues, or chat.
