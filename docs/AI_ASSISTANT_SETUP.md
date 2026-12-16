# SokoTena AI assistant setup

The app includes a visible AI Help screen and optional AI reply suggestions in product and order chats. Suggestions are placed in the message composer for the user to review; the app does not send AI-generated text automatically.

## Required one-time secret

1. Create an API key in the OpenAI Platform: https://platform.openai.com/api-keys
2. Open the SokoTena Supabase Edge Function secrets page: https://supabase.com/dashboard/project/iwduulyrenqssxxiseix/functions/secrets
3. Add a secret named `OPENAI_API_KEY` and paste the key into the Supabase secret value field.
4. Do not put this key in Flutter, GitHub source files, screenshots, or customer messages.
5. Optional: add `OPENAI_MODEL` with a model enabled for the Responses API. The current function default is `gpt-6.3-astra`; setting `OPENAI_MODEL` overrides it.

The Edge Function `sokotena-ai-assistant` is deployed with JWT verification enabled and checks the signed-in Supabase user before calling the OpenAI Responses API.

## What the assistant can do

- Answer common buyer and seller questions in English, Kiswahili, Arabic and French.
- Help users understand listing, order, delivery and account flows.
- Help customers prepare complaints and identify issues that need human support.
- Draft suggested replies in product and order chats. The sender must review and press Send.

## Important launch checks

- Add the `OPENAI_API_KEY` secret before expecting AI replies.
- Test AI Help with a signed-in test account in all four languages.
- Test reply suggestions in both product chat and order chat.
- Route fraud, payment disputes, threats, refunds and account-security cases to human support.
- Monitor OpenAI API usage and set appropriate spending limits.
