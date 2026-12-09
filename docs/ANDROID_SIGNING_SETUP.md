# SokoTena Android release signing

The Android CI workflow now supports a persistent release keystore. Until all four GitHub Actions secrets below are configured, CI deliberately builds a **testing-only APK** with the runner's temporary debug key. Do not use that APK to update an existing installation.

## Required repository secrets

In the GitHub repository, open **Settings → Secrets and variables → Actions → New repository secret** and add:

- `ANDROID_KEYSTORE_BASE64`: the complete Base64 encoding of the `sokotena-release.jks` keystore file (one line).
- `ANDROID_KEYSTORE_PASSWORD`: the keystore password.
- `ANDROID_KEY_ALIAS`: the key alias (for the example below, `sokotena`).
- `ANDROID_KEY_PASSWORD`: the key password.

Never commit the keystore, passwords, or Base64 content to the repository, an issue, or a chat message.

## Create the keystore (on a trusted computer)

Install a Java JDK, then run:

```bash
keytool -genkeypair -v -keystore sokotena-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias sokotena
base64 -w 0 sokotena-release.jks
```

Keep the original `sokotena-release.jks` and both passwords in a secure backup. Losing them can prevent future app updates. Add the Base64 output and the matching alias/passwords as the four repository secrets above.

## After secrets are configured

Run the **Build SokoTena Android APK and AAB** workflow from **Actions → Run workflow**. Check that the step **Configure persistent Android release signing (if secrets are set)** succeeds without the temporary-signing warning. Only then treat the APK/AAB as persistently signed release candidates.

The first persistent signing key will not match an earlier APK that was built on a fresh GitHub runner with a temporary debug key. Android may require uninstalling that earlier app before installing the first persistently signed APK. Online marketplace data stored in Supabase is separate from app-local data; app-local settings or unsynced drafts may be lost on uninstall.

The workflow does not modify Supabase or apply database migrations.
