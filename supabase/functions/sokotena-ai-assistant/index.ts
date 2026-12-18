import { createClient } from "npm:@supabase/supabase-js@2";

const cors = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

Deno.serve(async (req) => {
  if (req.method === "OPTIONS") return new Response("ok", { headers: cors });
  const respond = (body: Record<string, unknown>, status = 200) =>
    new Response(JSON.stringify(body), { status, headers: { ...cors, "Content-Type": "application/json" } });
  if (req.method !== "POST") return respond({ error: "Method not allowed" }, 405);

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
  const providerKey = Deno.env.get("OPENAI_API_KEY");
  if (!supabaseUrl || !anonKey) return respond({ error: "Support service is not configured." }, 503);
  if (!providerKey) return respond({ error: "AI provider key is not configured. Please contact SokoTena support." }, 503);
  if (!providerKey.trim().startsWith("sk-") || providerKey.trim().length < 30) {
    console.error("SokoTena AI assistant provider key is missing or still a placeholder.");
    return respond({ error: "AI assistant is not activated yet: the OpenAI API key must be configured in Supabase." }, 503);
  }

  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return respond({ error: "Please sign in to use the assistant." }, 401);
  const supabase = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: authorization } } });
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) return respond({ error: "Your session has expired. Please sign in again." }, 401);

  let body: { messages?: Array<{ role?: string; content?: string }> };
  try { body = await req.json(); } catch { return respond({ error: "Invalid request." }, 400); }
  const messages = Array.isArray(body.messages) ? body.messages.slice(-12) : [];
  const clean = messages
    .filter((m) => (m.role === "user" || m.role === "assistant") && typeof m.content === "string")
    .map((m) => ({ role: m.role as "user" | "assistant", content: (m.content ?? "").trim().slice(0, 1800) }))
    .filter((m) => m.content.length > 0);
  if (!clean.length) return respond({ error: "Write a message first." }, 400);

  const system = `You are SokoTena's customer-help assistant for a Tanzania used-goods marketplace.
Reply in the same language as the latest user message. Support English, Kiswahili, Arabic and French.
Help with registration, buying, selling, listings, photos/videos, product searches, orders, payment questions, delivery, account safety and complaints.
Be warm, concise, practical and honest. Never claim you changed an account, issued a refund, verified payment, contacted a seller or resolved a complaint.
For complaints, acknowledge the issue, help the user prepare a report and direct fraud, payment disputes, threats or safety matters to human support.
Never request passwords, one-time verification codes, full bank/card details or secret keys.
Do not invent fees, policies, order status or seller verification. If a policy detail is unknown, say human support must confirm it.
You may draft suggested buyer/seller replies, but the user must review them before sending.`;

  try {
    const response = await fetch("https://api.openai.com/v1/responses", {
      method: "POST",
      headers: { "Authorization": `Bearer ${providerKey}`, "Content-Type": "application/json" },
      body: JSON.stringify({
        model: (Deno.env.get("OPENAI_MODEL") ?? "gpt-4.1-mini").trim() || "gpt-4.1-mini",
        instructions: system,
        input: clean,
        max_output_tokens: 650,
        store: false,
      }),
      signal: AbortSignal.timeout(25_000),
    });
    const result = await response.json().catch(() => ({}));
    if (!response.ok) {
      console.error("AI provider error", response.status, result?.error?.type ?? "unknown");
      return respond({ error: "The assistant is temporarily unavailable. Please try again later." }, 502);
    }
    const reply = typeof result?.output_text === "string"
      ? result.output_text
      : (result?.output ?? [])
          .filter((item: { type?: string }) => item.type === "message")
          .flatMap((item: { content?: Array<{ type?: string; text?: string }> }) => item.content ?? [])
          .filter((item: { type?: string }) => item.type === "output_text")
          .map((item: { text?: string }) => item.text ?? "")
          .join("\n");
    if (typeof reply !== "string" || !reply.trim()) return respond({ error: "The assistant returned an empty reply." }, 502);
    return respond({ reply: reply.trim() });
  } catch (error) {
    console.error("AI assistant request failed", error);
    return respond({ error: "The assistant is temporarily unavailable." }, 502);
  }
});
