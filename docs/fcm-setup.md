# SokoLink background push setup

The Android FCM client configuration is already included in this branch at
`android/app/google-services.json` and the workflow detects it automatically.
It matches the Android package `com.automanbey.sokotena`. The file contains
client configuration only; it is not the Firebase Admin service-account key.

FCM delivery is not active until the device-token migration, server secrets,
Edge Function, and Database Webhook are configured and tested.

## 1. Firebase Android app configuration

The current `google-services.json` is committed in the feature branch, so no
GitHub secret is required for this build. If the Firebase Android client
configuration is rotated later, update the file in the repository or use the
protected GitHub Actions secret `FIREBASE_ANDROID_CONFIG_JSON` to inject the
replacement during build. Restrict the Firebase API key to the Android app
(package name and signing certificate fingerprints) where applicable.

## 2. Run the device-token migration

After merging this branch, run the complete file below once in Supabase SQL Editor:

`supabase/migrations/202612120004_push_device_tokens.sql`

It creates a private per-user token registry and a service-role-only delivery
ledger. It does not change payments or commission approvals.

## 3. Firebase service account secret

In Firebase Console → Project settings → Service accounts, generate a private
key JSON for the Firebase Admin SDK.

In Supabase Dashboard → Edge Functions → Secrets, add:
- `FCM_SERVICE_ACCOUNT_JSON`: the complete service-account JSON contents.
- `PUSH_WEBHOOK_SECRET`: a new long random secret generated for this webhook.

Also store the exact same `PUSH_WEBHOOK_SECRET` value in Supabase Vault under the name `PUSH_WEBHOOK_SECRET`. Do not put the secret in GitHub source, SQL migration text, or chat. The pending security migration reads the webhook header value from Vault at runtime instead of embedding credentials in the database trigger. Configure both locations before applying that migration.

Never put the service-account JSON, private key, or Supabase secret key in GitHub source, the APK,
or this chat. Confirm the service account belongs to Firebase project
`soko-link-30a6d`. Supabase automatically provides `SUPABASE_URL`. Create a new
Supabase Secret API key (`sb_secret_...`) in Settings → API Keys and add it to
Edge Function secrets as `SUPABASE_SECRET_KEY`. The push and AI moderation
functions use this server-only key for privileged database operations.

## 4. Deploy the Edge Function

From a trusted terminal with Supabase CLI authenticated to this project:

```sh
supabase functions deploy send-push-notification --project-ref iwduulyrenqssxxiseix --no-verify-jwt
```

The function is configured for a secret-authenticated database webhook; the
request must include header `x-sokolink-webhook-secret` with the exact
`PUSH_WEBHOOK_SECRET` value. The replacement database trigger sends only this
Vault-backed webhook secret; it does not send a static service-role bearer token.

## 5. Create the Database Webhook

In Supabase Dashboard → Database → Webhooks, create an HTTP POST webhook:
- Table: `public.user_notifications`
- Event: INSERT
- URL: `https://iwduulyrenqssxxiseix.supabase.co/functions/v1/send-push-notification`
- Header: `x-sokolink-webhook-secret: <the PUSH_WEBHOOK_SECRET value>`
- Payload: the standard database webhook row payload.

The function sends generic wording for payment and commission alerts so
sensitive details are not exposed on the lock screen. It skips already-sent
notification/device pairs and removes invalid FCM tokens.

## 6. Final device checks

Test a real Android phone for foreground, background, force-closed,
sign-out/sign-in, token refresh, and multiple devices. Android notification
permission must be allowed. Do not treat push as production-ready until these
tests pass.


## 7. Credential rotation before production

The currently installed database webhook trigger contains a long-lived legacy
`service_role` API token and a static webhook secret in its trigger arguments.
Treat that legacy service-role token as exposed. The pending migration removes
both values from trigger metadata and reads the webhook secret from Vault.
Before production release, create a new Supabase Secret API key (`sb_secret_...`),
store it in Edge Function secrets as `SUPABASE_SECRET_KEY`, deploy and test the
push and AI moderation functions, then deactivate the legacy `service_role`
API key in Settings → API Keys after checking that no other backend still uses it.
The Android app already uses a publishable key, so this server-key replacement
does not require embedding a secret in the APK. Apply the pending Vault-backed
trigger migration only after the new `PUSH_WEBHOOK_SECRET` is present in both
Vault and Edge Function secrets.
