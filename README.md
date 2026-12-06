# SokoTena Android MVP source

Flutter marketplace MVP for Tanzania, owned by AUTOMAN BEY COMPANY LIMITED.

## Included in this MVP
- Flutter mobile UI for Android.
- English, Kiswahili, French and Arabic UI translations.
- Arabic right-to-left layout.
- Demo listings, search, category shortcuts, saved items and add-listing form.
- Direct Deal / planned In-app Checkout explanation.

## Build the APK using GitHub Actions
1. Create a GitHub repository and upload the contents of this folder.
2. Open the repository's **Actions** tab.
3. Run **Build SokoTena Android APK** (or push to `main`).
4. When it completes, download the artifact named **SokoTena-Android-APK**.
5. Extract it; it contains `app-release.apk`. Transfer it to your Android phone and install it.

## Build status
The APK has NOT been built in this workspace because Flutter SDK and Android SDK are not installed here. The included workflow can build it on GitHub Actions, but an APK only exists after that workflow succeeds.

## Not production-ready yet
No backend/database, cloud image storage, real registration/OTP, live chat, payment provider, escrow, delivery partner, tracking, or admin/moderation dashboard is connected. Demo listings are local sample data only. Tanzanian legal and provider approvals must be completed before processing real payments.