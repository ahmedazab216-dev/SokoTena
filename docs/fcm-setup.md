# SokoLink background push setup

The Android app and server-side sender are prepared, but delivery remains disabled until the Firebase project credentials and Supabase webhook are configured.

## 1. Firebase Android app

1. In Firebase Console, create/select the SokoLink project.
2. Add an Android app with package name `com.automanbey.sokotena`.
3. Download that app's `google-services.json`.
4. In GitHub, open **Settings → Secrets and variables → Actions → New repository secret**.
5. Create `FIREBASE_ANDROID_CONFIG_JSON` and paste the complete contents of `google-services.json`. Do not commit this file to the repository.

The Android build workflow will install the file temporarily and enable Firebase Messaging only when this secret exists.

## 2. Run the device-token migration

After merging this branch, run the complete file below once in Supabase SQL Editor:

`supabase/migrations/202612120004_push_device_tokens.sql`

It creates a private per-user token registry and a service-role-only delivery ledger. It does not change payments or commission approvals.

## 3. Firebase service account secret

In Firebase Console → Project settings → Service accounts, generate a private key JSON for the Firebase Admin SDK.

In Supabase Dashboard → Edge Functions → Secrets, add:
- `FCM_SERVICE_ACCOUNT_JSON`: the complete service-account JSON contents.
- `PUSH_WEBHOOK_SECRET`: a long random secret generated for this webhook.

Never put the service-account JSON or private key in GitHub source, the APK, or this chat. Supabase automatically provides `SUPABASE_URL` and `SUPABASE_SERVICE_ROLE_KEY` to Edge Functions.

## 4. Deploy the Edge Function

From a trusted terminal with Supabase CLI authenticated to this project:

```sh
supabase functions deploy send-push-notification --project-ref iwduulyrenqssxxiseix --no-verify-jwt
```

The function is configured for a secret-authenticated database webhook; the request must include header `x-sokolink-webhook-secret` with the exact `PUSH_WEBHOOK_SECRET` value.

## 5. Create the Database Webhook

In Supabase Dashboard → Database → Webhooks, create an HTTP POST webhook:
- Table: `public.user_notifications`
- Event: INSERT
- URL: `https://iwduulyrenqssxxiseix.supabase.co/functions/v1/send-push-notification`
- Header: `x-sokolink-webhook-secret: <the PUSH_WEBHOOK_SECRET value>`
- Payload: the standard database webhook row payload.

The function sends generic wording for payment and commission alerts so sensitive details are not exposed on the lock screen. It skips already-delivered notification/device pairs and removes invalid FCM tokens.

## 6. Final device checks

Test a real Android phone for foreground, background, force-closed, sign-out/sign-in, token refresh, and multiple devices. Android notification permission must be allowed. Do not treat push as production-ready until these tests pass.
