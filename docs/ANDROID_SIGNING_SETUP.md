# SokoLink Android release signing

The Android GitHub Actions workflow requires a persistent release keystore and fails closed if any signing secret is missing. It verifies the APK and AAB signatures before uploading artifacts.

## Required repository secrets

In GitHub, open **Settings → Secrets and variables → Actions** and ensure these four repository secrets are configured:

- `ANDROID_KEYSTORE_BASE64`: Base64 encoding of the release keystore file, on one line.
- `ANDROID_KEYSTORE_PASSWORD`: keystore password.
- `ANDROID_KEY_ALIAS`: key alias.
- `ANDROID_KEY_PASSWORD`: key password.

Never commit the keystore, passwords, or Base64 content to the repository, an issue, or a chat message.

## Back up the signing key

Keep the original keystore and both passwords in a secure backup. The same persistent key must sign every future update. Losing it can prevent Android users from updating the installed app.

If the existing production APK was signed with a different key, Android may require uninstalling that earlier app before installing the new key-signed version. App-local settings or unsynced drafts may be lost on uninstall; Supabase-hosted accounts and listings are separate.

The workflow does not modify Supabase or apply database migrations.
