# SokoLink email confirmation deep link

The Android app returns from Supabase email confirmation through `sokolink://login-callback/`.

In Supabase Dashboard, open Authentication → URL Configuration → Redirect URLs and add this exact URL:

`sokolink://login-callback/`

Keep the existing Site URL unchanged unless a real public website is configured. New account sign-up requests use this mobile redirect URL. The Android build registers the `sokolink://login-callback` intent filter, and the app exchanges the returned PKCE callback URL for a Supabase session.

Do not share email verification links or their token values. They are temporary and account-specific.
