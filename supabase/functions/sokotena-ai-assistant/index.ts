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

  const authorization = req.headers.get("Authorization") ?? "";
  if (!authorization.startsWith("Bearer ")) return respond({ error: "Please sign in to use the assistant." }, 401);
  const supabase = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: authorization } } });
  const { data: { user }, error: authError } = await supabase.auth.getUser();
  if (authError || !user) return respond({ error: "Your session has expired. Please sign in again." }, 401);

  let body: { mode?: string; query?: string; messages?: Array<{ role?: string; content?: string }> };
  try { body = await req.json(); } catch { return respond({ error: "Invalid request." }, 400); }

  // Local, zero-OpenAI price comparison. RLS limits visible rows to public,
  // approved, active Tanzania listings; no seller identifiers are selected.
  if (body.mode === "price_compare") {
    const rawQuery = typeof body.query === "string" ? body.query.trim().slice(0, 160) : "";
    const cleaned = rawQuery
      .replace(/help me (choose|set|find|understand).{0,35}(price|pricing)?/ig, " ")
      .replace(/(what is|what's|how much|fair price|asking price|price for|bei ya|gharama ya|thamani ya|سعر|السعر|بكام|كم سعر)/ig, " ")
      .replace(/[^\p{L}\p{N} ]/gu, " ").replace(/\s+/g, " ").trim();
    if (cleaned.length < 2) {
      return respond({ reply: "اكتب اسم المنتج أو الموديل وحالته حتى أقارنه بالمنتجات المنشورة في تنزانيا.", source: "local_market_data", comparison_count: 0 });
    }
    const db = createClient(supabaseUrl, anonKey, { global: { headers: { Authorization: authorization } } });
    const ignored = new Set(["i","me","my","the","a","an","is","are","for","to","of","and","in","on","with","have","uploaded","photos","photo","product","products","tanzanian","shillings","tzs","price","fair","asking","help","choose","tell","what","how","much","name","model","condition","age","location","please","can","you","listing","workflow","ask","needed","if"]);
    const words = cleaned.split(" ").filter((word) => word.length >= 2 && !ignored.has(word.toLowerCase())).slice(0, 4);
    const productTokens = words.filter((word) => !["new", "brand", "unused", "used", "second", "hand", "pre", "owned"].includes(word.toLowerCase()));
    if (!productTokens.length) return respond({ reply: "اكتب اسم المنتج أو الماركة والموديل، ثم اذكر هل هو جديد أم مستعمل، لأقارن المنتجات المناسبة في تنزانيا.", source: "local_market_data", comparison_count: 0 });
    const matched = new Map<string, { id: string; name: string; category: string | null; price_tzs: number | null; condition: string | null }>();
    const searchTerms = [cleaned, words[0]].filter((value, index, list) => value.length >= 2 && list.indexOf(value) === index);
    for (const term of searchTerms) {
      const safe = term.replace(/[%,_()\\]/g, "").slice(0, 100);
      if (!safe) continue;
      const { data, error } = await db.from("products")
        .select("id,name,category,price_tzs,condition")
        .eq("country_code", "TZ").eq("is_active", true).eq("moderation_status", "approved")
        .ilike("name", `%${safe}%`).not("price_tzs", "is", null)
        .gt("price_tzs", 0).limit(100);
      if (error) {
        console.error("Local price comparison query failed", error.message);
        return respond({ error: "تعذر قراءة أسعار السوق حالياً. حاول مرة أخرى." }, 503);
      }
      for (const row of data ?? []) matched.set(row.id, row as { id: string; name: string; category: string | null; price_tzs: number | null; condition: string | null });
      if (matched.size >= 100 || (matched.size >= 3 && term === cleaned)) break;
    }
    // A brand-only fallback must never broaden a model-specific comparison.
    // Keep only listings whose names contain every meaningful product/model token.
    const rows = [...matched.values()]
      .filter((row) => productTokens.every((token) => row.name.toLowerCase().includes(token.toLowerCase())))
      .slice(0, 100);
    if (rows.length === 0) {
      return respond({ reply: "لم أجد منتجات منشورة ومطابقة بما يكفي لهذا الاسم في سوق تنزانيا حالياً. جرّب كتابة اسم أو موديل أقصر، ولن أخمّن سعراً من خارج بيانات التطبيق.", source: "local_market_data", comparison_count: 0 });
    }
    const prices = rows.map((row) => Number(row.price_tzs)).filter((price) => Number.isSafeInteger(price) && price > 0).sort((a,b) => a-b);
    if (!prices.length) return respond({ reply: "وجدت منتجات مطابقة لكن لا تتوفر لها أسعار صالحة للمقارنة.", source: "local_market_data", comparison_count: 0 });
    const conditions = [...new Set(rows.map((row) => row.condition).filter((value): value is string => !!value))];
    const conditionCounts = new Map<string, number>();
    const categoryCounts = new Map<string, number>();
    for (const row of rows) {
      if (row.condition) conditionCounts.set(row.condition, (conditionCounts.get(row.condition) ?? 0) + 1);
      if (row.category) categoryCounts.set(row.category, (categoryCounts.get(row.category) ?? 0) + 1);
    }
    const requestedCondition = /\b(new|brand new|unused)\b/i.test(rawQuery) ? "new"
      : /\b(used|second hand|pre-owned)\b/i.test(rawQuery) ? "used" : null;
    const condition = requestedCondition ?? [...conditionCounts.entries()].sort((a,b) => b[1]-a[1])[0]?.[0] ?? null;
    const category = [...categoryCounts.entries()].sort((a,b) => b[1]-a[1])[0]?.[0] ?? "غير محددة";
    const comparableRows = rows.filter((row) => {
      const rowCondition = (row.condition ?? "").toLowerCase();
      const matchesCondition = !condition || (condition.toLowerCase() === "new"
        ? rowCondition.includes("new") || rowCondition.includes("unused")
        : condition.toLowerCase() === "used" ? rowCondition.includes("used") || rowCondition.includes("second") || rowCondition.includes("pre")
        : row.condition === condition);
      return matchesCondition && (!category || row.category === category);
    });
    const comparablePrices = comparableRows.map((row) => Number(row.price_tzs))
      .filter((price) => Number.isSafeInteger(price) && price > 0).sort((a,b) => a-b);
    if (!comparablePrices.length) return respond({ reply: "لم تتوفر عينة كافية للمقارنة بعد مطابقة الفئة والحالة.", source: "local_market_data", comparison_count: 0 });
    const median = comparablePrices.length % 2 ? comparablePrices[(comparablePrices.length - 1) / 2]
      : Math.round((comparablePrices[comparablePrices.length/2-1] + comparablePrices[comparablePrices.length/2]) / 2);
    const min = comparablePrices[0], max = comparablePrices[comparablePrices.length - 1];
    const money = (value: number) => new Intl.NumberFormat("en-TZ", { maximumFractionDigits: 0 }).format(value);
    const reply = `مقارنة أسعار من منتجات SokoLink المنشورة فعلياً في تنزانيا:\nالفئة الأكثر ظهوراً: ${category}\nالنطاق السعري: ${money(min)} – ${money(max)} TZS\nالسعر الوسيط: ${money(median)} TZS\nعدد المنتجات المقارنة: ${comparablePrices.length}\nالحالة المقارنة: ${condition ?? "غير محددة"}.\nهذه أسعار إعلانات منشورة وليست ضماناً لسعر البيع؛ قارن الحالة والموديل والملحقات قبل اتخاذ القرار.`;
    return respond({ reply, source: "public_tanzania_listings", comparison_count: comparablePrices.length, min_price_tzs: min, median_price_tzs: median, max_price_tzs: max, category, condition });
  }

  const messages = Array.isArray(body.messages) ? body.messages.slice(-12) : [];
  const clean = messages
    .filter((m) => (m.role === "user" || m.role === "assistant") && typeof m.content === "string")
    .map((m) => ({ role: m.role as "user" | "assistant", content: (m.content ?? "").trim().slice(0, 1800) }))
    .filter((m) => m.content.length > 0);
  if (!clean.length) return respond({ error: "Write a message first." }, 400);

  const latestUser = [...clean].reverse().find((message) => message.role === "user")?.content.toLowerCase() ?? "";
  const faqTerms = [
    { keys: ["sign up", "register", "create account", "التسجيل", "حساب جديد", "jisajili"], reply: "لإنشاء حساب، استخدم Create New Account داخل التطبيق وأكمل بياناتك. لا تشارك كلمة المرور أو رمز التحقق مع أي شخص." },
    { keys: ["sell", "listing", "post product", "publish ad", "بيع", "إعلان", "انشر منتج", "uza"], reply: "لبيع منتج، افتح مسار إضافة المنتج، أدخل الاسم والفئة والسعر والحالة والموقع وأضف صوراً واضحة. قد يحتاج الإعلان إلى مراجعة قبل ظهوره. لا تحفظ المسودة على أنها إعلان منشور." },
    { keys: ["search", "find product", "browse", "بحث", "ابحث", "tafuta"], reply: "استخدم Shop أو البحث، واكتب اسم المنتج أو الموديل، ثم ضيّق النتائج بالفئة والسعر والموقع والحالة." },
    { keys: ["photo", "image", "صور", "صورة"], reply: "استخدم صوراً واضحة للمنتج من زوايا مختلفة، وأظهر أي عيوب بوضوح. راجع كل وصف تقترحه أدوات الذكاء الاصطناعي قبل النشر." },
    { keys: ["safe", "scam", "fraud", "احتيال", "نصب", "أمان"], reply: "لا ترسل كلمة المرور أو رمز التحقق أو بيانات البطاقة. افحص المنتج والبائع، ولا تعتبر إيصال التحويل وحده دليلاً على استلام الدفع. بلّغ الدعم عن أي محاولة احتيال." },
    { keys: ["order", "payment", "refund", "delivery", "طلب", "دفع", "استرداد", "توصيل"], reply: "أستطيع إرشادك بشكل عام، لكن حالة الطلب أو الدفع أو الاسترداد يجب تأكيدها من بيانات الطلب أو فريق الدعم. لن أخمّن حالة معاملة أو سياسة غير مؤكدة." },
  ];
  const faq = faqTerms.find((item) => item.keys.some((key) => latestUser.includes(key)));
  if (faq) return respond({ reply: faq.reply, source: "sokolink_app_faq" });

  if (!providerKey || !providerKey.trim().startsWith("sk-") || providerKey.trim().length < 30) {
    return respond({ reply: "خدمة OpenAI غير مفعّلة حالياً. هذا ليس عطلاً في الإنترنت. يمكنك استخدام مساعد الأسعار والأسئلة الأساسية من بيانات SokoLink دون OpenAI.", source: "local_fallback", provider_available: false });
  }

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
      const providerCode = String(result?.error?.code ?? result?.error?.type ?? "").toLowerCase();
      const providerMessage = String(result?.error?.message ?? "").toLowerCase();
      const exhausted = response.status === 429 && (providerCode.includes("quota") || providerCode.includes("insufficient") || providerCode.includes("credit") || providerMessage.includes("quota") || providerMessage.includes("credit balance"));
      const rateLimited = response.status === 429 && !exhausted;
      console.error("AI provider error", response.status, exhausted ? "credit_balance_exhausted" : rateLimited ? "rate_limited" : providerCode || "unknown");
      if (exhausted) return respond({ reply: "رصيد OpenAI API غير كافٍ حالياً، لذلك توقفت ميزات المحادثة التوليدية مؤقتاً. هذا ليس عطلاً في الإنترنت. مساعد الأسعار والأسئلة الأساسية ما زالا يعملان دون OpenAI.", source: "local_fallback", provider_available: false, provider_status: "credits_exhausted" });
      if (rateLimited) return respond({ reply: "وصلت خدمة OpenAI إلى حد الاستخدام المؤقت. هذا ليس عطلاً في الإنترنت. يمكنك حالياً استخدام مساعد الأسعار والأسئلة الأساسية دون OpenAI.", source: "local_fallback", provider_available: false, provider_status: "rate_limited" });
      return respond({ reply: "خدمة OpenAI غير متاحة حالياً. هذا ليس عطلاً في اتصال الإنترنت. يمكنك استخدام مساعد الأسعار والأسئلة الأساسية دون OpenAI.", source: "local_fallback", provider_available: false, provider_status: "unavailable" });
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
